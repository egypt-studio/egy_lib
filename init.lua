--[[
    egy_lib loader.

    In a script's fxmanifest.lua:
        shared_scripts {
            '@ox_lib/init.lua',
            '@egy_lib/init.lua',
            'config.lua',
        }

    This defines the global `Egy` inside YOUR resource. The bridge code runs in
    your resource (so target zones, usable items and rate limits belong to it and
    are cleaned up when it stops). The UI (Notify, Progress, Confirm, TextUI) is
    one shared NUI owned by egy_lib.
]]

if Egy then return end

local LIB = 'egy_lib'
local state = GetResourceState(LIB)
if state ~= 'started' and state ~= 'starting' then
    error(('^1[%s] egy_lib must be started before this resource (ensure egy_lib first)^0'):format(GetCurrentResourceName()), 0)
end

local context = IsDuplicityVersion() and 'server' or 'client'

Egy = {
    version  = GetResourceMetadata(LIB, 'version', 0),
    context  = context,
    resource = GetCurrentResourceName(),
}

-- Order matters: shared first, then the side-specific modules.
local modules = {
    shared = { 'utils', 'core', 'locale', 'compat' },
    server = { 'player', 'money', 'inventory', 'vehicles', 'society', 'keys', 'security', 'ui', 'voice', 'appearance', 'health' },
    client = { 'player', 'ui', 'target', 'clothing', 'voice' },
}

local function import(path)
    local file = ('imports/%s.lua'):format(path)
    local code = LoadResourceFile(LIB, file)
    if not code then
        error(('^1[egy_lib] missing %s^0'):format(file), 0)
    end
    local fn, err = load(code, ('@@%s/%s'):format(LIB, file))
    if not fn then
        error(('^1[egy_lib] %s^0'):format(err), 0)
    end
    fn()
end

for _, m in ipairs(modules.shared) do import('shared/' .. m) end
for _, m in ipairs(modules[context]) do import(context .. '/' .. m) end
