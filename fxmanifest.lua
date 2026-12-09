fx_version('cerulean')
game('gta5')
lua54('yes')

author('KyuubiSoft')
description('Switchable street atlas for the native HUD radar and pause map, with optional 3D camera')
version('1.2.0')

ui_page('html/index.html')
client_scripts({
    'config.lua',
    'client/math.lua',
    'client/locations.lua',
    'client/atlas.lua',
    'client/main.lua',
    'client/compatibility.lua',
})
files({
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/atlas-footer.js',
    'html/atlas-footer.css',
})
escrow_ignore({ 'config.lua' })
