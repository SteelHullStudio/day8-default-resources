local open = false

SetNuiFocus(false, false)

local function close()
    if not open then return end
    open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

RegisterNetEvent('d8-admin:show', function(payload)
    if type(payload) ~= 'table' then return end
    payload.action = 'show'
    payload.modes = GetPlayerModes() or {}
    SendNUIMessage(payload)
    if not open then
        open = true
        SetNuiFocus(true, true)
    end
end)

RegisterNetEvent('d8-admin:mode', function(mode, on)
    local ok = pcall(SetPlayerMode, mode, on == true)
    if ok and open then SendNUIMessage({ action = 'modes', modes = GetPlayerModes() or {} }) end
end)

RegisterNetEvent('d8-admin:heal', function()
    HealPlayer()
    Notify('You were healed.', { type = 'success' })
end)

RegisterNUICallback('act', function(d, cb)
    if type(d) == 'table' and type(d.action) == 'string' then
        TriggerServerEvent('d8-admin:act', d.action, tonumber(d.target) or 0, type(d.data) == 'table' and d.data or {})
    end
    cb({ ok = true })
end)

-- the item page: the game's items in this player's own language, a page at a time
RegisterNUICallback('items', function(d, cb)
    local fn = rawget(_G, 'GetGameItems')
    if type(fn) ~= 'function' then cb({ total = 0, items = {} }) return end
    d = type(d) == 'table' and d or {}
    local ok, r = pcall(fn, {
        search = type(d.search) == 'string' and d.search:sub(1, 64) or '',
        offset = math.max(0, math.floor(tonumber(d.offset) or 0)),
        limit = 60, includeBlocks = true, includeDev = d.dev == true,
    })
    if not ok or type(r) ~= 'table' then cb({ total = 0, items = {} }) return end
    local items = {}
    for _, it in ipairs(r.items or {}) do
        items[#items + 1] = { name = it.name, label = it.label, icon = it.icon, quality = it.quality == true, stack = it.stack }
    end
    cb({ total = tonumber(r.total) or #items, items = items })
end)

RegisterNUICallback('refresh', function(_, cb)
    TriggerServerEvent('d8-admin:open')
    cb({ ok = true })
end)

RegisterNUICallback('close', function(_, cb)
    close()
    cb({ ok = true })
end)

RegisterCommand('adminmenu', function()
    if open then close() else TriggerServerEvent('d8-admin:open') end
end, false)
RegisterKeyMapping('adminmenu', 'Open the admin menu (staff)', 'keyboard', Config.Key or 'F6')
