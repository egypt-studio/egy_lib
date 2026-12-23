-- Voice (server). Adapters: pma-voice · saltychat   (force: set egy:voice "pma-voice|saltychat")
--   Egy.RemoveFromRadio(src, channel)      take a player off the radio. channel = the one they are on:
--                                          a number, or (saltychat) the exact channel name they joined
--   Egy.StartCall(callId, a, b) / Egy.EndCall(callId, a, b)   phone calls between two players
--   Egy.RadioChannelName(ch)               -> '102.40' (saltychat channels are names; same on the client)
-- saltychat lets any client join any channel by name: scripts with private channels
-- must watch 'SaltyChat_SetRadioChannel' on the server (egy_radio does).
local U = Egy.utils

local function voiceResource()
    local forced = GetConvar('egy:voice', 'auto')
    if forced ~= 'auto' then return forced end
    return U.firstStarted({ 'pma-voice', 'saltychat' })
end

function Egy.RadioChannelName(ch)
    ch = tonumber(ch) or 0
    return ch > 0 and ('%.2f'):format(ch) or ''
end

function Egy.RemoveFromRadio(src, channel)
    local voice = voiceResource()
    if voice == 'pma-voice' then
        exports['pma-voice']:setPlayerRadio(src, 0)
    elseif voice == 'saltychat' and channel then
        local name = type(channel) == 'string' and channel or Egy.RadioChannelName(channel)
        exports.saltychat:RemovePlayerRadioChannel(src, name)
    end
end

function Egy.StartCall(callId, a, b)
    local voice = voiceResource()
    if voice == 'pma-voice' then
        exports['pma-voice']:setPlayerCall(a, callId)
        exports['pma-voice']:setPlayerCall(b, callId)
    elseif voice == 'saltychat' then
        -- AddPlayerToCall: the current API (EstablishCall / EndCall are marked obsolete)
        exports.saltychat:AddPlayerToCall(tostring(callId), a)
        exports.saltychat:AddPlayerToCall(tostring(callId), b)
    end
end

function Egy.EndCall(callId, a, b)
    local voice = voiceResource()
    if voice == 'pma-voice' then
        exports['pma-voice']:setPlayerCall(a, 0)
        exports['pma-voice']:setPlayerCall(b, 0)
    elseif voice == 'saltychat' then
        exports.saltychat:RemovePlayerFromCall(tostring(callId), a)
        exports.saltychat:RemovePlayerFromCall(tostring(callId), b)
    end
end

function Egy.GetVoice() return voiceResource() end
