fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'Supawit Sukprasert (Ball)'
description 'In-Game Bug Report & Ticket System with Admin Dashboard (ESX Legacy + oxmysql)'
version '1.0.0'

shared_scripts {
    '@es_extended/imports.lua',
    'config.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua'
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js'
}

dependencies {
    'es_extended',
    'oxmysql'
}
