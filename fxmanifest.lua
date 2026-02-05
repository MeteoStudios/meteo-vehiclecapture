fx_version 'cerulean'
game 'gta5'

name 'meteo-vehiclecapture'
description 'Vehicle image capture tool for FiveM'
author 'Meteo Studios'
version '1.0.0'

shared_script 'config.lua'
client_script 'client.lua'
server_script 'server.js'

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/script.js',
    'in/vehicles.lua'
}

dependency 'screencapture'