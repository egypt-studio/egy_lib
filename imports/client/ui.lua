-- UI (client). One shared NUI in egy_lib, same look in every script.
--   Egy.Notify('Saved')  /  Egy.Notify({ title, message, type = 'success'|'danger'|'warning'|'info', duration })
--   Egy.Progress({ label, duration, canCancel, anim = { dict, clip, flag }, disable = { move, car, combat } }) -> completed (blocking)
--   Egy.CancelProgress()  /  Egy.IsProgressActive()
--   Egy.Confirm({ title, message, confirm = 'Return weapons', cancel, danger }) -> true / false (blocking)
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

function Egy.ShowTextUI(text, opts) ui:ShowTextUI(text, opts) end
function Egy.HideTextUI() ui:HideTextUI() end
function Egy.IsTextUIOpen() return ui:IsTextUIOpen() end
