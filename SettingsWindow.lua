local addon, ns = ...
local W, L = ns.QFXWidgets, ns.L
local window
local width, height, navWidth = 920, 620, 156

-- QFXWidgets' color swatch opens Blizzard's ColorPickerFrame at its default
-- dialog strata. This window uses FULLSCREEN_DIALOG, so raise the picker above
-- it, replace the Blizzard dialog chrome with the QFX skin, and anchor it
-- beside the clicked swatch instead of the center of the screen.
local function PickerTitle()
    return rawget(_G, "COLOR_PICKER") or "Color Picker"
end

local function RaiseColorPicker(swatch)
    local picker = rawget(_G, "ColorPickerFrame")
    if not picker then return end
    if picker.SetFrameStrata then picker:SetFrameStrata("FULLSCREEN_DIALOG") end
    if picker.SetClampedToScreen then picker:SetClampedToScreen(true) end
    if picker.SetFrameLevel then picker:SetFrameLevel(swatch:GetFrameLevel() + 10) end
end

local function ConfirmPicker(picker)
    if picker.OnOkay then picker:OnOkay()
    elseif picker.Footer and picker.Footer.OkayButton then picker.Footer.OkayButton:Click() end
end

local function CancelPicker(picker)
    if picker.OnCancel then picker:OnCancel()
    elseif picker.Footer and picker.Footer.CancelButton then picker.Footer.CancelButton:Click() end
end

local function PickerButton(picker, width, text, onClick, primary)
    local S = W:Tokens()
    local button = CreateFrame("Button", nil, picker)
    button:SetSize(width, (W.Theme.controlH or 20) + 4)
    local base = S.buttonBg or S.controlBg or { 0.04, 0.145, 0.245, 0.97 }
    local hover = S.buttonBgHi or S.controlBgHi or base
    local border = primary and (S.accent or S.borderHi) or (S.buttonBorder or S.border)
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(base[1], base[2], base[3], base[4] or 1)
    local brd = W.Border(button, button:GetFrameLevel(), border, 1, 1)
    local label = W.Font(button, S.textSize or 13)
    local tc = S.text or { 0.925, 0.965, 1, 1 }
    label:SetTextColor(tc[1], tc[2], tc[3], tc[4] or 1)
    label:SetPoint("CENTER")
    label:SetText(text)
    button:SetScript("OnEnter", function()
        bg:SetColorTexture(hover[1], hover[2], hover[3], hover[4] or 1)
        if brd and brd._setBorder then brd._setBorder(S.borderHi or border) end
    end)
    button:SetScript("OnLeave", function()
        bg:SetColorTexture(base[1], base[2], base[3], base[4] or 1)
        if brd and brd._setBorder then brd._setBorder(border) end
    end)
    button:SetScript("OnClick", function(self) onClick(self) end)
    return button
end

local function StyleColorPicker(picker)
    if picker._qfxGearBriefStyled then return end
    picker._qfxGearBriefStyled = true
    local S = W:Tokens() or {}
    -- Keep the native ColorSelect, hex box and drag bar; replace only the dialog chrome.
    for _, key in ipairs({ "Border", "Header", "Footer" }) do
        local child = picker[key]
        if child and child.Hide then child:Hide() end
    end
    if W.SkinFrame then
        W:SkinFrame(picker, { bg = S.menuBg or S.controlBg, border = S.border or S.borderHi })
    end
    local tc = S.text or { 0.925, 0.965, 1, 1 }
    local title = W.Font(picker, 14)
    title:SetTextColor(tc[1], tc[2], tc[3], tc[4] or 1)
    title:SetPoint("TOPLEFT", picker, "TOPLEFT", 14, -8)
    title:SetText(PickerTitle())
    picker._qfxTitle = title
    if W.CloseButton then
        picker._qfxClose = W:CloseButton(picker, { size = 22, insetX = -6, insetY = -6,
            onClick = function() CancelPicker(picker) end })
    end
    local hex = picker.Content and picker.Content.HexBox
    if hex then
        local muted = S.textMuted
        if muted and hex.Hash and hex.Hash.SetTextColor then
            hex.Hash:SetTextColor(muted[1], muted[2], muted[3], muted[4] or 1)
        end
        if hex.SetTextColor then hex:SetTextColor(tc[1], tc[2], tc[3], tc[4] or 1) end
    end
    local buttonWidth = math.floor(((picker:GetWidth() or 331) - 51) / 2)
    picker._qfxConfirm = PickerButton(picker, buttonWidth, rawget(_G, "OKAY") or "OK",
        function() ConfirmPicker(picker) end, true)
    picker._qfxConfirm:SetPoint("BOTTOMLEFT", picker, "BOTTOMLEFT", 20, 10)
    picker._qfxCancel = PickerButton(picker, buttonWidth, rawget(_G, "CANCEL") or "Cancel",
        function() CancelPicker(picker) end, false)
    picker._qfxCancel:SetPoint("BOTTOMRIGHT", picker, "BOTTOMRIGHT", -20, 10)
end

local function PlaceColorPicker(picker, swatch)
    if picker.ClearAllPoints then picker:ClearAllPoints() end
    if picker.SetPoint then picker:SetPoint("TOPRIGHT", swatch, "TOPLEFT", -10, 8) end
    if picker.SetClampedToScreen then picker:SetClampedToScreen(true) end
end

local function ArmColorSwatch(region, cfg)
    if not region or not cfg or cfg.type ~= "color" then return end
    local swatch = region._control
    if not swatch or swatch._qfxRaisePicker or not swatch.GetScript then return end
    local click = swatch:GetScript("OnClick")
    if not click then return end
    swatch._qfxRaisePicker = true
    swatch:SetScript("OnClick", function(self, button, down)
        RaiseColorPicker(self)
        local result = click(self, button, down)
        local picker = rawget(_G, "ColorPickerFrame")
        if picker and (not picker.IsShown or picker:IsShown()) then
            StyleColorPicker(picker)
            PlaceColorPicker(picker, self)
        end
        return result
    end)
end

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
        cfg.setValue = function(...)
            if W:IsDisabled(cfg) then ns.RefreshSettings(); return end
            commit(...)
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
        function section:Color(label, get, set, options)
            add(self, {type = "color", text = label, getValue = get, setValue = set}, options)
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
                -- Odd narrow control: stay in the left half of the two-column
                -- grid with a blank right cell. Intentionally wide rows keep
                -- spanning both columns.
                right = (not left.wide) and (W.EmptyCell or {type = "label", text = ""}) or nil
            end
            local row, rowHeight = W:DualRow(content, y, left, right)
            if left.type == "color" then ArmColorSwatch(row._leftRegion, left) end
            if right and right.type == "color" then ArmColorSwatch(row._rightRegion, right) end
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

        local styles = ns.DisplayStyles
        local arrows = page:NewSection(L.ArrowSection)
        local choices = {{value = "AUTO", text = L.ArrowAuto}}
        for _, choice in ipairs(ns.GetAnchorOptions()) do choices[#choices+1] = choice end
        arrows:Dropdown(L.UpgradeArrowPoint, function() return styles.ArrowValue("UpgradeArrowPoint") end,
            function(value) ns.SetSetting("UpgradeArrowPoint", value) end, choices)
        local function arrowSlider(key)
            local range = styles.ArrowRanges[key]
            add(arrows, {type = "slider", text = L[key], min = range[1], max = range[2], step = 1,
                steppers = true, wide = true, trackWidth = W.Theme.trackWidth * 2,
                getValue = function() return styles.ArrowValue(key) end,
                setValue = function(value) ns.SetSetting(key, value) end})
        end
        arrowSlider("UpgradeArrowSize")
        arrowSlider("UpgradeArrowLevel")
        page:AddSection(arrows)
        hint(L.ArrowHint)
    else
        tab.build(page)
        local notes = {quick = L.MasterHint, slots = L.SlotTip, durability = L.GearDurabilityTip, progress = L.ProgressHint,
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
    local factory = setmetatable({Brand = setmetatable({
        logo = root .. "qfx-gearbrief.blp", logoRatio = 1,
        watermark = root .. "brand-watermark-v3.blp",
        contactRoot = root,
    }, {__index = W.Brand})}, {__index = W})
    local chrome = factory:AddonWindow(frame, {
        title = "QFX GearBrief", locale = GetLocale(), version = C_AddOns.GetAddOnMetadata(addon, "Version"),
        repository = "https://github.com/zhufei1000/QFXGearBrief",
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
        byKey.upgrades = {key = "upgrades", label = L.Bags}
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
