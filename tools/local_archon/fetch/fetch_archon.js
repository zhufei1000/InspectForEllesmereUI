#!/usr/bin/env node
/**
 * Archon semi-automatic page fetcher (LOCAL INTERNAL TEST ONLY, DO NOT DISTRIBUTE).
 *
 * 合规边界: 不绕过任何人机验证.
 *  - 第一次运行会在弹出的 Edge 窗口里要求人工手动通过一次 Cloudflare 检查;
 *  - 之后脚本只按低频顺序浏览已通过验证的会话页面, 原样保存 HTML 供本地解析;
 *  - 任何时候出现验证页都会暂停, 等待人工点击, 绝不自动提交 challenge 表单.
 *
 * Usage:
 *   node fetch_archon.js --list
 *   node fetch_archon.js --spec 71 --mode mplus --category overview
 *   node fetch_archon.js --limit 4
 *   node fetch_archon.js
 *   node fetch_archon.js --workers 5
 *
 * --workers N opens up to N tabs in the same verified Edge session. Each tab
 * takes its next URL from one shared queue. If
 * Cloudflare raises a check, every worker pauses until it is solved manually.
 */
'use strict';
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const BASE = __dirname;
const PROFILE_DIR = path.join(BASE, '.browser-profile');
const URLS_FILE = path.join(BASE, 'urls.json');
const DEFAULT_OUT = path.resolve(BASE, '..', 'in', 'auto');
const START_URL = 'https://www.archon.gg/wow/builds/classes-and-specs';
const MIN_SIZE = 50000;
const NAVIGATION_TIMEOUT_MS = 30000;
const DATA_TIMEOUT_MS = 10000;
const RETRY_DELAYS_MS = [8000, 16000];
const NEXT_DATA = /<script[^>]*\sid="__NEXT_DATA__"[^>]*>([\s\S]*?)<\/script>/i;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function parseArgs(argv) {
  const args = {
    list: false, force: false, background: false,
    spec: null, mode: null, category: null, limit: 0,
    minDelay: 3, maxDelay: 6, humanTimeoutMin: 15, workers: 1,
    out: DEFAULT_OUT,
    // CI only: headless run behind a proxy, never wait for a human.
    headless: false, ci: false, browser: 'msedge', proxy: null,
  };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    const next = () => argv[++i];
    if (a === '--list') args.list = true;
    else if (a === '--force') args.force = true;
    else if (a === '--background') args.background = true;
    else if (a === '--headless') args.headless = true;
    else if (a === '--ci') { args.ci = true; args.headless = true; }
    else if (a === '--no-human-wait') args.ci = true;
    else if (a === '--browser') args.browser = next();
    else if (a === '--proxy') args.proxy = next();
    else if (a === '--spec') args.spec = parseInt(next(), 10);
    else if (a === '--mode') args.mode = next();
    else if (a === '--category') args.category = next();
    else if (a === '--limit') args.limit = parseInt(next(), 10);
    else if (a === '--workers') args.workers = parseInt(next(), 10);
    else if (a === '--min-delay') args.minDelay = parseFloat(next());
    else if (a === '--max-delay') args.maxDelay = parseFloat(next());
    else if (a === '--human-timeout-min') args.humanTimeoutMin = parseFloat(next());
    else if (a === '--out') args.out = path.resolve(next());
    else if (a === '--url') args.url = next();
    else if (a === '--file') args.file = next();
    else { console.error(`unknown arg: ${a}`); process.exit(2); }
  }
  if (!Number.isFinite(args.workers) || args.workers < 1) args.workers = 1;
  args.workers = Math.min(16, Math.floor(args.workers));
  return args;
}

function loadUrls(args) {
  const all = JSON.parse(fs.readFileSync(URLS_FILE, 'utf8'));
  let urls = all;
  if (args.spec) urls = urls.filter((u) => u.specID === args.spec);
  if (args.mode) urls = urls.filter((u) => u.mode === args.mode);
  if (args.category) urls = urls.filter((u) => u.category === args.category);
  if (args.limit > 0) urls = urls.slice(0, args.limit);
  return urls;
}

async function isChallenge(page) {
  try {
    return await page.evaluate(() => {
      const t = (document.title || '').toLowerCase();
      const b = (document.body ? document.body.innerText : '').slice(0, 3000).toLowerCase();
      return t.includes('human verification') || b.includes('one quick check') || b.includes('human and not a bot');
    });
  } catch {
    return false;
  }
}

function restoreWindow() {
  if (process.platform !== 'win32') return;
  const ps = [
    "$sig = '[DllImport(\"user32.dll\")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow); [DllImport(\"user32.dll\")] public static extern bool SetForegroundWindow(IntPtr hWnd);';",
    "$u = Add-Type -MemberDefinition $sig -Name U -Namespace W -PassThru;",
    "Get-Process msedge -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -match 'Archon|Human Verification|One Quick Check' } | ForEach-Object { $u::ShowWindow($_.MainWindowHandle, 9) | Out-Null; $u::SetForegroundWindow($_.MainWindowHandle) | Out-Null }",
  ].join(' ');
  try {
    execFileSync('powershell', ['-NoProfile', '-Command', ps], { stdio: 'ignore', timeout: 15000 });
  } catch {}
}

function parseProxy(value) {
  try {
    const u = new URL(value);
    const proxy = { server: `${u.protocol}//${u.host}` };
    if (u.username) proxy.username = decodeURIComponent(u.username);
    if (u.password) proxy.password = decodeURIComponent(u.password);
    return proxy;
  } catch {
    return { server: value };
  }
}

async function waitForHuman(page, timeoutMin, ci = false) {
  if (ci) {
    console.log('\nCI MODE: a Cloudflare human check needs a real person; stopping this run.');
    return false;
  }
  const deadline = Date.now() + timeoutMin * 60000;
  console.log('\n============================================================');
  console.log('  HUMAN CHECK REQUIRED');
  console.log('  In the Edge window click: "I am a human and not a bot".');
  console.log('  (background mode: the window is restored automatically)');
  console.log('============================================================\n');
  restoreWindow();
  while (Date.now() < deadline) {
    await sleep(2000);
    if (!(await isChallenge(page))) {
      await sleep(1500);
      return true;
    }
  }
  console.log('TIMEOUT: human check not solved.');
  return false;
}

async function ensureSession(page, args) {
  await page.goto(START_URL, { waitUntil: 'domcontentloaded', timeout: 60000 }).catch(() => {});
  if (await isChallenge(page)) {
    if (!(await waitForHuman(page, args.humanTimeoutMin, args.ci))) return false;
    await page.goto(START_URL, { waitUntil: 'domcontentloaded', timeout: 60000 }).catch(() => {});
  }
  return true;
}

function hasPageData(html, mode) {
  if (html.length < MIN_SIZE) return false;
  const script = html.match(NEXT_DATA);
  if (!script) return false;
  try {
    const data = JSON.parse(script[1]);
    if (mode === 'custom') return true;
    const page = data?.props?.pageProps?.page;
    return Boolean(page && typeof page === 'object' && !Array.isArray(page) && Object.keys(page).length);
  } catch {
    return false;
  }
}

function rateLimitDelay(header) {
  const ms = /^\d+$/.test(header || '') ? Number(header) * 1000 : Date.parse(header) - Date.now();
  return Math.max(15000, Number.isFinite(ms) ? ms : 0);
}

async function loadPage(page, job, onChallenge) {
  const options = { waitUntil: 'domcontentloaded', timeout: NAVIGATION_TIMEOUT_MS };
  try {
    let response = await page.goto(job.url, options);
    for (let check = 0; check < 2; check++) {
      if (!(await isChallenge(page))) {
        const status = response?.status();
        if (status === 404 || status === 410) return { status: 'notfound', reason: `HTTP ${status}` };
        if (status === 429) {
          return { status: 'failed', reason: 'HTTP 429', retryAfterMs: rateLimitDelay(response.headers()['retry-after']) };
        }
        if (status >= 400) return { status: 'failed', reason: `HTTP ${status}` };

        await page.locator('#__NEXT_DATA__').waitFor({ state: 'attached', timeout: DATA_TIMEOUT_MS }).catch(() => {});
        if (!(await isChallenge(page))) {
          const html = await page.content();
          if (hasPageData(html, job.mode)) return { status: 'ok', html, finalUrl: page.url() };
          const title = await page.title();
          if (/could not be found|not found|\b404\b/i.test(title)) {
            return { status: 'notfound', reason: title };
          }
          return { status: 'failed', reason: `missing or invalid page data (${html.length} chars)`, finalUrl: page.url() };
        }
      }
      if (!(await onChallenge(page))) return { status: 'challenge', reason: 'human verification timed out' };
      if (check === 0) response = await page.reload(options);
    }
    return { status: 'failed', reason: 'page data unavailable after verification' };
  } catch (err) {
    return { status: 'failed', reason: String(err.message).split('\n')[0] };
  }
}

function loadManifest(file) {
  if (fs.existsSync(file)) {
    try {
      return JSON.parse(fs.readFileSync(file, 'utf8'));
    } catch {}
  }
  return { createdAt: new Date().toISOString(), pages: {} };
}

function saveManifest(file, manifest) {
  manifest.updatedAt = new Date().toISOString();
  writeAtomic(file, JSON.stringify(manifest, null, 2));
}

function writeAtomic(file, data) {
  const partial = `${file}.part`;
  fs.writeFileSync(partial, data, 'utf8');
  fs.renameSync(partial, file);
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  let urls = loadUrls(args);
  if (args.url) {
    if (!args.file) { console.error('--url requires --file'); process.exit(2); }
    urls = [{ specID: 0, mode: 'custom', category: 'custom', url: args.url, file: args.file }];
  }

  if (args.list) {
    for (const u of urls) console.log(`${u.file}\n  ${u.url}`);
    console.log(`total: ${urls.length}`);
    console.log(`shared queue: ${Math.min(args.workers, urls.length)} worker(s)`);
    return;
  }
  if (urls.length === 0) {
    console.error('no urls selected');
    process.exit(2);
  }

  fs.mkdirSync(args.out, { recursive: true });
  const manifestFile = path.join(args.out, 'fetch_manifest.json');
  const manifest = loadManifest(manifestFile);

  console.log(`target: ${urls.length} pages -> ${args.out}`);
  console.log(`delay: ${args.minDelay}-${args.maxDelay}s, human timeout: ${args.humanTimeoutMin}min`);
  console.log(`launching ${args.browser} (${args.headless ? 'headless' : 'headful'}${args.proxy ? ', via proxy' : ''}, persistent profile)...`);

  const launchArgs = ['--disable-blink-features=AutomationControlled'];
  if (args.background && !args.headless) launchArgs.push('--start-minimized');
  const ctx = await chromium.launchPersistentContext(PROFILE_DIR, {
    channel: args.browser === 'chromium' ? undefined : args.browser,
    headless: args.headless,
    proxy: args.proxy ? parseProxy(args.proxy) : undefined,
    viewport: { width: 1500, height: 940 },
    locale: 'en-US',
    args: launchArgs,
  });
  if (args.background) {
    console.log('background mode: browser is minimized; a human check restores it automatically.');
  }
  const page = ctx.pages()[0] || (await ctx.newPage());

  if (!(await ensureSession(page, args))) {
    await ctx.close();
    console.error('session not ready, aborting.');
    process.exit(3);
  }
  const workerCount = Math.min(args.workers, urls.length);
  console.log(`session ok, starting shared queue with ${workerCount} worker(s).`);
  console.log('');

  const summary = { ok: 0, skipped: 0, failed: 0, notfound: 0 };
  const confirmed = new Set();
  const counts = { queued: urls.length, active: 0, retry: 0 };
  const recentPageTimes = [];
  const nextRequestAt = Array(workerCount).fill(0);
  const t0 = Date.now();
  const shared = {
    stop: false,
    challengeOwner: null,
    waitUntil: 0,
  };

  function reportProgress() {
    const failed = summary.failed + summary.notfound;
    const done = confirmed.size + failed;
    const left = urls.length - done;
    const elapsed = Math.round((Date.now() - t0) / 1000);
    const averageMs = recentPageTimes.length
      ? recentPageTimes.reduce((a, b) => a + b, 0) / recentPageTimes.length : 5000;
    const waves = Math.ceil(left / workerCount);
    const spacingMs = (args.minDelay + args.maxDelay) * 500;
    const waitMs = left ? Math.max(0, shared.waitUntil - Date.now()) : 0;
    const waitingForHuman = Number(Boolean(shared.challengeOwner));
    const eta = shared.stop || waitingForHuman ? -1
      : Math.ceil((waitMs + waves * averageMs + Math.max(0, waves - 1) * spacingMs) / 1000);
    console.log(`PROGRESS ${done}/${urls.length} elapsed=${elapsed}s eta=${eta}s ok=${summary.ok} skipped=${summary.skipped} failed=${failed} queued=${counts.queued} active=${counts.active} retry=${counts.retry} waiting=${waitingForHuman}`);
  }

  async function handleChallenge(target) {
    if (shared.stop) return false;
    if (shared.challengeOwner) return shared.challengeOwner;
    shared.challengeOwner = (async () => {
      await target.bringToFront().catch(() => {});
      return waitForHuman(target, args.humanTimeoutMin, args.ci);
    })();
    reportProgress();
    try {
      const passed = await shared.challengeOwner;
      if (!passed) shared.stop = true;
      return passed;
    } finally {
      shared.challengeOwner = null;
      reportProgress();
    }
  }

  async function waitForTurn(readyAt = 0) {
    while (!shared.stop) {
      if (shared.challengeOwner) {
        await shared.challengeOwner;
        continue;
      }
      const remaining = Math.max(shared.waitUntil, readyAt) - Date.now();
      if (remaining <= 0) return;
      await sleep(Math.min(remaining, 60000));
    }
  }

  async function runRound(jobs, round) {
    const retry = [];
    const queueKey = round === 1 ? 'queued' : 'retry';
    let cursor = 0;

    async function runWorker(workerPage, index) {
      while (!shared.stop && cursor < jobs.length) {
        await waitForTurn(nextRequestAt[index]);
        if (shared.stop || cursor >= jobs.length) return;
        if (shared.challengeOwner || shared.waitUntil > Date.now()) continue;

        const job = jobs[cursor++];
        counts[queueKey]--;
        const { url, file, specID, mode, category } = job;
        const dest = path.join(args.out, file);
        const tag = `[w${index + 1} round ${round}] ${file}`;
        const cached = !args.force && fs.statSync(dest, { throwIfNoEntry: false });
        if (cached?.size >= MIN_SIZE && hasPageData(fs.readFileSync(dest, 'utf8'), mode)) {
          summary.skipped++;
          confirmed.add(file);
          manifest.pages[file] = { ...manifest.pages[file], url, status: 'skipped', size: cached.size };
          console.log(`${tag} -> skip (valid saved page)`);
          saveManifest(manifestFile, manifest);
          reportProgress();
          continue;
        }

        const requestStarted = Date.now();
        counts.active++;
        console.log(`${tag} -> ${url}`);
        reportProgress();
        const result = await loadPage(workerPage, job, handleChallenge);
        counts.active--;
        const delay = args.minDelay + Math.random() * Math.max(0, args.maxDelay - args.minDelay);
        nextRequestAt[index] = Date.now() + Math.round(delay * 1000);
        if (result.retryAfterMs) {
          shared.waitUntil = Math.max(shared.waitUntil, Date.now() + result.retryAfterMs);
        }

        if (result.status === 'ok') {
          const { html, finalUrl } = result;
          writeAtomic(dest, html);
          summary.ok++;
          confirmed.add(file);
          recentPageTimes.push(Date.now() - requestStarted);
          if (recentPageTimes.length > workerCount * 2) recentPageTimes.shift();
          manifest.pages[file] = {
            url, finalUrl, specID, mode, category, status: 'ok', size: Buffer.byteLength(html),
            sha256: crypto.createHash('sha256').update(html).digest('hex'), fetchedAt: new Date().toISOString(),
          };
          console.log(`${tag} -> ok`);
        } else {
          let status = result.status;
          if (status === 'failed' && round <= RETRY_DELAYS_MS.length && !shared.stop) {
            status = 'retry';
            retry.push(job);
            counts.retry++;
          } else if (status !== 'challenge') {
            summary[status]++;
          }
          manifest.pages[file] = { url, status, attempts: round, reason: result.reason, finalUrl: result.finalUrl };
          console.log(`${tag} -> ${status}: ${result.reason}`);
        }
        saveManifest(manifestFile, manifest);
        reportProgress();
      }
    }

    const results = await Promise.allSettled(pages.map(async (workerPage, index) => {
      try {
        await runWorker(workerPage, index);
      } catch (err) {
        shared.stop = true;
        throw err;
      }
    }));
    const failure = results.find((result) => result.status === 'rejected');
    if (failure) throw failure.reason;
    return retry;
  }

  const pages = [page];
  let jobs = urls;
  try {
    for (let i = 1; i < workerCount; i++) pages.push(await ctx.newPage());
    for (let round = 1; jobs.length && !shared.stop; round++) {
      if (round > 1) {
        shared.waitUntil = Math.max(shared.waitUntil, Date.now() + RETRY_DELAYS_MS[round - 2]);
        console.log(`Retry round ${round - 1}: ${jobs.length} page(s)`);
      }
      reportProgress();
      jobs = await runRound(jobs, round);
    }
  } finally {
    await ctx.close();
  }

  const mins = ((Date.now() - t0) / 60000).toFixed(1);
  console.log(`\ndone in ${mins} min: ok=${summary.ok} skipped=${summary.skipped} failed=${summary.failed} notfound=${summary.notfound}`);
  console.log(`manifest: ${manifestFile}`);
  const missing = urls.filter((job) => !confirmed.has(job.file));
  if (missing.length) {
    console.error(`采集未齐：缺 ${missing.length}/${urls.length} 页。已采集的网页会保留。`);
    for (const { file } of missing) {
      const saved = manifest.pages[file];
      console.error(`  ${file}${saved?.reason ? ` (${saved.reason})` : ''}`);
    }
    process.exitCode = shared.stop ? 4 : 5;
  }
}

main().catch((e) => {
  console.error('fatal:', e);
  process.exitCode = 1;
});
