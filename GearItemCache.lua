-- Bounded FIFO storage for full item links. Each consumer owns its values and
-- lifetime. Keep false entries so a negative result or a refresh does not give
-- the same key a second position in the eviction queue.
local _, ns = ...
local capacity = 512

function ns.NewGearItemCache()
    local values, order, cursor = {}, {}, 1
    local function store(key, value)
        if values[key] == nil then
            local previous = order[cursor]
            if previous then values[previous] = nil end
            order[cursor] = key
            cursor = cursor % capacity + 1
        end
        values[key] = value
    end
    return values, store
end
