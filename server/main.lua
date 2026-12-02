-- vanta-pawnshop server. It owns the prices, the opening hours and the melting. A client only asks: "sell this
-- many of this item", "melt this many", "pick up my melt". The server checks the player is at a counter while
-- the shop is open, clamps the amount to what they carry, takes the items first and only then pays (or starts
-- the melt) from server config. Melting is timed on the server and kept on the character, so it survives
-- relogs and restarts.

Core = exports['vanta-core']:GetCoreObject()
AddEventHandler('Vanta:Server:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local Pawn = {}
VantaPawn = Pawn -- for the tests

local META = 'pawnmelt' -- character metadata: { item, amount, readyAt (os.time), left = { [reward] = amount } }
local Prices = {}       -- [item] = price, rolled on the server
local lastAction = {}   -- [src] = ms, a small rate limit

local function now() return GetGameTimer() end
local function inv() return exports['vanta-inventory'] end

local function notify(src, key, kind, subs, length)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'error', length)
end

local function label(item)
    local i = Core.Shared.Items[item]
    return i and i.label or item
end

local function itemBox(src, item, kind)
    if Core.Shared.Items[item] then TriggerClientEvent('vanta-inventory:client:ItemBox', src, Core.Shared.Items[item], kind) end
end

-- ── Prices ─────────────────────────────────────────────────────────────────

function Pawn.RollPrices()
    Prices = {}
    for _, p in ipairs(Config.PawnItems) do
        local price = p.price
        if type(price) == 'table' then price = math.random(price[1], price[2] or price[1]) end
        price = math.tointeger(tonumber(price))
        if price and price > 0 and Core.Shared.Items[p.item] then Prices[p.item] = price end
    end
end

function Pawn.Price(item) return Prices[item] end

local function meltRule(item)
    for _, m in ipairs(Config.MeltingItems) do if m.item == item then return m end end
end

-- ── Checks ─────────────────────────────────────────────────────────────────

--- Is the shop open now (in-game hour from vanta-weathersync)?
function Pawn.IsOpen()
    if not Config.UseTimes then return true end
    if GetResourceState('vanta-weathersync') ~= 'started' then return true end
    local ok, hour = pcall(function() return exports['vanta-weathersync']:getTime() end)
    hour = ok and tonumber(hour)
    if not hour then return true end
    return hour >= Config.TimeOpen and hour <= Config.TimeClosed
end

--- Is src standing at a pawn counter?
function Pawn.AtCounter(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local here = GetEntityCoords(ped)
    for _, loc in pairs(Config.PawnLocation) do
        if #(here - loc.coords) <= Config.ServerDistance then return true end
    end
    return false
end

--- The player, if src may deal with the shop right now (rate limit, at a counter, open). Notifies why not
--- unless quiet.
local function dealer(src, rateLimit, quiet)
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return nil end
    if rateLimit then
        if lastAction[src] and now() - lastAction[src] < 750 then return nil end
        lastAction[src] = now()
    end
    if not Pawn.AtCounter(src) then
        if not quiet then notify(src, 'error.too_far') end
        return nil
    end
    if not Pawn.IsOpen() then
        if quiet then return nil end
        notify(src, 'info.pawn_closed', 'error', { value = Config.TimeOpen, value2 = Config.TimeClosed })
        return nil
    end
    return Player
end

local function count(src, item)
    local ok, n = pcall(function() return inv():GetItemCount(src, item) end)
    return ok and tonumber(n) or 0
end

--- A whole number between 1 and both what they carry and Config.MaxPerSale, or nil.
function Pawn.Clamp(src, item, amount)
    amount = math.tointeger(tonumber(amount))
    if not amount or amount < 1 then return nil end
    return math.min(amount, count(src, item), Config.MaxPerSale)
end

-- ── Selling ────────────────────────────────────────────────────────────────

--- Sells `amount` of `item`. The price is the server's; the items are taken before the money is paid.
function Pawn.Sell(src, item, amount)
    local Player = dealer(src, true)
    if not Player or type(item) ~= 'string' then return false end
    local price = Prices[item]
    if not price then return false end
    local n = Pawn.Clamp(src, item, amount)
    if not n or n < 1 then notify(src, 'error.no_items') return false end
    if not inv():RemoveItem(src, item, n, false, 'vanta-pawnshop:sell') then notify(src, 'error.no_items') return false end
    itemBox(src, item, 'remove')
    local total = n * price
    Player.Functions.AddMoney(Config.BankMoney and 'bank' or 'cash', total, 'vanta-pawnshop:sell')
    notify(src, 'success.sold', 'success', { value = n, value2 = label(item), value3 = total })
    return true
end

-- ── Melting ────────────────────────────────────────────────────────────────

local function meltOf(Player)
    local m = Player.PlayerData.metadata and Player.PlayerData.metadata[META]
    return type(m) == 'table' and m.item and m or nil
end

local function tellReady(citizenid)
    local Player = Core.Functions.GetPlayerByCitizenId(citizenid)
    if not Player or not meltOf(Player) then return end
    local src = Player.PlayerData.source
    local phone = Player.PlayerData.charinfo and Player.PlayerData.charinfo.phone
    if Config.SendMeltingText and phone and GetResourceState('vanta-phone') == 'started' then
        local ok = pcall(function() exports['vanta-phone']:SendText(Lang:t('info.title'), phone, Lang:t('info.message')) end)
        if ok then return end
    end
    notify(src, 'info.message', 'success')
end

--- Starts melting `amount` of `item`: the items are taken now, the rewards come from config at pickup.
function Pawn.Melt(src, item, amount)
    local Player = dealer(src, true)
    if not Player or type(item) ~= 'string' then return false end
    local rule = meltRule(item)
    if not rule then return false end
    if meltOf(Player) then notify(src, 'error.already_melting') return false end
    local n = Pawn.Clamp(src, item, amount)
    if not n or n < 1 then notify(src, 'error.no_melt') return false end
    if not inv():RemoveItem(src, item, n, false, 'vanta-pawnshop:melt') then notify(src, 'error.no_items') return false end
    itemBox(src, item, 'remove')
    local seconds = math.ceil(n * rule.meltTime * 60)
    local left = {}
    for _, r in ipairs(rule.rewards) do left[r.item] = (left[r.item] or 0) + n * r.amount end
    Player.Functions.SetMetaData(META, { item = item, amount = n, readyAt = os.time() + seconds, left = left })
    notify(src, 'info.melt_wait', 'primary', { value = math.ceil(seconds / 6) / 10 })
    local citizenid = Player.PlayerData.citizenid
    SetTimeout(seconds * 1000, function() tellReady(citizenid) end)
    return true
end

--- Hands over a finished melt. Rewards that don't fit stay waiting for the next pickup (qb lost them).
function Pawn.Pickup(src)
    local Player = dealer(src, true)
    if not Player then return false end
    local melt = meltOf(Player)
    if not melt or os.time() < (tonumber(melt.readyAt) or math.huge) then notify(src, 'error.nothing_ready') return false end
    local left = {}
    for item, n in pairs(melt.left or {}) do
        local ok = false
        local canAdd = pcall(function() ok = inv():CanAddItem(src, item, n) end) and ok
        if canAdd and inv():AddItem(src, item, n, false, false, 'vanta-pawnshop:melt') then
            itemBox(src, item, 'add')
            notify(src, 'success.items_received', 'success', { value = n, value2 = label(item) })
        else
            left[item] = n
            notify(src, 'error.inventory_full', 'error', { value = label(item) }, 7500)
        end
    end
    if next(left) then
        melt.left = left
        Player.Functions.SetMetaData(META, melt)
        return false
    end
    Player.Functions.SetMetaData(META, nil)
    return true
end

-- ── The menu ───────────────────────────────────────────────────────────────

--- What the counter shows src: what they can sell and melt (with server prices) and their melt.
function Pawn.Menu(src, quiet)
    local Player = dealer(src, false, quiet)
    if not Player then return nil end
    local sell, melt = {}, {}
    for _, p in ipairs(Config.PawnItems) do
        local n = Prices[p.item] and count(src, p.item) or 0
        if n > 0 then sell[#sell + 1] = { item = p.item, label = label(p.item), price = Prices[p.item], have = n } end
    end
    for _, m in ipairs(Config.MeltingItems) do
        local n = count(src, m.item)
        if n > 0 then
            local gives = {}
            for _, r in ipairs(m.rewards) do gives[#gives + 1] = r.amount .. ' x ' .. label(r.item) end
            melt[#melt + 1] = { item = m.item, label = label(m.item), have = n, seconds = math.ceil(m.meltTime * 60), gives = table.concat(gives, ', ') }
        end
    end
    local current = meltOf(Player)
    local status
    if current then
        status = { label = label(current.item), amount = current.amount, readyIn = math.max(0, (tonumber(current.readyAt) or 0) - os.time()) }
    end
    return { sell = sell, melt = melt, melting = status, max = Config.MaxPerSale }
end

Core.Functions.CreateCallback('vanta-pawnshop:server:Menu', function(source, cb) cb(Pawn.Menu(source)) end)
Core.Functions.CreateCallback('vanta-pawnshop:server:Sell', function(source, cb, item, amount)
    Pawn.Sell(source, item, amount)
    cb(Pawn.Menu(source, true))
end)
Core.Functions.CreateCallback('vanta-pawnshop:server:Melt', function(source, cb, item, amount)
    Pawn.Melt(source, item, amount)
    cb(Pawn.Menu(source, true))
end)
Core.Functions.CreateCallback('vanta-pawnshop:server:Pickup', function(source, cb)
    Pawn.Pickup(source)
    cb(Pawn.Menu(source, true))
end)

-- qb-pawnshop's events, for anything that still sends them: the client's price and reward list are ignored.
RegisterNetEvent('qb-pawnshop:server:sellPawnItems', function(item, amount) Pawn.Sell(source, item, amount) end)
RegisterNetEvent('qb-pawnshop:server:meltItemRemove', function(item, amount) Pawn.Melt(source, item, amount) end)
RegisterNetEvent('qb-pawnshop:server:pickupMelted', function() Pawn.Pickup(source) end)

-- ── Start ──────────────────────────────────────────────────────────────────

CreateThread(function()
    Pawn.RollPrices()
    if (Config.PriceRefreshMinutes or 0) <= 0 then return end
    while true do
        Wait(Config.PriceRefreshMinutes * 60000)
        Pawn.RollPrices()
    end
end)

-- A melt that finished while its owner was away: tell them when they're back
AddEventHandler('Vanta:Server:PlayerLoaded', function(Player)
    local melt = Player and Player.PlayerData and meltOf(Player)
    if not melt then return end
    local wait = math.max(0, (tonumber(melt.readyAt) or 0) - os.time())
    local citizenid = Player.PlayerData.citizenid
    SetTimeout(wait * 1000 + 5000, function() tellReady(citizenid) end)
end)

AddEventHandler('playerDropped', function()
    lastAction[source] = nil
end)
