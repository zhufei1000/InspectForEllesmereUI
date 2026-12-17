local addon, ns = ...
local W, L = ns.QFXWidgets, ns.L
local window
local width, height, navWidth = 920, 620, 156

-- Adapt the manager's definitions to the same controls in a standalone page.
local function BuildPage(host, tab)
    local scroll = W:ScrollPage(host, {reserveBar = true})
    local content, y = scroll.content, 0
    local measure = W.Font(content, W.Theme.labelSize)
    measure:Hide()
    local page = {}
    local function add(section, cfg, options)
        cfg.blockInCombat, cfg.combatTooltip = true, L.CombatHint
        if options and options.getEnabled then
            cfg.disabled = function() return not options.getEnabled() end
        end
        -- A menu or slider drag can outlive the state in which it started.
        local commit = cfg.setValue
        cfg.setValue = function(value)
            if W:IsDisabled(cfg) then ns.RefreshSettings(); return end
            commit(value)
        end
        measure:SetText(cfg.text)
        local controlWidth = cfg.width or W:Tokens().toggleW or W.Theme.controlH * 2
        cfg.wide = cfg.wide or measure:GetStringWidth() + controlWidth + W.Theme.labelGap
            + W.Theme.sidePad + W.Theme.rightPad > content:GetWidth() / 2 - W.Theme.pad
        section[#section+1] = cfg
    end
    function page:NewSection(title)
        local section = {title = title}
        function section:Check(label, get, set, tip, options)
            add(self, {type = "toggle", text = label, getValue = get, setValue = set,
                tooltip = tip, destination = options and options.destination}, options)
        end
        function section:Dropdown(label, get, set, choices, _, _, options)
            local values, order = {}, {}
            for _, choice in ipairs(choices) do
                values[choice.value] = choice.text
                order[#order+1] = choice.value
            end
            local font = label == L.InspectNameFont or label == L.InspectItemFont
            add(self, {type = "dropdown", text = label, getValue = get, setValue = set,
                values = values, order = order, width = font and 260 or 132,
                tooltip = options and options.note, wide = font}, options)
        end
        return section
    end
    function page:AddSection(section)
        local _, h = W:SectionHeader(content, section.title, y)
        y = y - h
        local i = 1
        while i <= #section do
            local left, right = section[i], section[i+1]
            local paired = not left.wide and right and not right.wide and not left.destination
            if left.destination then
                right = {type = "button", text = L.Configure, onClick = function()
                    window:SelectPage(left.destination)
                end}
            elseif not paired then
                right = nil
            end
            local _, rowHeight = W:DualRow(content, y, left, right)
            y = y - rowHeight
            i = i + (paired and 2 or 1)
        end
    end
    local function hint(text)
        local _, h = W:StatusRow(content, y, {getText = text, height = W.Theme.rowH, wrap = true})
        y = y - h
    end
    W:BeginPage(host)
    if tab.key == "upgrades" then
        local r = ns.Recommendations
        local s = page:NewSection(L.UpgradeSection)
        add(s, {type = "slider", text = L.UpgradeThreshold, min = 0, max = 100, step = 0.1,
            steppers = true, wide = true, trackWidth = W.Theme.trackWidth * 2,
            getValue = function() return r:GetUpgradeTolerance() end,
            setValue = function(v) r:SetUpgradeTolerance(v) end})
        page:AddSection(s)
        hint(L.UpgradeHint)
    else
        tab.build(page)
        local notes = {quick = L.MasterHint, durability = L.GearDurabilityTip, progress = L.ProgressHint,
            gems = L.PaperDollSocketsTip, enchants = L.PaperDollEnchantTip, panel = L.ListHint}
        if notes[tab.key] then hint(notes[tab.key]) end
    end
    W:EndPage()
    scroll:SetContentHeight(-y + W.Theme.pad)
    host.scroll = scroll
end

function ns.RefreshSettings()
    if not window or not window:IsShown() then return end
    W:Refresh(window)
    local host = window.pages[window.active]
    if host then W:Refresh(host) end
end

local function CreateWindow()
    local frame = CreateFrame("Frame", "QFXGearBriefSettingsWindow", UIParent)
    frame:Hide()
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    table.insert(UISpecialFrames, frame:GetName())

    -- Local artwork must not replace the shared factory's brand in other addons.
    local root = "Interface\\AddOns\\" .. addon .. "\\texture\\settings\\"
    local factory = setmetatable({fixedCopyDialogs = {}, Brand = setmetatable({
        logo = root .. "brand-extension-emblem.blp", watermark = root .. "brand-watermark-v3.blp",
        contactRoot = root,
    }, {__index = W.Brand})}, {__index = W})
    local chrome = factory:AddonWindow(frame, {
        title = "QFX GearBrief", locale = GetLocale(), version = C_AddOns.GetAddOnMetadata(addon, "Version"),
        repository = "https://github.com/zhufei1000/InspectForEllesmereUI",
    })
    local command = CreateFrame("Button", nil, chrome.content)
    frame.commandButton = command
    command:SetPoint("BOTTOMLEFT", chrome.footer, "TOPLEFT", 0, 6)
    local tokens = W:Tokens()
    local title = W.Font(command, W.Theme.labelSize - 1)
    title:SetPoint("LEFT")
    title:SetText(L.SettingsCommand)
    title:SetTextColor(unpack(tokens.textMuted))
    local label = W.Font(command, W.Theme.labelSize)
    label:SetPoint("LEFT", title, "RIGHT", 3, 0)
    label:SetText(SLASH_QFXGearBrief1)
    label:SetTextColor(unpack(tokens.accent))
    local commandWidth = math.ceil(title:GetStringWidth() + label:GetStringWidth()) + 32
    command:SetSize(commandWidth, W.Theme.rowH)

    -- Two offset page outlines. Stop the rear edges where the front page overlaps.
    local icon = CreateFrame("Frame", nil, command)
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", label, "RIGHT", 8, 0)
    local strokes = {}
    local function stroke(x, y, w, h)
        local part = icon:CreateTexture(nil, "ARTWORK")
        part:SetPoint("TOPLEFT", icon, "TOPLEFT", x, -y)
        part:SetSize(w, h)
        strokes[#strokes+1] = part
    end
    stroke(1,0,8,1)
    stroke(0,1,1,8)
    stroke(9,1,1,2)
    stroke(1,9,2,1)
    stroke(5,4,8,1)
    stroke(4,5,1,8)
    stroke(13,5,1,8)
    stroke(5,13,8,1)
    local function tint(color)
        for _, part in ipairs(strokes) do part:SetColorTexture(unpack(color)) end
    end
    tint(tokens.textMuted)
    command:SetScript("OnEnter", function() tint(tokens.accent) end)
    command:SetScript("OnLeave", function() tint(tokens.textMuted) end)
    W.AttachTooltip(command, L.OpenSettings, chrome.labels.contact)
    command:SetScript("OnClick", function()
        chrome:CloseCopyDialog()
        chrome.copyDialog = factory:CopyDialog(SLASH_QFXGearBrief1, {
            title = L.OpenSettings, hint = chrome.labels.hint, owner = frame,
            closeText = chrome.labels.close, closeTooltip = chrome.labels.close,
        })
        chrome.copyDialog:SetScale(frame:GetEffectiveScale() / (UIParent:GetEffectiveScale() or 1))
    end)
    local content = chrome.content
    local tabs, byKey = {}, {}
    for _, tab in ipairs(ns.GetSettingsDefinition().tabs) do
        tabs[#tabs+1] = {key = tab.key, label = tab.title}
        byKey[tab.key] = tab
    end
    if ns.Recommendations and ns.Recommendations.GetUpgradeTolerance then
        byKey.upgrades = {key = "upgrades", label = L.BagUpgrades}
        tabs[#tabs+1] = byKey.upgrades
    end
    frame.pages, frame.active = {}, "quick"
    W:BeginPage(frame)
    frame.nav = W:NavList(content, {mode = "fixed", width = navWidth, rowH = W.Theme.rowH,
        gap = W.Theme.labelGap, items = tabs, getActive = function() return frame.active end,
        onSelect = function(key) frame:SelectPage(key) end})
    local body = CreateFrame("Frame", nil, content)
    body:SetPoint("TOPLEFT", navWidth + W.Theme.pad, 0)
    body:SetPoint("BOTTOMRIGHT")
    local status = W:StatusRow(body, -body:GetHeight() + W.Theme.rowH, {
        height = W.Theme.rowH, getText = function()
            if InCombatLockdown() then return L.CombatHint end
            local feature = byKey[frame.active]
            if feature.master and not ns.GetSetting(feature.master) then
                return L.MasterDisabled:format(feature.title)
            end
            if (frame.active == "progress" or frame.active == "enchants" or frame.active == "gems")
                and not ns.GetSetting("EnableGearLists") then return L.ListsDisabled end
            if frame.active == "itemlevel" then return L.NewLinksTip end
            if frame.active == "panel" and GetLocale():sub(1, 2) == "zh" and ns.GetSetting("ShowPluginGreenState") then
                return L.LabelTip
            end
            return L.ApplyHint
        end,
    })
    status:ClearAllPoints()
    status:SetPoint("LEFT", command, "RIGHT", 4, 0)
    status:SetPoint("RIGHT", body, "RIGHT", -W.Theme.pad, 0)
    W:EndPage()
    function frame:SelectPage(key)
        local legacy = (key == "mouse" or key == "character") and key
        if legacy then key = "itemlevel" end
        key = byKey[key] and key or self.active
        if self.pages[self.active] then self.pages[self.active]:Hide() end
        self.active = key
        self.nav:Refresh()
        local host = self.pages[key]
        if not host then
            host = CreateFrame("Frame", nil, body)
            host:SetPoint("TOPLEFT")
            host:SetPoint("BOTTOMRIGHT", 0, W.Theme.rowH)
            BuildPage(host, byKey[key])
            self.pages[key] = host
        end
        host:Show()
        if legacy then host.scroll:ScrollTo(legacy == "mouse" and host.scroll.content:GetHeight() or 0) end
        ns.RefreshSettings()
    end
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:RegisterEvent("UI_SCALE_CHANGED")
    frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    local function fit()
        frame:SetScale(math.min(1, UIParent:GetWidth() / width, UIParent:GetHeight() / height))
    end
    frame:SetScript("OnEvent", function(_, event)
        if event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then fit() end
        ns.RefreshSettings()
    end)
    fit()
    return frame
end

function ns.OpenSettingsWindow(key)
    if not window then window = CreateWindow() end
    window:Show()
    window:Raise()
    window:SelectPage(key)
    return true
end
