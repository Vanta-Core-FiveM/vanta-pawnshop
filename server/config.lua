-- What the pawnshop buys and melts. Loaded on the SERVER only.

-- Each price is rolled once on the server when the resource starts, between min and max (qb rolled it separately
-- on every client and the server, then paid whatever the client sent).
Config.PawnItems = {
    { item = 'goldchain', price = { 50, 100 } },
    { item = 'diamond_ring', price = { 50, 100 } },
    { item = 'rolex', price = { 50, 100 } },
    { item = 'tenkgoldchain', price = { 50, 100 } },
    { item = 'tablet', price = { 50, 100 } },
    { item = 'iphone', price = { 50, 100 } },
    { item = 'samsungphone', price = { 50, 100 } },
    { item = 'laptop', price = { 50, 100 } },
}
Config.PriceRefreshMinutes = 0 -- above 0: roll new prices this often

-- meltTime is minutes per item; rewards are per item melted
Config.MeltingItems = {
    { item = 'goldchain', rewards = { { item = 'goldbar', amount = 2 } }, meltTime = 0.15 },
    { item = 'diamond_ring', rewards = { { item = 'diamond', amount = 1 }, { item = 'goldbar', amount = 1 } }, meltTime = 0.15 },
    { item = 'rolex', rewards = { { item = 'diamond', amount = 1 }, { item = 'goldbar', amount = 1 }, { item = 'electronickit', amount = 1 } }, meltTime = 0.15 },
    { item = 'tenkgoldchain', rewards = { { item = 'diamond', amount = 5 }, { item = 'goldbar', amount = 1 } }, meltTime = 0.15 },
}

Config.MaxPerSale = 100 -- most items sold or melted in one go
