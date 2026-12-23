-- Locales. Each script keeps its strings in locales/<lang>.json (and lists
-- 'locales/*.json' in its fxmanifest `files` so clients can read them).
-- Language comes from the convar egy:locale (setr egy:locale "ar"), fallback en.
--   Egy.L('paid', 500)        -> string.format of the key's text
--   Egy.GetLocales()          -> the whole table (send it to your NUI)
--   Egy.locale                -> 'ar' | 'en' | ...
local lang = GetConvar('egy:locale', 'en')

local function loadJson(l)
    local raw = LoadResourceFile(GetCurrentResourceName(), ('locales/%s.json'):format(l))
    if not raw then return nil end
    local ok, data = pcall(json.decode, raw)
    return ok and data or nil
end

local dict = loadJson(lang) or {}
if lang ~= 'en' then
    for k, v in pairs(loadJson('en') or {}) do
        if dict[k] == nil then dict[k] = v end
    end
end

function Egy.L(key, ...)
    local s = dict[key]
    if s == nil then return key end
    if select('#', ...) > 0 then
        local ok, out = pcall(string.format, s, ...)
        return ok and out or s
    end
    return s
end

function Egy.GetLocales() return dict end

Egy.locale = lang
