-- Giving items (see server/give.lua): puts what the server sends into this player's bag and says how much went in,
-- and finds an item by its name in this player's own language. The same file is in d8-admin and orp-admin.

local RES = GetCurrentResourceName()

local function count(item)
    local fn = rawget(_G, 'GetLocalItemCount')
    if type(fn) ~= 'function' then return nil end
    local ok, n = pcall(fn, item)
    return ok and tonumber(n) or nil
end

RegisterNetEvent(RES .. ':giveDeliver', function(token, item, amount, quality)
    if type(token) ~= 'string' or type(item) ~= 'string' then return end
    local add = rawget(_G, 'AddLocalItem')
    if type(add) ~= 'function' then
        TriggerServerEvent(RES .. ':giveAck', token, false, 0)
        return
    end
    local before = count(item)
    local q = tonumber(quality) or 0
    local fine, r
    if q > 0 then fine, r = pcall(add, item, amount, q) else fine, r = pcall(add, item, amount) end
    local ok = fine and r == true
    -- what went into the bag and toolbelt; the rest lies at the player's feet
    local after = count(item)
    local placed = (before and after) and (after - before) or (ok and amount or 0)
    TriggerServerEvent(RES .. ':giveAck', token, ok, placed)
end)

-- the item's name for a label in this player's language, when only one fits ('' when none or several)
RegisterNetEvent(RES .. ':giveResolve', function(token, query)
    if type(token) ~= 'string' or type(query) ~= 'string' then return end
    local name = ''
    local fn = rawget(_G, 'GetGameItems')
    if type(fn) == 'function' then
        local ok, r = pcall(fn, { search = query, includeBlocks = true, includeDev = true, limit = 12 })
        if ok and type(r) == 'table' and type(r.items) == 'table' then
            local q, exact = query:lower(), {}
            for _, it in ipairs(r.items) do
                if type(it.label) == 'string' and it.label:lower() == q then exact[#exact + 1] = it.name end
            end
            if #exact == 1 then name = exact[1]
            elseif (tonumber(r.total) or #r.items) == 1 and r.items[1] then name = r.items[1].name end
        end
    end
    TriggerServerEvent(RES .. ':giveResolved', token, name)
end)
