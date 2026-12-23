-- Voice / radio (client). Adapter: pma-voice (saltychat: planned).
--   Egy.SetRadioChannel(channel)   0 = off. The SERVER decides who may join private
--                                  channels (pma-voice addChannelCheck), not this call.
--   Egy.GetRadioChannel()
--   Egy.SetRadioVolume(0.0 - 1.0)
local U = Egy.utils
local voice = U.firstStarted({ 'pma-voice' })

function Egy.SetRadioChannel(channel)
    channel = tonumber(channel) or 0
    if voice == 'pma-voice' then
        exports['pma-voice']:setVoiceProperty('radioEnabled', channel > 0)
        exports['pma-voice']:setRadioChannel(channel)
        return true
    end
    return false
end

function Egy.GetRadioChannel()
    return LocalPlayer.state.radioChannel or 0
end

function Egy.SetRadioVolume(volume)
    if voice == 'pma-voice' then
        exports['pma-voice']:setRadioVolume(math.floor(math.max(0, math.min(1, volume)) * 100))
    end
end

Egy.voice = voice
