-- UI (client). One shared NUI in egy_lib, same look in every script.
--   Egy.Notify('Saved')  /  Egy.Notify({ title, message, type = 'success'|'danger'|'warning'|'info', duration })
--   Egy.Progress({ label, duration, canCancel, anim = { dict, clip, flag }, disable = { move, car, combat },
--       prop = { model = 'prop_tool_box_04', bone = 57005, pos = vec3(0.4, 0.0, -0.02), rot = vec3(0.0, -90.0, 0.0) } }) -> completed (blocking)
--       prop can also be a list (max 3). They are networked and removed when the bar ends.
--   Egy.CancelProgress()  /  Egy.IsProgressActive()
--   Egy.Confirm({ title, message, confirm = 'Return weapons', cancel, danger }) -> true / false (blocking)
--   Egy.Context({ title, options = { { title, description, icon, badge, disabled, args,
--       onSelect = function(args) end, event = 'x', serverEvent = 'y', menu = { title, options } } } })
--       -> index, option (blocking; nil when closed). `menu` opens a sub menu with a back row.
--   Egy.Input('Fine', { { type = 'number', label = 'Amount', min = 1, max = 5000, required = true },
--       { type = 'select', label = 'Reason', options = { { value = 'speed', label = 'Speeding' } } } })
--       -> { 250, 'speed' } or nil (blocking). Types: text, number, textarea, select, checkbox, password.
--       Values are checked again against the rules, but a server event must still check them itself.
--   Egy.ShowTextUI('Open cloak room', { key = 'E' })  /  Egy.HideTextUI()  /  Egy.IsTextUIOpen()
local ui = exports.egy_lib

function Egy.Notify(data, nType)
    if type(data) ~= 'table' then data = { title = tostring(data), type = nType } end
    ui:Notify(data)
end

function Egy.Progress(data) return ui:Progress(data) end
function Egy.CancelProgress() ui:CancelProgress() end
function Egy.IsProgressActive() return ui:IsProgressActive() end

function Egy.Confirm(data) return ui:Confirm(data) end

-- only plain data crosses the export: functions and sub menus stay in this resource
local function plainMenu(menu, canBack)
    local options = {}
    for i, o in ipairs(menu.options or {}) do
        options[i] = { title = o.title, description = o.description, icon = o.icon, badge = o.badge,
            disabled = o.disabled, arrow = o.arrow == true or o.menu ~= nil }
    end
    return { title = menu.title, options = options, canBack = canBack }
end

function Egy.Context(menu)
    local stack, cur = {}, menu
    while type(cur) == 'table' do
        local i = ui:Context(plainMenu(cur, #stack > 0))
        if i == nil then return nil end
        if i == 0 then
            cur = table.remove(stack)
        else
            local o = cur.options[i]
            if o.menu then
                stack[#stack + 1] = cur
                cur = o.menu
            else
                if o.onSelect then o.onSelect(o.args) end
                if o.event then TriggerEvent(o.event, o.args) end
                if o.serverEvent then TriggerServerEvent(o.serverEvent, o.args) end
                return i, o
            end
        end
    end
end

function Egy.Input(title, fields, opts)
    local spec = type(title) == 'table' and title or { title = title, fields = fields, submit = opts and opts.submit }
    return ui:Input(spec)
end

function Egy.IsModalOpen() return ui:IsModalOpen() end
function Egy.CloseModal() ui:CloseModal() end

function Egy.ShowTextUI(text, opts) ui:ShowTextUI(text, opts) end
function Egy.HideTextUI() ui:HideTextUI() end
function Egy.IsTextUIOpen() return ui:IsTextUIOpen() end
