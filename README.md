# vanta-pawnshop

Pawn shop for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-pawnshop.

- **Selling:** at the counter, a Vanta UI page lists the valuables you carry (gold chains, rings, watches, phones,
  laptops...) with today's price. Pick an amount and sell; you're paid in cash (or bank with `Config.BankMoney`).
- **Melting:** hand in gold jewellery and watches to be melted into gold bars and diamonds. It takes a while per
  item; you get a text (vanta-phone) when it's done and pick it up at the counter. The melt is kept on your
  character, so it survives logging out and restarts.
- **Opening hours:** with `Config.UseTimes`, the shop only trades between `Config.TimeOpen` and `Config.TimeClosed`
  on the in-game clock.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core)
- [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory)
- [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target), optional (without it: an `[E]` prompt)
- [vanta-weathersync](https://github.com/Vanta-Core-FiveM/vanta-weathersync), optional (the clock for opening hours)
- [vanta-phone](https://github.com/Vanta-Core-FiveM/vanta-phone), optional (the "melt is done" text)

## Installation

Put this folder in your `resources` directory and add, after `vanta-core` and `vanta-inventory`:

```cfg
ensure vanta-pawnshop
```

It also answers to the `qb-pawnshop` name. The counter, hours and payout settings are in `config.lua`; what the
shop buys and melts (price ranges, rewards, melt times) is in `server/config.lua`, which only the server loads.

### For other resources

qb-pawnshop's events still work and go through the same checks (the price and reward list they used to carry are
ignored): `qb-pawnshop:server:sellPawnItems` (item, amount), `qb-pawnshop:server:meltItemRemove` (item, amount),
`qb-pawnshop:server:pickupMelted`. `qb-pawnshop:client:openMenu` opens the counter.

## Security

The server owns the prices, the hours and the melting. A client can only ask to sell or melt an item and an amount,
or to pick up its melt:

- **Where and when:** every sale, melt and pickup checks you stand at a counter and the shop is open (in-game hour
  from vanta-weathersync, on the server).
- **What:** only items in the server's list; the amount is clamped to a whole number between 1 and what you carry
  (and `Config.MaxPerSale`).
- **Money:** the items are removed first, then you're paid the server's price.
- **Melting:** the server sets the time and the rewards from config, stores them on the character and only hands
  them over once that time has passed. One melt at a time.
- Rate limited, and prices are rolled once on the server (optionally refreshed).

### Changes from qb-pawnshop

- **Anyone could print money:** `qb-pawnshop:server:sellPawnItems` paid `amount × price` with the price sent by the
  client, for any item at all (a water bottle for $1,000,000 each).
- **Anyone could spawn any item:** `qb-pawnshop:server:pickupMelted` gave whatever item list and amounts the client
  sent, without having melted anything. `meltItemRemove` also took the rewards and the melt time from the client.
- **The melt timer and the opening hours were only on the client**, so both could be skipped.
- Melting had no distance check.
- Prices were rolled separately by each client (`math.random` in the shared config), so every player saw and got
  a different price. They're now rolled once on the server.
- A full inventory at pickup lost the rewards; now they stay waiting for the next pickup.
- The melt was only in the client's memory: logging out lost it. It's now on the character.
- The distance check permanently banned a player (a database ban) for standing a few metres too far from the
  counter. It now just refuses.
- The finished-melt mail used qb-phone's client mail event; it's now a vanta-phone text sent by the server.
- Replaced qb-menu, qb-input and PolyZone with a Vanta UI page and vanta-target / `[E]` prompts. No oxmysql needed.

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (72 checks: client prices ignored, items removed before paying, unlisted
items refused, clamped amounts, distance, opening hours, the menu, melt rewards and timing from the server, fake
pickups refused, a full inventory keeping the rewards, the done text, the melt kept on the character, every text
key, and that every client file and locale compiles). `node --check html/app.js` checks the page; open
`html/index.html` in a browser for a preview with sample data.

## Credits

Based on qb-pawnshop by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-pawnshop (see LICENSE).
