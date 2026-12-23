-- Replaces ESX's esx_notify: ESX.ShowNotification and xPlayer.showNotification
-- then show egy_lib notifications. Ships with egy_lib (free).
-- Install: delete ESX's own esx_notify folder, put this one in its place.
fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'esx_notify'
author 'Egypt Studio'
description 'esx_notify bridge to egy_lib notifications'
version '1.0.0'

dependency 'egy_lib'
client_script 'client.lua'
