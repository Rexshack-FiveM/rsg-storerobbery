fx_version 'cerulean'
game 'gta5'
name 'rsg-storerobbery'
author 'RexShack'
version '1.2.0'
repository 'https://github.com/Rexshack-FiveM/rsg-storerobbery'
description 'RSG store robberies for FiveM for GTA V Enhanced: threaten the clerk, take the bag and get away'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua' }
client_scripts { 'client/main.lua', 'client/clerk.lua', 'client/robbery.lua' }
server_scripts { '@rsg-core/shared/economy.lua', 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core' }
