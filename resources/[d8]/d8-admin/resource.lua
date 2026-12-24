-- d8-admin: Day8 default resource
name 'd8-admin'
version '0.2.0'
author 'Steel Hull Studio'
description 'In-game admin menu: players, teleport, heal, freeze, kick, ban, spectate, fly, noclip, god mode, player names, giving items to one player or everyone'

config 'config.lua'                 -- key, who may use it and what; defaults in config.default.lua
ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js', 'html/*.woff2' }
client_scripts { 'client/*.lua' }
server_scripts { 'server/*.lua' }
