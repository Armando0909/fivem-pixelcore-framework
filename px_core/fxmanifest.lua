fx_version 'cerulean'
game 'gta5'

author 'PixelCore'
description 'This custom framework is made by Armando Petrovici'
version '1.0.0'

ui_page 'nui/index.html'

server_scripts {
    'core/server/main.lua',
    'core/server/database.lua',
    'core/server/callback.lua',
    'core/server/player.lua'
}

client_scripts {
    'core/client/main.lua',
    'core/client/callback.lua'
}

files {
    'nui/**.*',
}