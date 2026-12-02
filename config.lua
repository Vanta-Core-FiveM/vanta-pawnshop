Config = Config or {}

-- vanta-target is the default; set the UseTarget convar to false for [E] prompts instead.
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

Config.PawnLocation = {
    [1] = {
        coords = vector3(412.34, 314.81, 103.13),
        length = 1.5,
        width = 1.8,
        heading = 207.0,
        distance = 3.0,
    },
}
Config.ServerDistance = 4.0 -- how close (m) to a pawn counter the server wants you for every sale, melt and pickup

Config.BankMoney = false -- true: sales are paid into the bank instead of cash
Config.UseTimes = false  -- false: open 24/7. Hours use the in-game clock from vanta-weathersync (open when it isn't running)
Config.TimeOpen = 7      -- opening hour
Config.TimeClosed = 17   -- closing hour (open until it ends: 17 means until 17:59)
Config.SendMeltingText = true -- text the player (vanta-phone) when their melt is done; otherwise a notification

-- What the pawnshop buys and melts (prices, rewards and times) is in server/config.lua (server only).
