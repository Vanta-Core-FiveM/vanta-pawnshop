fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-pawnshop'
author 'Vanta Core (based on qb-pawnshop by Kakarot)'
description 'Pawn shop for Vanta Core: prices, opening hours, sales and melting decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-pawnshop'

-- Resources that look for qb-pawnshop keep working.
provide 'qb-pawnshop'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua',
    'config.lua',
}

-- Prices, rewards and melt times: server only
server_scripts {
    'server/config.lua',
    'server/main.lua',
}

-- No PolyZone, qb-menu or qb-input: lib/ has the prompts, html/ the counter
client_scripts {
    'lib/client.lua',
    'lib/spots.lua',
    'client/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/pawn.css',
    'html/app.js',
}

dependencies {
    'vanta-core',
    'vanta-inventory',
}
