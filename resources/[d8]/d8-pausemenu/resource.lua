-- d8-pausemenu: Day8 default resource and the reference example for HTML pause menus
name 'd8-pausemenu'
version '0.2.1'
author 'Steel Hull Studio'
description 'Pause menu: resume, settings, server info, buttons from other resources, quit (HTML)'

pausemenu 'html/index.html'         -- this page is the pause menu for players with NUI (Escape); others get the game's own menu
files { 'html/**' }
