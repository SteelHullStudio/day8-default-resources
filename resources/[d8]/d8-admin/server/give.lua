-- Giving items to one player or to everybody: /giveitem <player | all> <item> [amount] [quality], also from the
-- server console, and the same from the admin menu. The same file is in d8-admin and orp-admin; each passes its own
-- rights, log and messages to Give.Setup. The server checks everything itself, whatever a page or a player sends.
--
-- The items go into the player's bag in their own game; what does not fit there lies at their feet (and if their game
-- does not answer, the server drops it at their feet).

Give = Give or {}

local hooks = {}
local pending = {}      -- token -> { target, item, count, quality, done(placedAll) }
local seq = 0
local RES = GetCurrentResourceName()

local function cfg()
    return (Config and Config.Give) or {}
end

-- hooks: may(source, everyone) -> bool, log(source, text, data), tell(source, text, kind)
function Give.Setup(h)
    hooks = h or {}
end

local function tell(source, text, kind)
    if source == 0 then print('[' .. RES .. '] ' .. text) return end
    if hooks.tell then hooks.tell(source, text, kind) end
end

local function lower(s) return type(s) == 'string' and s:lower() or '' end

-- =============================================================================
-- Finding players and items
-- =============================================================================

-- A player by number, or by (a part of) their name when only one fits. nil and why otherwise.
function Give.FindPlayer(query)
    query = tostring(query or '')
    local n = tonumber(query)
    if n and GetPlayer(n) then return n end
    local q, hits, exact = lower(query), {}, nil
    if q == '' then return nil, 'no player given' end
    for _, src in ipairs(GetPlayers()) do
        local p = GetPlayer(src)
        local nm = p and lower(p.name) or ''
        if nm == q then exact = src end
        if nm:find(q, 1, true) then hits[#hits + 1] = src end
    end
    if exact then return exact end
    if #hits == 1 then return hits[1] end
    if #hits == 0 then return nil, ('no player called "%s" is in the game'):format(query) end
    local names = {}
    for i = 1, math.min(#hits, 6) do names[#names + 1] = (GetPlayer(hits[i]) or {}).name or tostring(hits[i]) end
    return nil, ('more than one player fits "%s": %s'):format(query, table.concat(names, ', '))
end

local function search(q, limit)
    local fn = rawget(_G, 'GetGameItems')
    if type(fn) ~= 'function' then return {} end
    local ok, r = pcall(fn, { search = q, includeBlocks = true, includeDev = true, limit = limit or 12 })
    if ok and type(r) == 'table' and type(r.items) == 'table' then return r.items, tonumber(r.total) or #r.items end
    return {}, 0
end

-- The game's item name for what was typed: the name itself, or the label (in the server's language; a player's own
-- game finds it in their language, see Give.Resolve) when only one fits. nil, why and the close ones otherwise.
function Give.FindItem(query)
    query = tostring(query or '')
    if query == '' then return nil, 'no item given' end
    local q = lower(query)
    local items, total = search(query, 12)
    local byLabel = {}
    for _, it in ipairs(items) do
        if lower(it.name) == q then return it.name, nil, it end
        if lower(it.label) == q then byLabel[#byLabel + 1] = it end
    end
    if #byLabel == 1 then return byLabel[1].name, nil, byLabel[1] end
    if total == 1 and items[1] then return items[1].name, nil, items[1] end
    local close = {}
    for i = 1, math.min(#items, 6) do close[#close + 1] = items[i].name end
    if #close == 0 then return nil, ('no item called "%s"'):format(query), close end
    return nil, ('more than one item fits "%s": %s'):format(query, table.concat(close, ', ')), close
end

-- Whether the game knows this exact item name (for a name a page or a player's game sent).
function Give.ItemExists(name)
    if type(name) ~= 'string' or name == '' or #name > 128 or not name:match('^[%w_%-.:]+$') then return nil end
    for _, it in ipairs((search(name, 50))) do
        if lower(it.name) == lower(name) then return it.name, it end
    end
    return nil
end

local function never(name)
    for _, n in ipairs(cfg().Never or {}) do
        if lower(n) == lower(name) then return true end
    end
    return false
end

-- =============================================================================
-- Giving
-- =============================================================================

local function deliver(target, item, count, quality, done)
    seq = seq + 1
    local token = ('%d_%d'):format(os.time(), seq)
    local entry = { target = target, item = item, count = count, quality = quality, done = done }
    pending[token] = entry
    TriggerClientEvent(RES .. ':giveDeliver', target, token, item, count, quality)
    SetTimeout(math.max(500, tonumber(cfg().AnswerMs) or 3500), function()
        local e = pending[token]
        if not e then return end
        pending[token] = nil
        -- the player's game did not answer: the server drops the items at their feet
        local ok = false
        if GetPlayer(e.target) then
            ok = (pcall(GiveItem, e.target, e.item, e.count, e.quality > 0 and e.quality or nil))
        end
        e.done(ok, false)
    end)
end

RegisterNetEvent(RES .. ':giveAck', {
    rate = 20,
    burst = 40,
    maxBytes = 128,
    args = { { type = 'string', max = 40 }, 'boolean', 'number' },
}, function(token, ok, placed)
    local e = pending[token]
    if not e or e.target ~= source then return end
    pending[token] = nil
    if ok then
        e.done(true, (tonumber(placed) or 0) >= e.count)
    else
        local fine = (pcall(GiveItem, e.target, e.item, e.count, e.quality > 0 and e.quality or nil))
        e.done(fine, false)
    end
end)

local function textFor(item, count, quality)
    return ('%dx %s%s'):format(count, item, quality > 0 and (' (Q' .. quality .. ')') or '')
end

-- Gives item to who ('all', a player number, or a part of a name). admin: the staff member (0 = console).
-- itemQuery: what was typed or picked. A page sends exact names; a player's game may have found the name already.
-- Returns true or false and one line for whoever asked; reply(text, ok) gets the final line for 'all'.
function Give.Give(admin, who, itemQuery, amount, quality, reply)
    local everyone = lower(who) == 'all' or lower(who) == 'everyone' or who == -1
    if admin ~= 0 and not (hooks.may and hooks.may(admin, everyone)) then
        return false, everyone and 'You may not give items to everyone.' or 'You may not give items.'
    end
    local item, why, close = Give.ItemExists(itemQuery)
    if not item then item, why, close = Give.FindItem(itemQuery) end
    if not item then return false, why, close end
    if never(item) then return false, item .. ' may not be given on this server.' end
    local most = math.max(1, math.floor(tonumber(cfg().MaxAmount) or 10000))
    local count = math.floor(tonumber(amount) or 1)
    if count ~= count or count < 1 or count > most then return false, ('The amount must be between 1 and %d.'):format(most) end
    local q = math.floor(tonumber(quality) or 0)
    if q ~= q or q < 0 then q = 0 end
    if q > 6 then q = 6 end
    local what = textFor(item, count, q)
    local adminName = admin == 0 and 'the console' or ((GetPlayer(admin) or {}).name or tostring(admin))

    local function told(target)
        if cfg().Tell ~= false and target ~= admin then
            local msg = (cfg().Message or 'Staff gave you {amount}x {item}.'):gsub('{amount}', tostring(count)):gsub('{item}', item)
                :gsub('{quality}', tostring(q))
            tell(target, msg, 'info')
        end
    end

    if not everyone then
        local target, pwhy = Give.FindPlayer(who)
        if not target then return false, pwhy end
        local tname = (GetPlayer(target) or {}).name or tostring(target)
        deliver(target, item, count, q, function(ok, inBag)
            if not ok then tell(admin, ('Could not give %s to %s.'):format(what, tname), 'error') return end
            told(target)
            if not inBag then tell(admin, ('%s had a full bag: it lies at their feet.'):format(tname), 'info') end
        end)
        if hooks.log then hooks.log(admin, ('gave %s to %s'):format(what, tname), { item = item, count = count, quality = q, target = target }) end
        return true, ('Gave %s to %s.'):format(what, tname)
    end

    -- everybody in the game now, one player per tick, and one line when all have answered
    local list = GetPlayers()
    if #list == 0 then return false, 'Nobody is in the game.' end
    local left, given, feet, failed = #list, 0, 0, 0
    local function finish()
        left = left - 1
        if left > 0 then return end
        local line = ('Gave %s to %d player%s'):format(what, given, given == 1 and '' or 's')
        if feet > 0 then line = line .. (', %d had a full bag (it lies at their feet)'):format(feet) end
        if failed > 0 then line = line .. (', %d could not get it'):format(failed) end
        line = line .. '.'
        if reply then reply(line, failed == 0) else tell(admin, line, failed == 0 and 'success' or 'error') end
    end
    CreateThread(function()
        for _, target in ipairs(list) do
            if GetPlayer(target) then
                deliver(target, item, count, q, function(ok, inBag)
                    if ok then
                        given = given + 1
                        if not inBag then feet = feet + 1 end
                        told(target)
                    else
                        failed = failed + 1
                    end
                    finish()
                end)
            else
                failed = failed + 1
                finish()
            end
            Wait(0)
        end
    end)
    if hooks.log then hooks.log(admin, ('gave %s to everyone (%d players)'):format(what, #list), { item = item, count = count, quality = q, target = 'all' }) end
    return true, ('Giving %s to %d players...'):format(what, #list)
end

-- A player typed a name in their own language: their game found it (Give.Resolve on the client); it is checked again.
RegisterNetEvent(RES .. ':giveResolved', {
    rate = 4,
    burst = 8,
    maxBytes = 512,
    args = { { type = 'string', max = 64 }, { type = 'string', max = 160 } },
}, function(token, name)
    local w = Give.waiting and Give.waiting[token]
    if not w or w.admin ~= source then return end
    Give.waiting[token] = nil
    w.run(name ~= '' and name or nil)
end)

-- /giveitem <player | all> <item> [amount] [quality]
function Give.Command(source, args)
    args = args or {}
    if #args < 2 then
        tell(source, 'Use: /giveitem <player | all> <item> [amount] [quality]', 'info')
        return
    end
    local who, amount, quality = args[1], nil, nil
    local rest = {}
    for i = 2, #args do rest[#rest + 1] = args[i] end
    -- the last one or two words may be numbers: amount and quality
    if #rest >= 2 and tonumber(rest[#rest]) and tonumber(rest[#rest - 1]) and #rest >= 3 then
        quality = table.remove(rest); amount = table.remove(rest)
    elseif #rest >= 2 and tonumber(rest[#rest]) then
        amount = table.remove(rest)
    end
    local query = table.concat(rest, ' ')
    local function run(resolved)
        local ok, line = Give.Give(source, who, resolved or query, amount, quality)
        tell(source, line, ok and 'success' or 'error')
    end
    if source ~= 0 and not Give.ItemExists(query) and not Give.FindItem(query) then
        -- not the game's name: maybe a name in the player's own language, which only their game knows
        Give.waiting = Give.waiting or {}
        seq = seq + 1
        local token = 'r' .. seq
        Give.waiting[token] = { admin = source, run = run }
        TriggerClientEvent(RES .. ':giveResolve', source, token, query)
        SetTimeout(2500, function()
            local w = Give.waiting[token]
            if w then Give.waiting[token] = nil; run(nil) end
        end)
        return
    end
    run(nil)
end
