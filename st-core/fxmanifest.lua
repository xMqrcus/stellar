fx_version 'cerulean'
game 'gta5'

version '1.0.0'
lua54 'yes'

shared_scripts {
    'cfg/config.lua',
    'cfg/items.lua',
    'shared/debug.lua'
}

client_scripts {
    'client/client.lua',
    'client/clothing.lua',
    'client/survival.lua',
    'client/inventory.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'cfg/jobs.lua',
    'server/identifiers.lua',
    'server/db.lua',
    'server/core.lua',
    'server/player/playerdata.lua',
    'server/player/job.lua',
    'server/player/money.lua',
    'server/player/inventory.lua',
    'server/player/useitem.lua',
    'server/player/player.lua'
}

ui_page 'client/ui/index.html'

files {
    'cfg/da.lua',
    'client/ui/index.html',
    'client/ui/style.css',
    'client/ui/script.js'
}