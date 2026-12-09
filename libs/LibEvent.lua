
---------------------------------
-- 事件
---------------------------------

local MAJOR, MINOR = "LibEvent.7000", 1
local lib = LibStub:NewLibrary(MAJOR, MINOR)

if not lib then return end

lib.events, lib.triggers = {}, {}

local frame = CreateFrame("Frame", nil, UIParent)

local function Dispatch(handlers, ...)
    if not handlers then return end
    for index = 1, #handlers do
        local handler = handlers[index].callback
        if handler then handler(handler, ...) end
    end
end

-- Dispatch keeps its original array. Mark removed entries so an active dispatch
-- skips them, and replace the array so later dispatches have no holes.
local function Remove(listeners, event, callback)
    local handlers = listeners[event]
    if not handlers then return end
    local remaining = {}
    for _, handler in ipairs(handlers) do
        if handler.callback == callback then
            handler.callback = nil
        else
            remaining[#remaining + 1] = handler
        end
    end
    listeners[event] = remaining
end

frame:SetScript("OnEvent", function(self, event, ...)
    Dispatch(lib.events[event], ...)
end)

--模擬觸發bliz事件
function lib:event(event, ...)
    Dispatch(lib.events[event], ...)
end

--添加bliz事件回調
function lib:addEventListener(event, func)
    for e in string.gmatch(event, "([^,%s]+)") do
        if (not self.events[e]) then
            self.events[e] = {}
            frame:RegisterEvent(e)
        end
        table.insert(self.events[e], {callback = func})
    end
    return self
end

--刪除bliz事件回調
function lib:removeEventListener(event, func)
    if type(event) == "function" then
        for name in pairs(self.events) do Remove(self.events, name, event) end
    else
        Remove(self.events, event, func)
    end
    return self
end

--一次性bliz事件回調
function lib:addEventListenerOnce(event, func)
    return self:addEventListener(event, function(this, ...)
        lib:removeEventListener(this)
        func(this, ...)
    end)
end



--添加觸發事件 多個用逗號分隔
function lib:addTriggerListener(event, func)
    for e in string.gmatch(event, "([^,%s]+)") do
        if (not self.triggers[e]) then
            self.triggers[e] = {}
        end
        table.insert(self.triggers[e], {callback = func})
    end
    return self
end

--刪除事件回調
function lib:removeTriggerListener(event, func)
    if type(event) == "function" then
        for name in pairs(self.triggers) do Remove(self.triggers, name, event) end
    else
        Remove(self.triggers, event, func)
    end
    return self
end

--刪除事件回調
function lib:removeAllTriggers(event)
    for _, handler in ipairs(self.triggers[event] or {}) do handler.callback = nil end
    self.triggers[event] = nil
    return self
end

--一次性觸發事件
function lib:addTriggerListenerOnce(event, func)
    return self:addTriggerListener(event, function(this, ...)
        lib:removeTriggerListener(this)
        func(this, ...)
    end)
end

--觸發事件
function lib:trigger(event, ...)
    Dispatch(self.triggers[event], ...)
end

--函數別名
lib.attachEvent = lib.addEventListener
lib.attachEventOnce = lib.addEventListenerOnce
lib.detachEvent = lib.removeEventListener
lib.attachTrigger = lib.addTriggerListener
lib.attachTriggerOnce = lib.addTriggerListenerOnce
lib.detachTrigger = lib.removeTriggerListener
lib.detachAllTriggers = lib.removeAllTriggers
