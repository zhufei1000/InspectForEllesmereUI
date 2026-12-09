#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""无人值守入口: 解析 Archon 网页 -> 构建推荐数据 -> 部署到仓库 GearData/.

等价于 collector_gui.py 的 build_steps(), 去掉 Tk 界面、游戏目录同步与版本号变动:

  1) parse_archon_auto.py          in/auto/*.html         -> out/auto/*.intermediate.json
  2) build_archon_data.py --lazy   out/auto                -> out/archon_lazy/GearData
  3) 对比后部署     out/archon_lazy/GearData               -> <deploy-dir> (默认 仓库 GearData/)

部署前先做内容对比, 忽略每次构建都会变的 ["updatedAt"]="..." 时间戳:
  - 数据没变: 不覆盖目标目录, 仓库保持干净, 定时任务不会产生"纯时间戳"提交;
  - 数据变了: 覆盖目标目录, 并在 --report 里给出增删改清单。
只读写本地文件, 不联网; 不改 TOC 版本号, 不打 tag, 不发布。
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

BASE = Path(__file__).resolve().parent
PROJECT_ROOT = BASE.parents[1]
IN_DIR = BASE / "in" / "auto"
OUT_JSON_DIR = BASE / "out" / "auto"
LAZY_DIR = BASE / "out" / "archon_lazy" / "GearData"
SINGLE_FILE = PROJECT_ROOT / "InspectForEllesmereUIData.lua"
REQUIRED_FILES = ("core.lua", "sources.lua")
# 每次构建都会变的字段: updatedAt(生成时刻) 与 windowStart/windowEnd(now-14d..now)。
# 对比前抹平, 否则定时任务会天天产出"只改时间戳"的提交。
VOLATILE_STAMP_RE = re.compile(r'\["(updatedAt|windowStart|windowEnd)"\]="[^"]*"')


def normalize(text: str) -> str:
    return VOLATILE_STAMP_RE.sub(lambda m: f'["{m.group(1)}"]=""', text)


def fail(message: str) -> None:
    print(f"::error::{message}")
    print(f"ERROR: {message}", file=sys.stderr)
    raise SystemExit(1)


def run_step(name: str, argv: list[str], cwd: Path) -> None:
    print(f"\n=== {name} ===")
    print("$", " ".join(argv))
    started = time.time()
    proc = subprocess.run(argv, cwd=str(cwd), capture_output=True, text=True,
                          encoding="utf-8", errors="replace")
    output = ((proc.stdout or "") + (proc.stderr or "")).strip()
    if output:
        print(output)
    if proc.returncode != 0:
        fail(f"{name} failed with exit code {proc.returncode}")
    print(f"--- {name} ok in {time.time() - started:.1f}s")


def count_pages() -> int:
    return len(list(IN_DIR.glob("*.html"))) if IN_DIR.is_dir() else 0


def snapshot(root: Path) -> dict[str, str]:
    if not root.is_dir():
        return {}
    return {
        path.relative_to(root).as_posix(): normalize(path.read_text(encoding="utf-8", errors="replace"))
        for path in sorted(root.rglob("*")) if path.is_file()
    }


def compare(old: dict[str, str], new: dict[str, str]) -> dict[str, list[str]]:
    return {
        "added": sorted(set(new) - set(old)),
        "removed": sorted(set(old) - set(new)),
        "modified": sorted(name for name in set(old) & set(new) if old[name] != new[name]),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--deploy-dir", type=Path, default=PROJECT_ROOT / "GearData",
                        help="目标目录, 默认仓库 GearData/")
    parser.add_argument("--min-pages", type=int, default=1,
                        help="少于该页数直接失败, 防止抓取失败后把残缺数据提交进仓库")
    parser.add_argument("--check-only", action="store_true",
                        help="只构建并对比, 不覆盖目标目录")
    parser.add_argument("--force-deploy", action="store_true",
                        help="内容没变也覆盖目标目录 (会写入新的 updatedAt 时间戳)")
    parser.add_argument("--allow-remove", action="store_true",
                        help="允许目标目录里出现删除(默认拒绝, 防止残缺抓取覆盖掉已有专精数据)")
    parser.add_argument("--report", type=Path, default=None,
                        help="把结果写成 JSON, 供 CI 判断是否提交")
    args = parser.parse_args()

    pages = count_pages()
    print(f"input pages: {pages} in {IN_DIR}")
    if args.min_pages <= 0:
        parser.error("--min-pages must be positive")
    if pages < args.min_pages:
        fail(f"only {pages} page(s) available, need >= {args.min_pages}; "
             f"fetch step did not deliver enough pages")

    py = [sys.executable, "-X", "utf8"]
    run_step("parse", py + ["parse_archon_auto.py"], BASE)
    summary_file = OUT_JSON_DIR / "parse_summary.json"
    if not summary_file.is_file():
        fail(f"parse produced no summary: {summary_file}")
    parse_summary = json.loads(summary_file.read_text(encoding="utf-8"))
    run_step("build", py + ["build_archon_data.py", "--lazy"], BASE)

    if not LAZY_DIR.is_dir():
        fail(f"build output missing: {LAZY_DIR}")
    for name in REQUIRED_FILES:
        if not (LAZY_DIR / name).is_file():
            fail(f"build output missing {name}: {LAZY_DIR}")
    new = snapshot(LAZY_DIR)
    old = snapshot(args.deploy_dir)
    delta = compare(old, new)
    changed = any(delta.values())
    print(f"\ncompare: {len(new)} built file(s) vs {len(old)} deployed; "
          f"added={len(delta['added'])} removed={len(delta['removed'])} modified={len(delta['modified'])}")
    for name in delta["added"][:10]:
        print(f"  + {name}")
    for name in delta["removed"][:10]:
        print(f"  - {name}")
    for name in delta["modified"][:10]:
        print(f"  * {name}")

    if delta["removed"] and not args.allow_remove:
        fail(f"{len(delta['removed'])} file(s) would disappear from {args.deploy_dir}; "
             f"a partial fetch must not shrink the dataset (pass --allow-remove to force)")

    deployed = False
    if args.check_only:
        print("check-only: target left untouched")
    elif changed or args.force_deploy:
        if args.deploy_dir.exists():
            shutil.rmtree(args.deploy_dir)
        shutil.copytree(LAZY_DIR, args.deploy_dir)
        deployed = True
        if args.deploy_dir.resolve() == (PROJECT_ROOT / "GearData").resolve() and SINGLE_FILE.exists():
            SINGLE_FILE.unlink()
            print(f"removed stale single-file data pack: {SINGLE_FILE.name}")
        for name in REQUIRED_FILES:
            if not (args.deploy_dir / name).is_file():
                fail(f"deploy check failed, missing {name} in {args.deploy_dir}")
        print(f"deployed {len(new)} files -> {args.deploy_dir}")
    else:
        print("no data change: target left untouched (timestamps stay stable)")

    result = {
        "pages": pages,
        "parsed": parse_summary.get("parsed", parse_summary.get("ok")) if isinstance(parse_summary, dict) else None,
        "built_files": len(new),
        "changed": changed,
        "deployed": deployed,
        "deploy_dir": str(args.deploy_dir),
        "added": delta["added"],
        "removed": delta["removed"],
        "modified": delta["modified"],
    }
    if args.report:
        args.report.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"report -> {args.report}")
    print(json.dumps({k: result[k] for k in ("pages", "parsed", "built_files", "changed", "deployed")},
                     ensure_ascii=False))


if __name__ == "__main__":
    main()
