-- Giving items (server/give.lua and client/give.lua) on stub natives: players and items by name, the checks, giving to
-- everyone with one line back, a full bag, a game that does not answer, and a name in the player's own language.
-- usage: luajit tests/give_test.lua <path to the resource>   (the same test is in d8-admin and orp-admin)
local dir = arg[1] or '.'
local failures, passes = 0, 0
local function check(ok, what)
    if ok then passes = passes + 1 else failures = failures + 1; print('FAIL ' .. what) end
end

local now, threads, timers = 0, {}, {}
local handlers, toClient, toServer, told, logged, dropped = {}, {}, {}, {}, {}, {}
local players = { [1] = { name = 'King Geoffrey' }, [2] = { name = 'Ray' }, [3] = { name = 'Raymond' }, [5] = { name = 'Mila' } }
local ITEMS = {
    { name = 'drinkJarBoiledWater', label = 'Bottled Water' },
    { name = 'drinkJarRiverWater', label = 'Murky Water' },
    { name = 'gunPistol', label = 'Pistol', quality = true },
    { name = 'gunBotT3JunkDrone', label = 'Junk Drone' },
}
local LOCAL = { gunPistol = 'Pistole' }   -- the player's game is in another language

local function env(side)
    local E = setmetatable({}, { __index = _G })
    E._G = E
    E.Config = { Give = { MaxAmount = 500, Never = { 'gunBotT3JunkDrone' }, AnswerMs = 1000, Message = 'Staff gave you {amount}x {item}.' } }
    E.GetCurrentResourceName = function() return 'test-admin' end
    E.GetPlayer = function(s) return players[s] end
    E.GetPlayers = function() local t = {} for s in pairs(players) do t[#t + 1] = s end table.sort(t) return t end
    E.GetGameItems = function(o)
        local q, out = (o.search or ''):lower(), {}
        for _, it in ipairs(ITEMS) do
            local label = side == 'client' and (LOCAL[it.name] or it.label) or it.label
            if it.name:lower():find(q, 1, true) or label:lower():find(q, 1, true) then
                out[#out + 1] = { name = it.name, label = label, quality = it.quality }
            end
        end
        return { total = #out, items = out }
    end
    E.TriggerClientEvent = function(n, target, ...) toClient[#toClient + 1] = { n = n, target = target, args = { ... } } end
    E.TriggerServerEvent = function(n, ...) toServer[#toServer + 1] = { n = n, args = { ... } } end
    E.RegisterNetEvent = function(n, a, b) handlers[side .. ':' .. n] = type(a) == 'function' and a or b end
    E.SetTimeout = function(ms, fn) timers[#timers + 1] = { at = now + ms, fn = fn } end
    E.CreateThread = function(fn) threads[#threads + 1] = coroutine.create(fn) end
    E.Wait = function() coroutine.yield() end
    E.GiveItem = function(target, item, count) dropped[#dropped + 1] = { target = target, item = item, count = count } return true end
    E.print = function() end
    return E
end
local S, C = env('server'), env('client')
local function load(file, E) local c = assert(loadfile(dir .. '/' .. file)); setfenv(c, E); c() end
load('server/give.lua', S)
load('client/give.lua', C)
local Give = S.Give
Give.Setup({
    may = function(source, everyone) return source == 1 or (source == 2 and not everyone) end,
    log = function(source, text, data) logged[#logged + 1] = { source = source, text = text, data = data } end,
    tell = function(source, text, kind) told[#told + 1] = { source = source, text = text, kind = kind } end,
})

-- the bags: player 5 has a full bag, player 3's game does not answer
local bags = { [1] = {}, [2] = {}, [5] = {} }
local fullBag = { [5] = true }
local function deliverAll()
    for _, m in ipairs(toClient) do
        if m.n == 'test-admin:giveDeliver' and not m.done then
            m.done = true
            local target = m.target
            if bags[target] then
                local item, count = m.args[2], m.args[3]
                C.GetLocalItemCount = function(i) return bags[target][i] or 0 end
                C.AddLocalItem = function(i, n) if not fullBag[target] then bags[target][i] = (bags[target][i] or 0) + n end return true end
                handlers['client:test-admin:giveDeliver'](m.args[1], item, count, m.args[4])
                local ack = table.remove(toServer)
                S.source = target
                handlers['server:test-admin:giveAck']((table.unpack or unpack)(ack.args))
            end
        end
    end
end
local function run(ms)
    for _ = 1, 20 do
        for i = #threads, 1, -1 do
            if coroutine.status(threads[i]) == 'dead' then table.remove(threads, i) else coroutine.resume(threads[i]) end
        end
        deliverAll()
    end
    now = now + ms
    for i = #timers, 1, -1 do if timers[i].at <= now then local t = table.remove(timers, i); t.fn() end end
end
local function lastTold(src) local m for _, t in ipairs(told) do if t.source == src then m = t end end return m end
local function wasTold(src, text) for _, t in ipairs(told) do if t.source == src and t.text:find(text, 1, true) then return true end end return false end

-- players and items by name
check(Give.FindPlayer('mila') == 5 and Give.FindPlayer('2') == 2, 'player by part of the name or number')
check(Give.FindPlayer('ray') == 2, 'an exact name wins over a longer one')
local p, why = Give.FindPlayer('ra')
check(p == nil and why:find('Ray') and why:find('Raymond'), 'more than one player: says which')
check(Give.FindItem('gunpistol') == 'gunPistol' and Give.FindItem('Pistol') == 'gunPistol', 'item by its name or its label')
local it, iwhy = Give.FindItem('water')
check(it == nil and iwhy:find('drinkJarBoiledWater') and iwhy:find('drinkJarRiverWater'), 'more than one item: says which ones are close')
check(Give.FindItem('nothing') == nil, 'an unknown item')

-- the checks, whatever a page sends
local ok, line = Give.Give(1, '2', 'gunBotT3JunkDrone', 1)
check(not ok and line:find('may not be given'), 'an item that may never be given')
ok, line = Give.Give(1, '2', 'gunPistol', 501)
check(not ok and line:find('between 1 and 500'), 'the most at a time')
ok = Give.Give(3, '2', 'gunPistol', 1)
check(not ok, 'no right: refused')
ok, line = Give.Give(2, 'all', 'gunPistol', 1)
check(not ok and line:find('everyone'), 'everyone at once needs its own right')

-- one player
ok, line = Give.Give(1, 'ray', 'gunPistol', 2, 4)
run(10)
check(ok and line == 'Gave 2x gunPistol (Q4) to Ray.' and bags[2].gunPistol == 2, 'one player: into the bag')
check(lastTold(2) and lastTold(2).text == 'Staff gave you 2x gunPistol.', 'the player gets a line')
check(logged[#logged].text == 'gave 2x gunPistol (Q4) to Ray' and logged[#logged].source == 1, 'in the admin log: who gave what to whom')

-- everyone: one with a full bag, one whose game does not answer (the server drops it at their feet)
told = {}
ok, line = Give.Give(0, 'all', 'drinkJarBoiledWater', 3)
check(ok and line:find('4 players'), 'everyone: started for the 4 players in the game')
run(10)
run(1200)
local final = lastTold(0)
check(final == nil, 'the console gets its line printed, not told')
local printed
S.print = function(t) printed = t end
told = {}
Give.Give(1, 'all', 'drinkJarBoiledWater', 1)
run(10)
run(1200)
final = lastTold(1)
check(final and final.text == 'Gave 1x drinkJarBoiledWater to 4 players, 2 had a full bag (it lies at their feet).',
    'everyone: one line back (' .. tostring(final and final.text) .. ')')
check(#dropped >= 1 and dropped[#dropped].target == 3, 'a game that does not answer: dropped at the feet by the server')

-- the command, and a name in the player's own language
toClient = {}
Give.Command(1, { 'mila', 'Pistole', '1' })
local ask
for _, m in ipairs(toClient) do if m.n == 'test-admin:giveResolve' then ask = m end end
check(ask and ask.target == 1 and ask.args[2] == 'Pistole', 'a name only the player\'s game knows: it is asked')
handlers['client:test-admin:giveResolve'](ask.args[1], ask.args[2])
local answer = table.remove(toServer)
check(answer.args[2] == 'gunPistol', 'the player\'s game finds it in its own language')
S.source = 1
handlers['server:test-admin:giveResolved'](answer.args[1], answer.args[2])
run(10)
check(wasTold(1, 'Gave 1x gunPistol to Mila.') and wasTold(1, 'Mila had a full bag: it lies at their feet.'), 'and the server gives it after checking it again (Mila\'s bag is full)')
told = {}
Give.Command(1, { 'mila', 'drinkJarBoiledWater', '7' })
run(10)
check(wasTold(1, 'Gave 7x drinkJarBoiledWater to Mila.'), '/giveitem mila drinkJarBoiledWater 7')
Give.Command(1, { 'mila' })
check(lastTold(1).text:find('Use: /giveitem'), 'too few words: how to use it')

print(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
