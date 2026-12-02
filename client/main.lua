-- vanta-pawnshop client: the blip, the counter prompt and the Vanta UI page. Everything the page shows (prices,
-- what you carry, your melt) comes from the server, and every button only asks the server.

local open = false

CreateThread(function()
    for _, loc in pairs(Config.PawnLocation) do
        local blip = AddBlipForCoord(loc.coords.x, loc.coords.y, loc.coords.z)
        SetBlipSprite(blip, 431)
        SetBlipDisplay(blip, 4)
        SetBlipScale(blip, 0.7)
        SetBlipAsShortRange(blip, true)
        SetBlipColour(blip, 5)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(Lang:t('info.title'))
        EndTextCommandSetBlipName(blip)
    end
end)

-- Texts the page needs, in the server's language
local function texts()
    local keys = { 'title', 'sell', 'melt', 'melt_pickup', 'nothing_to_sell', 'nothing_to_melt', 'submit', 'ready', 'ready_in' }
    local t = {}
    for _, k in ipairs(keys) do t[k] = Lang:t('info.' .. k, { value = '{v}' }) end
    return t
end

local function close()
    if not open then return end
    open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function openMenu()
    if open then return end
    local menu = Core.Functions.TriggerCallback('vanta-pawnshop:server:Menu')
    if not menu then return end -- the server said why (too far, closed)
    open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = menu, text = texts() })
end

-- The page's buttons: ask the server, then show what it sends back
local function relay(name, callback)
    RegisterNUICallback(name, function(data, cb)
        local menu = callback(type(data) == 'table' and data or {})
        if not menu then
            close()
            return cb({ ok = false })
        end
        cb({ ok = true, data = menu })
    end)
end

relay('sell', function(d) return Core.Functions.TriggerCallback('vanta-pawnshop:server:Sell', tostring(d.item or ''), tonumber(d.amount) or 0) end)
relay('melt', function(d) return Core.Functions.TriggerCallback('vanta-pawnshop:server:Melt', tostring(d.item or ''), tonumber(d.amount) or 0) end)
relay('pickup', function() return Core.Functions.TriggerCallback('vanta-pawnshop:server:Pickup') end)
relay('refresh', function() return Core.Functions.TriggerCallback('vanta-pawnshop:server:Menu') end)

RegisterNUICallback('close', function(_, cb)
    cb({})
    close()
end)

RegisterNUICallback('vantaAccent', function(_, cb)
    cb({ accent = exports['vanta-core']:GetUIAccent() })
end)

-- qb-pawnshop's event for opening the counter menu
RegisterNetEvent('qb-pawnshop:client:openMenu', openMenu)

CreateThread(function()
    Spots.Ready()
    for i, loc in pairs(Config.PawnLocation) do
        Spots.Add('vanta_pawnshop_' .. i, loc.coords, {
            label = Lang:t('info.open_pawn'), icon = 'fas fa-ring',
            length = loc.length, width = loc.width, heading = loc.heading, distance = loc.distance or 2.0,
            action = openMenu,
        })
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() and open then SetNuiFocus(false, false) end
end)
