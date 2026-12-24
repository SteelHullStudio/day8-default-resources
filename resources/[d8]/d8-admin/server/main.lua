local ACTIONS = { 'teleport', 'heal', 'revive', 'kill', 'freeze', 'message', 'kick', 'ban', 'spectate', 'modes', 'names' }
local names = {}
local frozen = {}

local function may(source, what)
    if type(source) ~= 'number' or source <= 0 then return false end
    if IsPlayerAdmin(source) then return true end
    return IsPlayerAceAllowed(source, 'd8admin.use') and (what == nil or IsPlayerAceAllowed(source, 'd8admin.' .. what))
end

-- Giving items: Config.Give.Ace for one player, Config.Give.EveryoneAce for everyone at once (admins may both)
local function mayGive(source, everyone)
    if type(source) ~= 'number' or source <= 0 then return false end
    if IsPlayerAdmin(source) then return true end
    local g = Config.Give or {}
    if g.Enabled == false then return false end
    local ace = everyone and (g.EveryoneAce or 'd8admin.giveall') or (g.Ace or 'd8admin.give')
    return IsPlayerAceAllowed(source, ace) == true
end

local function rights(source)
    local r = {}
    for _, a in ipairs(ACTIONS) do r[a] = may(source, a) end
    r.give = mayGive(source, false)
    r.giveall = mayGive(source, true)
    return r
end

local function log(source, action, detail)
    local write = rawget(_G, 'LogAdminAction')
    if write then write(source, action, detail or '') end
    print(('%s: %s %s'):format(GetPlayerName(source) or tostring(source), action, detail or ''))
end

local function tell(source, text, kind) Notify(source, text, { type = kind or 'info' }) end

local function players()
    local list = {}
    for _, src in ipairs(GetPlayers()) do
        local p = GetPlayer(src)
        if p then
            local pos = p.position or {}
            list[#list + 1] = {
                source = src, name = p.name, admin = p.isAdmin == true, frozen = frozen[src] == true,
                x = math.floor(pos.x or 0), y = math.floor(pos.y or 0), z = math.floor(pos.z or 0),
            }
        end
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

local function show(source)
    TriggerClientEvent('d8-admin:show', source, {
        me = source, players = players(), rights = rights(source), names = names[source] == true, bans = Config.BanDurations,
        maxAmount = math.max(1, math.floor(tonumber((Config.Give or {}).MaxAmount) or 10000)),
    })
end

local function clean(s, max)
    s = tostring(s or ''):gsub('%c', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    return s:sub(1, max)
end

local function refreshNames()
    local watchers = {}
    for src in pairs(names) do watchers[#watchers + 1] = src end
    local online = {}
    for _, src in ipairs(GetPlayers()) do
        online[src] = true
        local p = GetPlayer(src)
        if p and p.position and #watchers > 0 then
            AddBlip('player' .. src, { pos = p.position, label = p.name, icon = 'ui_game_symbol_player', color = { r = 227, g = 84, b = 26 }, map = true, compass = true, visibleTo = watchers })
        else
            RemoveBlip('player' .. src)
        end
    end
    for src in pairs(names) do if not online[src] then names[src] = nil end end
    return #watchers
end

local function namesLoop()
    local ok, count = pcall(refreshNames)
    if ok and count > 0 then SetTimeout(math.max(1, Config.NamesSeconds) * 1000, namesLoop) end
end

Give.Setup({
    may = mayGive,
    log = function(source, text, data) log(source, 'give', text) end,
    tell = tell,
})

RegisterNetEvent('d8-admin:open', function()
    local source = source
    if not may(source) then tell(source, 'The admin menu is for staff.', 'error') return end
    show(source)
end)

RegisterNetEvent('d8-admin:act', function(action, target, data)
    local source = source
    data = type(data) == 'table' and data or {}
    if type(action) ~= 'string' then return end

    if action == 'mode' then
        local mode = data.mode
        if not may(source, 'modes') or (mode ~= 'fly' and mode ~= 'god' and mode ~= 'noclip' and mode ~= 'invisible') then return end
        TriggerClientEvent('d8-admin:mode', source, mode, data.on == true)
        log(source, mode .. (data.on == true and ' on' or ' off'))
        return
    end
    if action == 'names' then
        if not may(source, 'names') then return end
        local was = next(names) ~= nil
        names[source] = data.on == true or nil
        if next(names) ~= nil and not was then namesLoop() else refreshNames() end
        log(source, 'player names ' .. (data.on == true and 'on' or 'off'))
        show(source)
        return
    end

    if action == 'give' then
        -- the page sends the item's exact name; the server checks right, item, amount and quality again
        local who = data.everyone == true and 'all' or tostring(tonumber(target) or 0)
        local ok, line = Give.Give(source, who, type(data.item) == 'string' and data.item:sub(1, 128) or '', data.amount, data.quality)
        tell(source, line, ok and 'success' or 'error')
        return
    end

    target = tonumber(target)
    local t = target and GetPlayer(target)
    if not t then tell(source, 'That player is not online.', 'error') show(source) return end
    local who = t.name
    local ok, err = true, nil

    if action == 'goto' or action == 'bring' or action == 'spectate' then
        if not may(source, action == 'spectate' and 'spectate' or 'teleport') then return end
        local me = GetPlayer(source)
        if action == 'bring' then
            ok, err = SetPlayerPosition(target, me.position)
        else
            if action == 'spectate' then
                for _, mode in ipairs({ 'invisible', 'noclip', 'fly', 'god' }) do TriggerClientEvent('d8-admin:mode', source, mode, true) end
            end
            ok, err = SetPlayerPosition(source, { x = t.position.x, y = t.position.y + (action == 'spectate' and 3 or 0), z = t.position.z })
        end
        if ok then log(source, action, who) end
    elseif action == 'heal' then
        if not may(source, 'heal') then return end
        TriggerClientEvent('d8-admin:heal', target)
        log(source, 'heal', who)
    elseif action == 'revive' then
        if not may(source, 'revive') then return end
        ok, err = RevivePlayer(target)
        if ok then log(source, 'revive', who) end
    elseif action == 'kill' then
        if not may(source, 'kill') then return end
        ok, err = KillPlayer(target)
        if ok ~= false then ok = true log(source, 'kill', who) end
    elseif action == 'freeze' then
        if not may(source, 'freeze') then return end
        local on = not frozen[target]
        ok, err = SetPlayerHeld(target, on)
        if ok then
            frozen[target] = on or nil
            tell(target, on and 'A staff member is holding you in place.' or 'You can move again.')
            log(source, on and 'freeze' or 'unfreeze', who)
        end
    elseif action == 'message' then
        if not may(source, 'message') then return end
        local text = clean(data.text, 300)
        if #text == 0 then return end
        tell(target, 'Staff: ' .. text)
        log(source, 'message', who .. ': ' .. text)
    elseif action == 'kick' then
        if not may(source, 'kick') then return end
        local reason = clean(data.reason, 200)
        if #reason == 0 then reason = 'Kicked by staff' end
        DropPlayer(target, reason)
        log(source, 'kick', who .. ': ' .. reason)
    elseif action == 'ban' then
        if not may(source, 'ban') then return end
        local reason = clean(data.reason, 200)
        if #reason == 0 then reason = 'Banned by staff' end
        local duration = clean(data.duration, 12)
        if #duration == 0 then duration = 'permanent' end
        ok = BanPlayer(target, reason, duration) ~= false
        if ok then log(source, 'ban', ('%s %s: %s'):format(who, duration, reason)) else err = 'that did not work' end
    else
        return
    end

    if ok == false then tell(source, tostring(err or 'that did not work'), 'error') else tell(source, 'Done.', 'success') end
    show(source)
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    frozen[src] = nil
    if names[src] then names[src] = nil pcall(refreshNames) end
    pcall(RemoveBlip, 'player' .. tostring(src))
end)

RegisterCommand('admin', function(source)
    if may(source) then show(source) else tell(source, 'The admin menu is for staff.', 'error') end
end, false)

-- /giveitem <player | all> <item> [amount] [quality], also from the server console
RegisterCommand('giveitem', function(source, args)
    if source ~= 0 and not mayGive(source, false) then tell(source, 'You may not give items.', 'error') return end
    Give.Command(source, args)
end, false)
