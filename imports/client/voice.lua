-- Voice / radio (client). Adapters: pma-voice · saltychat   (force: setr egy:voice "pma-voice|saltychat")
--   Egy.SetRadioChannel(channel)   0 = off. The SERVER decides who may stay on private
--                                  channels (pma-voice channel checks / saltychat watchdog), not this call.
--   Egy.GetRadioChannel()          -> number (0 = off)
--   Egy.SetRadioVolume(0.0 - 1.0)
--   Egy.RadioChannelName(ch)       -> '102.40' (saltychat channels are names; same on the server)
local U = Egy.utils

local function voiceResource()
    local forced = GetConvar('egy:voice', 'auto')
    if forced ~= 'auto' then return forced end
    return U.firstStarted({ 'pma-voice', 'saltychat' })
end
local voice = voiceResource()

function Egy.RadioChannelName(ch)
    ch = tonumber(ch) or 0
    return ch > 0 and ('%.2f'):format(ch) or ''
end

function Egy.SetRadioChannel(channel)
    channel = tonumber(channel) or 0
    if voice == 'pma-voice' then
        exports['pma-voice']:setVoiceProperty('radioEnabled', channel > 0)
        exports['pma-voice']:setRadioChannel(channel)
        return true
    elseif voice == 'saltychat' then
        exports.saltychat:SetRadioChannel(Egy.RadioChannelName(channel), true)
        return true
    end
    return false
end

function Egy.GetRadioChannel()
    if voice == 'saltychat' then
        return tonumber(exports.saltychat:GetRadioChannel(true)) or 0
    end
    return LocalPlayer.state.radioChannel or 0
end

function Egy.SetRadioVolume(volume)
    volume = math.max(0, math.min(1, tonumber(volume) or 0))
    if voice == 'pma-voice' then
        exports['pma-voice']:setRadioVolume(math.floor(volume * 100))
    elseif voice == 'saltychat' then
        exports.saltychat:SetRadioVolume(volume * 1.6)   -- saltychat: 0.0 – 1.6
    end
end

Egy.voice = voice
