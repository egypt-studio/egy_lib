-- Context menu + Input dialog: the data rules (no natives, so tests can load it).
-- The NUI only ever sees the cleaned copy, and whatever comes back from the NUI
-- is checked again here before a script gets it.

EgyDialogs = {}

local MAX_OPTIONS, MAX_FIELDS, MAX_SELECT = 50, 12, 50
local FIELD_TYPES = { text = true, number = true, textarea = true, select = true, checkbox = true, password = true }
local ICON_NAMES = { arrow = true, user = true, car = true, money = true, box = true, shield = true, wrench = true,
    phone = true, map = true, clock = true, star = true, trash = true, edit = true, check = true, close = true, info = true }

local function str(v, max)
    if v == nil then return nil end
    v = tostring(v)
    if #v > max then v = v:sub(1, max) end
    return v
end

--- menu: { title, options = { { title, description, icon, disabled, arrow, menu, badge } } }
--- -> NUI-safe copy (only strings / booleans), or nil when unusable
function EgyDialogs.context(menu)
    if type(menu) ~= 'table' or type(menu.options) ~= 'table' then return nil end
    local out = { title = str(menu.title, 80) or '', canBack = menu.canBack == true, options = {} }
    for i, o in ipairs(menu.options) do
        if i > MAX_OPTIONS then break end
        if type(o) == 'table' then
            out.options[#out.options + 1] = {
                title = str(o.title, 80) or '',
                description = str(o.description, 160),
                icon = ICON_NAMES[o.icon] and o.icon or nil,
                badge = str(o.badge, 24),
                disabled = o.disabled == true,
                arrow = o.arrow == true or o.menu ~= nil,
            }
        end
    end
    if #out.options == 0 then return nil end
    return out
end

--- What the NUI picked -> option index, 0 for "back", or nil (closed / bad / disabled)
function EgyDialogs.pick(menu, value)
    local i = math.tointeger and math.tointeger(tonumber(value)) or tonumber(value)
    if i == nil or i ~= math.floor(i) then return nil end
    if i == 0 then return menu.canBack == true and 0 or nil end
    local o = type(menu.options) == 'table' and menu.options[i]
    if type(o) ~= 'table' or o.disabled == true then return nil end
    return i
end

local function num(v)
    v = tonumber(v)
    if v ~= v or v == math.huge or v == -math.huge then return nil end   -- NaN / inf
    return v
end

--- spec: { title, submit, fields = { { type, label, description, placeholder, default, required,
---         min, max, step, maxLength, options = { { value, label } } } } }
function EgyDialogs.input(spec)
    if type(spec) ~= 'table' or type(spec.fields) ~= 'table' then return nil end
    local out = { title = str(spec.title, 80) or '', submit = str(spec.submit, 40), fields = {} }
    for i, f in ipairs(spec.fields) do
        if i > MAX_FIELDS then break end
        if type(f) ~= 'table' then f = { label = tostring(f) } end
        local t = FIELD_TYPES[f.type] and f.type or 'text'
        local c = { type = t, label = str(f.label, 60) or '', description = str(f.description, 160),
            placeholder = str(f.placeholder, 80), required = f.required == true }
        if t == 'number' then
            c.min, c.max, c.step = num(f.min), num(f.max), num(f.step)
            c.default = num(f.default)
        elseif t == 'checkbox' then
            c.default = f.default == true or f.checked == true
        elseif t == 'select' then
            c.options = {}
            for j, o in ipairs(type(f.options) == 'table' and f.options or {}) do
                if j > MAX_SELECT then break end
                if type(o) ~= 'table' then o = { value = o } end
                if o.value ~= nil then c.options[#c.options + 1] = { value = str(o.value, 60), label = str(o.label or o.value, 60) } end
            end
            c.default = f.default ~= nil and str(f.default, 60) or nil
        else
            c.maxLength = math.max(1, math.min(math.floor(num(f.maxLength) or (t == 'textarea' and 1000 or 256)), 4000))
            c.default = f.default ~= nil and str(f.default, c.maxLength) or nil
        end
        out.fields[#out.fields + 1] = c
    end
    if #out.fields == 0 then return nil end
    return out
end

--- clean spec + raw NUI values -> values (by field index), or nil when anything is out of the rules.
--- The UI enforces the same rules, so nil here means a tampered or broken payload.
function EgyDialogs.result(spec, raw)
    if type(raw) ~= 'table' then return nil end
    local values = {}
    for i, f in ipairs(spec.fields) do
        local v = raw[i]
        if f.type == 'checkbox' then
            values[i] = v == true
        elseif v == nil or v == '' then
            if f.required then return nil end
            values[i] = nil
        elseif f.type == 'number' then
            v = num(v)
            if v == nil then return nil end
            if f.min and v < f.min then return nil end
            if f.max and v > f.max then return nil end
            values[i] = v
        elseif f.type == 'select' then
            local ok = false
            for _, o in ipairs(f.options) do if o.value == tostring(v) then ok = true end end
            if not ok then return nil end
            values[i] = tostring(v)
        else
            if type(v) ~= 'string' or #v > f.maxLength then return nil end
            if f.type ~= 'textarea' then v = v:gsub('[\r\n]', ' ') end
            if f.required and not v:find('%S') then return nil end
            values[i] = v
        end
    end
    return values
end
