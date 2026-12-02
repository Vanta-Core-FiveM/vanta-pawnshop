-- Tests for vanta-pawnshop's server, run with stock Lua 5.4 against fake natives, a fake Vanta Core and a fake
-- vanta-inventory. Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local V = {}
V.__index = V
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__add = function(a, b) return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function joaat(s) local h = 0 for i = 1, #s do h = (h * 31 + s:lower():byte(i)) % 4294967296 end return h end
local now = 100000
function GetGameTimer() return now end
local threads = {}
function CreateThread(fn) threads[#threads + 1] = fn end
function Wait() end
local timeouts = {}
function SetTimeout(ms, fn) timeouts[#timeouts + 1] = { ms = ms, fn = fn } end
function GetConvar(_, d) return d end
local resources = { ['vanta-inventory'] = 'started', ['vanta-phone'] = 'started' }
function GetResourceState(name) return resources[name] or 'missing' end
local clock = 0
local realTime = os.time
os.time = function() return 1000000 + clock end
local rolls = {}
math.random = function(a, b) local r = table.remove(rolls, 1) if a and b then return r or a end return r or 0.5 end

local peds = {}
function GetPlayerPed(id) id = tonumber(id) return peds[id] and (1000 + id) or 0 end
function GetEntityCoords(e) return peds[e - 1000] end
local boxes = {}
function TriggerClientEvent(name, _, item, kind) if name == 'vanta-inventory:client:ItemBox' then boxes[#boxes + 1] = kind end end
local net, handlers = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end

-- ── fake core and inventory ──
VantaCore = { Shared = {} }
loadFile('../vanta-core/shared/items.lua')
local players, callbacks, notes, texts = {}, {}, {}, {}
local Core = { Functions = {}, Shared = { Items = VantaCore.Shared.Items } }
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.GetPlayerByCitizenId(cid) for _, p in pairs(players) do if p.PlayerData.citizenid == cid then return p end end end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end

local bags = {}
local full = {} -- [src] = true: no room
local order = {}
local inventory = {}
function inventory:GetItemCount(src, item) return (bags[src] or {})[item] or 0 end
function inventory:RemoveItem(src, item, n)
    if type(n) ~= 'number' or n < 1 or math.type(n) ~= 'integer' then return false end
    if ((bags[src] or {})[item] or 0) < n then return false end
    bags[src][item] = bags[src][item] - n
    order[#order + 1] = 'remove'
    return true
end
function inventory:CanAddItem(src) return not full[src] end
function inventory:AddItem(src, item, n)
    if full[src] then return false end
    bags[src][item] = ((bags[src] or {})[item] or 0) + n
    return true
end
exports = setmetatable({}, {
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return inventory end
        if name == 'vanta-phone' then return { SendText = function(_, from, to, text) texts[#texts + 1] = { from = from, to = to, text = text } end } end
        if name == 'vanta-weathersync' then return { getTime = function() return clock_hour or 12, 0 end } end
    end,
})

local function join(id, pos, items)
    peds[id] = pos
    bags[id] = items or {}
    local p = { PlayerData = { source = id, citizenid = 'C' .. id, money = { cash = 0, bank = 0 }, charinfo = { phone = '555' .. id }, metadata = {} }, Functions = {} }
    function p.Functions.AddMoney(kind, n) order[#order + 1] = 'pay' p.PlayerData.money[kind] = p.PlayerData.money[kind] + n return true end
    function p.Functions.SetMetaData(k, v) p.PlayerData.metadata[k] = v end
    players[id] = p
    return p
end
local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function cbk(name, src, ...) local r callbacks[name](src, function(v) r = v end, ...) return r end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i] end end end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/config.lua')
loadFile('server/main.lua')
local Pawn = VantaPawn
rolls = { 70 }
threads[1]() -- rolls the prices
local counter = Config.PawnLocation[1].coords

-- ── prices are the server's ──
check('the server rolls the price', Pawn.Price('goldchain') == 70)
check('items the shop doesn\'t buy have no price', Pawn.Price('water_bottle') == nil)

local A = join(1, counter + vector3(1, 0, 0), { goldchain = 5, water_bottle = 3, rolex = 2 })
from(1, 'qb-pawnshop:server:sellPawnItems', 'goldchain', 2, 999999)
check('the client\'s price is ignored (qb paid amount × whatever price the client sent)', A.PlayerData.money.cash == 140, A.PlayerData.money.cash)
check('the items are taken before paying', order[1] == 'remove' and order[2] == 'pay')
check('and only what was sold', bags[1].goldchain == 3)
now = now + 1000
from(1, 'qb-pawnshop:server:sellPawnItems', 'water_bottle', 3, 100)
check('items the shop doesn\'t buy can\'t be sold (qb sold any item)', bags[1].water_bottle == 3 and A.PlayerData.money.cash == 140)
now = now + 1000
cbk('vanta-pawnshop:server:Sell', 1, 'goldchain', 50)
check('asking for more than you have sells what you have', bags[1].goldchain == 0 and A.PlayerData.money.cash == 140 + 3 * 70)
now = now + 1000
local cash = A.PlayerData.money.cash
cbk('vanta-pawnshop:server:Sell', 1, 'rolex', -5)
cbk('vanta-pawnshop:server:Sell', 1, 'rolex', 0.5)
check('negative or fractional amounts sell nothing', bags[1].rolex == 2 and A.PlayerData.money.cash == cash)
cbk('vanta-pawnshop:server:Sell', 1, 'rolex', 1)
check('sales are rate limited', bags[1].rolex == 2)
now = now + 1000

-- ── at the counter only ──
peds[1] = vector3(0, 0, 0)
cbk('vanta-pawnshop:server:Sell', 1, 'rolex', 1)
check('selling from across the map is refused', bags[1].rolex == 2 and lastNote(1).text == Lang:t('error.too_far'))
check('the menu too', cbk('vanta-pawnshop:server:Menu', 1) == nil)
peds[1] = counter
now = now + 1000

-- ── opening hours (server side) ──
Config.UseTimes = true
resources['vanta-weathersync'] = 'started'
clock_hour = 3
cbk('vanta-pawnshop:server:Sell', 1, 'rolex', 1)
check('closed at night (qb only checked hours on the client)', bags[1].rolex == 2 and lastNote(1).text == Lang:t('info.pawn_closed', { value = 7, value2 = 17 }))
check('the menu says closed', cbk('vanta-pawnshop:server:Menu', 1) == nil)
clock_hour = 17
now = now + 1000
cbk('vanta-pawnshop:server:Sell', 1, 'rolex', 1)
check('open until the closing hour ends', bags[1].rolex == 1)
Config.UseTimes = false
now = now + 1000

-- ── the menu ──
bags[1].goldchain = 4
local menu = cbk('vanta-pawnshop:server:Menu', 1)
check('the menu lists what you carry with server prices', menu and #menu.sell == 2 and menu.sell[1].price == 70 and menu.sell[1].have == 4)
check('and what can be melted', menu and #menu.melt == 2)

-- ── melting ──
from(1, 'qb-pawnshop:server:meltItemRemove', 'goldchain', 2, { reward = { { item = 'weapon_rpg', amount = 50 } }, time = 0 })
local melt = A.PlayerData.metadata.pawnmelt
check('melting takes the items now', bags[1].goldchain == 2)
check('rewards come from server config, not the client (qb took them from the client)', melt and melt.left.goldbar == 4 and melt.left.weapon_rpg == nil)
check('and the time too', melt and melt.readyAt == os.time() + math.ceil(2 * 0.15 * 60))
now = now + 1000
cbk('vanta-pawnshop:server:Melt', 1, 'goldchain', 1)
check('one melt at a time', bags[1].goldchain == 2 and lastNote(1).text == Lang:t('error.already_melting'))
now = now + 1000
from(1, 'qb-pawnshop:server:pickupMelted', { items = { { amount = 100, item = { reward = { { item = 'goldbar', amount = 100 } } } } } })
check('no pickup before the server\'s time (qb\'s timer ran on the client)', (bags[1].goldbar or 0) == 0 and lastNote(1).text == Lang:t('error.nothing_ready'))
local B = join(2, counter, {})
now = now + 1000
from(2, 'qb-pawnshop:server:pickupMelted', { items = { { amount = 100, item = { reward = { { item = 'goldbar', amount = 100 } } } } } })
check('nobody gets items they never melted (qb gave whatever list the client sent)', (bags[2].goldbar or 0) == 0)
clock = clock + 18
now = now + 1000
full[1] = true
cbk('vanta-pawnshop:server:Pickup', 1)
check('a full inventory keeps the rewards waiting (qb lost them)', (bags[1].goldbar or 0) == 0 and A.PlayerData.metadata.pawnmelt and A.PlayerData.metadata.pawnmelt.left.goldbar == 4)
full[1] = nil
now = now + 1000
cbk('vanta-pawnshop:server:Pickup', 1)
check('pickup when done gives the config rewards', bags[1].goldbar == 4)
check('and clears the melt', A.PlayerData.metadata.pawnmelt == nil)
now = now + 1000
cbk('vanta-pawnshop:server:Pickup', 1)
check('a second pickup gives nothing', bags[1].goldbar == 4)
peds[1] = vector3(0, 0, 0)
now = now + 1000
cbk('vanta-pawnshop:server:Melt', 1, 'goldchain', 1)
check('melting from far away is refused (qb didn\'t check)', bags[1].goldchain == 2)
peds[1] = counter

-- ── the ready text ──
now = now + 1000
cbk('vanta-pawnshop:server:Melt', 1, 'rolex', 1)
local t = timeouts[#timeouts]
t.fn()
check('a text when the melt is done (vanta-phone)', #texts == 1 and texts[1].to == '5551' and texts[1].text == Lang:t('info.message'))
check('the melt is kept on the character (survives relogs)', A.PlayerData.metadata.pawnmelt ~= nil and A.PlayerData.metadata.pawnmelt.item == 'rolex')
handlers['Vanta:Server:PlayerLoaded'](A)
check('a melt waiting at login is announced again', #timeouts >= 2)

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("'(%l+%.[%w_]+)'") do
        if key:match('^error%.') or key:match('^info%.') or key:match('^success%.') then check('English has ' .. key, Lang:t(key) ~= key) end
    end
end
for _, k in ipairs({ 'title', 'sell', 'melt', 'melt_pickup', 'nothing_to_sell', 'nothing_to_melt', 'submit', 'ready', 'ready_in' }) do
    check('English has info.' .. k, Lang:t('info.' .. k) ~= 'info.' .. k)
end

-- ── the client files and locales at least load ──
for _, file in ipairs({ 'client/main.lua', 'lib/client.lua', 'lib/spots.lua', 'fxmanifest.lua' }) do
    local ok, err = loadfile(file)
    check(file .. ' compiles', ok ~= nil, err)
end
for _, lang in ipairs({ 'cs', 'da', 'de', 'es', 'fi', 'fr', 'it', 'nl', 'pt-br', 'pt', 'sv', 'tc' }) do
    local ok, err = loadfile('locales/' .. lang .. '.lua')
    check('locales/' .. lang .. '.lua compiles', ok ~= nil, err)
end

os.time = realTime
realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
