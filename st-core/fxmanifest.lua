fx_version 'cerulean'
game 'gta5'

version '1.0.0'
lua54 'yes'

shared_script 'cfg/config.lua'

client_scripts {
    'client/client.lua',
    'client/clothing.lua',
    'client/survival.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'cfg/jobs.lua',
    'server/identifiers.lua',
    'server/db.lua',
    'server/core.lua',
    'server/playerdata.lua',
    'server/job.lua',
    'server/money.lua',
    'server/player.lua'
}

files {
    'cfg/da.lua'
}