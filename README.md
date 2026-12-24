# egy_lib

The library our scripts run on. It lets one script work on ESX, QBCore, Qbox, ox_core, ND_Core and vRP 2, and gives all of them the same notifications, progress bar and prompts. Free, and you need it for every Egypt Studio script.

If you only bought a script, do the install part and stop there. The rest is for people writing their own.

## Requirements

- ESX Legacy, QBCore, Qbox, ox_core, ND_Core or vRP 2
- ox_lib
- oxmysql
- OneSync, or the server can't check distances

## Install

Order matters:

```cfg
ensure oxmysql
ensure ox_lib
ensure es_extended      # or qb-core, qbx_core, ox_core, ND_Core, vrp
ensure ox_inventory     # if you use it
ensure egy_lib
ensure egy_emotes       # our scripts go after egy_lib
```

When the server starts you should see a line like this in the console:

```
[egy_lib 0.3.2] framework: esx · inventory: ox · banking: esx_addonaccount · keys: none · OneSync: on
```

If the framework says `standalone`, it didn't find yours. Most of the time that means egy_lib starts too early.

## Settings

All optional, all in `server.cfg`:

```cfg
setr egy:locale "ar"          # en or ar, default is en
setr egy:accent "#f5b83d"     # main colour in every script

# Discord logs. Use set, not setr, so players can't see the webhook
set egy:webhook "https://discord.com/api/webhooks/..."
set egy:webhook:security "https://discord.com/api/webhooks/..."

set egy:versioncheck "false"  # turns off the update check
```

Notification position, duration and sounds are in `config.lua`.

It finds your other resources by itself. If it picks the wrong one, set it yourself:

| Convar | Values |
| --- | --- |
| `setr egy:framework` | `esx`, `qb`, `qbox`, `ox`, `nd`, `vrp`, `standalone` |
| `setr egy:inventory` | `ox`, `qs`, `qb`, `core` |
| `setr egy:target` | `ox_target`, `qb-target`, `fallback` |
| `setr egy:clothing` | `illenium-appearance`, `fivem-appearance`, `qb-clothing`, `skinchanger` |
| `set egy:keys` | `qbx_vehiclekeys`, `qb-vehiclekeys`, `wasabi_carlock`, `ND_Core` |
| `setr egy:voice` | `pma-voice`, `saltychat` |

`core` is the framework's own inventory. `fallback` shows a text prompt and uses E, for servers with no target script.

## Supported resources

| | |
| --- | --- |
| Inventory | ox_inventory, qs-inventory, qb-inventory, ps-inventory, lj-inventory, or the framework's own |
| Society money | esx_addonaccount, Renewed-Banking, qb-banking, qb-management |
| Vehicle keys | qbx_vehiclekeys, qb-vehiclekeys, wasabi_carlock, ND_Core |
| Target | ox_target, qb-target |
| Clothing | illenium-appearance, fivem-appearance, qb-clothing, skinchanger |
| Radio and calls | pma-voice, saltychat |

On ox_core and ND_Core, items go through ox_inventory. vRP uses its own inventory.

Players, jobs and money have automated tests. Clothing and the QB banking scripts don't yet, and key scripts like to change their exports between versions. If one doesn't work for you, tell us which version you're on.

## Framework notifications

You can make your framework's own notifications look like ours.

**ESX:** replace the original `esx_notify` folder with the one that comes with egy_lib, and start it after egy_lib.

**QBCore:** in `qb-core/client/functions.lua`, replace `QBCore.Functions.Notify` with:

```lua
function QBCore.Functions.Notify(text, texttype, length, icon)
    return exports.egy_lib:QBNotify(text, texttype, length, icon)
end
```

**Qbox:** in `qbx_core/client/functions.lua`, first line inside `Notify`:

```lua
do return exports.egy_lib:QbxNotify(text, notifyType, duration, subTitle) end
```

and in `qbx_core/server/functions.lua`, first line inside `Notify`:

```lua
do return TriggerClientEvent('egy_lib:qbxNotify', source, text, notifyType, duration, subTitle) end
```

Scripts that call ox_lib's `lib.notify` directly keep the ox_lib look.

## Updates

Shortly after the server starts, egy_lib reads one public file with the latest version numbers and prints a line for each `egy_*` script that is out of date. If there is no internet, it prints nothing.

---

## Using it in your own script

```lua
-- fxmanifest.lua
dependencies { 'ox_lib', 'egy_lib' }

shared_scripts {
    '@ox_lib/init.lua',
    '@egy_lib/init.lua',
    'config.lua',
}
```

That gives you a global called `Egy`. The code loads inside your resource, the same way ox_lib does, so your zones and usable items belong to your script. Only the UI is shared.

### Example

```lua
-- server.lua
Egy.SecureEvent('myshop:buy', { rateLimit = 1000, coords = Config.Shop, distance = 6.0 }, function(src, itemId)
    local item = Config.Items[itemId]
    if not item then return Egy.Flag(src, 'unknown item ' .. tostring(itemId)) end

    if not Egy.CanCarry(src, item.name, 1) then
        return Egy.Notify(src, { title = 'You can\'t carry that', type = 'warning' })
    end
    if not Egy.Pay(src, item.price, 'myshop') then
        return Egy.Notify(src, { title = 'Not enough money', type = 'danger' })
    end

    Egy.AddItem(src, item.name, 1)
end)
```

`SecureEvent` is a net event with the checks already done. If a player spams it or is too far away, your function never runs. Take prices from the config like above, never from the client.

### Server

**Players and jobs**

| Function | Returns |
| --- | --- |
| `Egy.GetPlayer(src)` | `{ source, identifier, name, job }` or `nil` |
| `Egy.GetIdentifier(src)` | ESX identifier, citizenid or character id |
| `Egy.GetName(src)` | Character name |
| `Egy.GetNameByIdentifier(id)` | Character name, works offline too |
| `Egy.GetSourceFromIdentifier(id)` | Player id if online |
| `Egy.GetJob(src)` | `{ name, label, grade, gradeName, gradeLabel, isBoss, onDuty }` |
| `Egy.HasJob(src, jobs, minGrade, requireDuty)` | `true` / `false` |
| `Egy.SetDuty(src, onDuty)` | ESX (with duty), QBCore, Qbox and ox_core. `false` on the others |
| `Egy.Revive(src)` | Revives through your ambulance script. `false` if nothing handled it, always on ox_core |
| `Egy.GetPlayers()` | List of ids |
| `Egy.GetPlayersWithJob(jobs, requireDuty)` | List of ids |
| `Egy.GetGroups(src)` | Every group of the character. ox_core, ND_Core and vRP |
| `Egy.RegisterJob(name, { label, grades })` | Adds the job if it doesn't exist |

`jobs` can be `'police'`, `{ 'police', 'sheriff' }` or `{ police = 2 }`, where the number is the lowest grade allowed.

**Money**

| Function | Notes |
| --- | --- |
| `Egy.GetMoney(src, account)` | `'cash'`, `'bank'`, or `'dirty'` on ESX |
| `Egy.AddMoney(src, account, amount, reason)` | |
| `Egy.RemoveMoney(src, account, amount, reason)` | `false` if they don't have enough |
| `Egy.Pay(src, amount, reason)` | Tries cash, then bank. Returns the one it used, or `false` |
| `Egy.GetSocietyMoney(job)` | `nil` if there is no banking script |
| `Egy.AddSocietyMoney(job, amount, reason)` | |
| `Egy.RemoveSocietyMoney(job, amount, reason)` | `false` if the account is short |

Don't call `GetMoney` and then remove. `RemoveMoney` checks the balance itself, so use its result.

**Items and weapons**

| Function | Notes |
| --- | --- |
| `Egy.GetItemCount(src, item)` | |
| `Egy.HasItem(src, item, count)` | |
| `Egy.CanCarry(src, item, count)` | |
| `Egy.AddItem(src, item, count, metadata)` | |
| `Egy.RemoveItem(src, item, count, metadata)` | `false` if they have less than that |
| `Egy.ItemExists(item)` | Is it set up in the inventory? |
| `Egy.RegisterUsable(item, function(src, itemData) end)` | |
| `Egy.GetItemLabel(item)`, `Egy.GetItemImage(item)` | |
| `Egy.HasWeapon(src, name)` | |
| `Egy.GiveWeapon(src, name, ammo)`, `Egy.RemoveWeapon(src, name)` | |

**Vehicles and keys**

| Function | Notes |
| --- | --- |
| `Egy.GetVehicleOwner(plate)` | Same id as `Egy.GetIdentifier` |
| `Egy.IsVehicleOwner(src, plate, vehicle)` | Pass the server entity too, vRP needs it |
| `Egy.SetVehicleLocked(vehicle, locked)` | Also updates the lock state of qbx_vehiclekeys and ND_Core |
| `Egy.GetVehicleByPlate(plate)` | The spawned vehicle, or `nil` |
| `Egy.GiveKeys(src, plate, vehicle)`, `Egy.RemoveKeys(src, plate, vehicle)` | |
| `Egy.HasKeys(src, plate, vehicle)` | qbx_vehiclekeys, qb-vehiclekeys and ND_Core. `nil` on the others |

**Voice**

| Function | Notes |
| --- | --- |
| `Egy.RemoveFromRadio(src, channel)` | |
| `Egy.StartCall(id, a, b)`, `Egy.EndCall(id, a, b)` | Call between two players |
| `Egy.GetVoice()` | `'pma-voice'`, `'saltychat'` or `nil` |

saltychat lets any client join any channel by name. If your script has private channels, listen for `SaltyChat_SetRadioChannel` on the server and remove players who shouldn't be there.

**Checks and logs**

| Function | Notes |
| --- | --- |
| `Egy.SecureEvent(name, options, handler)` | Options: `rateLimit`, `jobs`, `onDuty`, `coords`, `distance` |
| `Egy.RateLimit(src, key, ms)` | `true` means go ahead |
| `Egy.IsNear(src, coords, distance, strict)` | |
| `Egy.IsNearPlayer(src, target, distance)` | |
| `Egy.GetCoords(src)` | |
| `Egy.ValidAmount(amount, max)` | Whole number above 0 |
| `Egy.Log(category, src, message, fields)` | Goes to `egy:webhook:<category>`, or `egy:webhook` if that isn't set |
| `Egy.Flag(src, reason, data)` | Logs a suspicious request. It doesn't kick anyone |
| `Egy.Notify(src, data)` | `-1` sends it to everyone |

Without OneSync the server doesn't know where players are, so the distance checks pass. Pass `strict = true` to `IsNear` if you want it to fail instead.

### Client

**UI**

```lua
Egy.Notify('Saved', 'success')
Egy.Notify({ title = 'Garage', message = 'Your car is ready', type = 'info', duration = 4000 })

local done = Egy.Progress({
    label = 'Repairing',
    duration = 5000,
    canCancel = true,
    anim = { dict = 'mini@repair', clip = 'fixing_a_ped' },
    disable = { move = true, car = true, combat = true },
})

local yes = Egy.Confirm({ title = 'Sell this car?', message = 'You can\'t undo this.', danger = true })

Egy.ShowTextUI('Open the garage', { key = 'E' })
Egy.HideTextUI()
```

Types are `success`, `danger`, `warning` and `info`. `Progress` and `Confirm` wait for the player and return `true` or `false`. `Progress` also takes `prop = { model, bone, pos, rot }`, or a list of up to 3.

Menus and forms:

```lua
local index, option = Egy.Context({
    title = 'Garage',
    options = {
        { title = 'Take a car', icon = 'car', onSelect = function() end },
        { title = 'Closed', disabled = true },
    },
})

local v = Egy.Input('Fine', {
    { type = 'number', label = 'Amount', min = 1, max = 5000, required = true },
    { type = 'select', label = 'Reason', options = { { value = 'speed', label = 'Speeding' }, { value = 'park', label = 'Parking' } } },
})
if v then TriggerServerEvent('my_mdt:fine', target, v[1], v[2]) end
```

Both return `nil` if the player closes them. Input types are `text`, `number`, `textarea`, `select`, `checkbox` and `password`. The values still need a check on the server.

**Target**

```lua
local zone = Egy.AddBoxZone({
    name = 'locker',
    coords = vec3(452.6, -992.8, 30.6),
    size = vec3(1.5, 1.5, 2.0),
    options = {
        {
            label = 'Open locker',
            icon = 'fa-solid fa-shirt',
            distance = 2.0,
            jobs = { police = 0 },
            onSelect = function(data) end,
        },
    },
})

Egy.RemoveZone(zone)
```

There's also `AddLocalEntity` / `RemoveLocalEntity` and `AddModel` / `RemoveModel`, with the same `options`. Models need ox_target or qb-target.

**Player**

`Egy.IsLoaded()`, `Egy.GetJob()`, `Egy.HasJob(jobs, minGrade, requireDuty)`, `Egy.OnJobChange(cb)`, `Egy.OnPlayerLoaded(cb)`, `Egy.OnPlayerUnload(cb)`

Use these to show or hide things. Check the job again on the server before you give anything out.

**Clothing**

| Function | Notes |
| --- | --- |
| `Egy.GetAppearance()`, `Egy.SetAppearance(data)` | The format depends on the clothing script. Not available with qb-clothing |
| `Egy.SaveAppearance()` | Saves what the player is wearing now |
| `Egy.ApplyOutfit({ components = { [11] = { 55, 0 } }, props = { [0] = { 46, 0 } } })` | Works with any clothing script. Doesn't save |
| `Egy.SetHair(style, color, highlight)` | Doesn't save |
| `Egy.SaveLook(source, look)` (server) | Stores hair and makeup only. Returns `'saved'`, `'client'` or `false` (not stored). Clothes are never touched |
| `Egy.SaveLook(look, mode)` (client) | Call it after the server one. `mode` is what the server returned |
| `Egy.LookSupport()` | `{ opacity, highlight, makeupPalette }`, what the clothing script can store |

`look` is `{ hair = { style, texture }, hairColor = { color, highlight }, overlays = { [1] = { index, opacity, color } } }`. Overlays are 1 beard, 2 eyebrows, 4 makeup, 5 blush and 8 lipstick. `index = -1` means none.

**Radio**

`Egy.SetRadioChannel(channel)` (`0` turns it off), `Egy.GetRadioChannel()`, `Egy.SetRadioVolume(volume)` from `0.0` to `1.0`. Works with pma-voice and saltychat

### Translations

Put your texts in `locales/en.json` and `locales/ar.json`, and add `'locales/*.json'` to `files` in your manifest.

```lua
Egy.L('paid', 500)   -- "paid": "You paid $%s"
```

A text that's missing in the server's language falls back to English.
