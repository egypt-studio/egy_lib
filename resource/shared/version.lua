-- Version check: the data rules (no natives, so tests can load it).
-- versions.json comes from the internet: everything in it is cleaned here and
-- only ever printed as plain text (no colour codes, no control characters).

EgyVersion = {}

--- '3.1.0' -> { 3, 1, 0 } (nil when it isn't MAJOR.MINOR.PATCH)
function EgyVersion.parse(v)
    if type(v) ~= 'string' then return nil end
    local a, b, c = v:match('^(%d+)%.(%d+)%.(%d+)$')
    if not a then return nil end
    return { tonumber(a), tonumber(b), tonumber(c) }
end

--- -1 when a < b, 0 when equal, 1 when a > b, nil when either isn't a version
function EgyVersion.compare(a, b)
    local x, y = EgyVersion.parse(a), EgyVersion.parse(b)
    if not x or not y then return nil end
    for i = 1, 3 do
        if x[i] ~= y[i] then return x[i] < y[i] and -1 or 1 end
    end
    return 0
end

local function text(v, max)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('%^%d', ''):gsub('[%c]', ' ')   -- FiveM colour codes + control characters
    if #v > max then v = v:sub(1, max) end
    return v
end

--- decoded versions.json -> { [resource] = { version, notes = { ... }, url } }
--- Unknown resources, bad versions and non-https links are dropped.
function EgyVersion.clean(data)
    if type(data) ~= 'table' or type(data.resources) ~= 'table' then return nil end
    local out = {}
    for name, r in pairs(data.resources) do
        if type(name) == 'string' and name:match('^egy_[%w_]+$') and type(r) == 'table' and EgyVersion.parse(r.version) then
            local notes = {}
            if type(r.notes) == 'table' then
                for i = 1, math.min(#r.notes, 3) do notes[#notes + 1] = text(r.notes[i], 160) end
            end
            local url = text(r.url, 200)
            if url and not url:match('^https://[%w%.%-]+/') then url = nil end
            out[name] = { version = r.version, notes = notes, url = url }
        end
    end
    return out
end

--- installed version vs the cleaned list -> lines to print, or nil when up to date / unknown
function EgyVersion.report(name, installed, latest)
    local r = latest and latest[name]
    if not r then return nil end
    if EgyVersion.compare(installed, r.version) ~= -1 then return nil end
    local lines = { ('%s %s -> %s is available'):format(name, installed, r.version) }
    for _, n in ipairs(r.notes) do lines[#lines + 1] = '  - ' .. n end
    if r.url then lines[#lines + 1] = '  ' .. r.url end
    return lines
end
