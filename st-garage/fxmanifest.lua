fx_version 'cerulean'
game 'gta5'

version '1.0.0'
lua54 'yes'

dependency 'st-core'

shared_scripts {
    'cfg/config.lua',
    'cfg/garages.lua',
    '@st-core/shared/debug.lua', -- debugPrint, turned on with cfg.toggleDebug in this resource
    'shared/spots.lua'
}

client_scripts {
    'client/garage.lua',
    'client/window.lua'
}

server_scripts {
    'server/garage.lua'
}

ui_page 'client/ui/index.html'

files {
    'client/ui/index.html',
    'client/ui/style.css',
    'client/ui/script.js'
}
