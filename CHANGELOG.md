# Changelog

## 0.3.4

- `Egy.RegisterUsable` works on ox_core, ND_Core and vRP 2. On vRP the item is created for you if it isn't in `cfg/items.lua`. Restart the server after updating.
- Without a target script, two zones close to each other no longer hide each other's prompt, and E only uses the closest one.
- Zones that aren't square have the right shape in qb-target.

## 0.3.3

- `Egy.RemoveWeapon` also takes a weapon the player has equipped on vRP 2. Restart the server after updating.

## 0.3.2

- `Egy.HasKeys` also works with qb-vehiclekeys and ND_Core.
- `Egy.IsVehicleOwner` works on vRP 2. Pass the vehicle as the third argument there. Restart the server after updating.
- Items and weapons work on vRP 2, with its own inventory.
- `Egy.SetDuty` works on ox_core, and on ESX versions that have duty.
- New: `Egy.Revive`, `Egy.ItemExists`, and `Egy.IsDown` on the client.
- New: `Egy.SetVehicleLocked` locks a vehicle and keeps the lock script of your framework in step.

## 0.3.1

- `Egy.SaveLook` stores a haircut or makeup change on all six frameworks. Newer versions of esx_skin and illenium-appearance ignored hair when it came from another script.
- `Egy.LookSupport` tells you what your clothing script can store.
- vRP keeps haircuts and makeup after a relog. Restart the server after updating, vRP doesn't reload its scripts on its own.

## 0.3.0

- Works on ox_core, ND_Core and vRP 2. Items on vRP aren't supported yet.
- `Egy.RegisterJob` adds a job to your framework if it doesn't exist.
- `Egy.GetGroups` returns every group of a character on ox_core, ND_Core and vRP.
- Fixed: some zones close to the floor never showed their option in ox_target and qb-target.
- Fixed: qb-vehiclekeys refused keys for vehicles more than 7.5 m away.
- Vehicle keys on ND_Core.

## 0.2.0

- Menus and forms: `Egy.Context` and `Egy.Input`.
- Progress bars can put props in the player's hands.
- saltychat support, for radio and calls.
- ESX, QBCore and Qbox notifications can use our style. Setup is in the README.
- The console tells you when an egy script has an update. Turn it off with `set egy:versioncheck "false"`.
- Old resource names can keep answering exports, with `Egy.ProvideExport`.
- `Egy.ApplyOutfit` takes an optional ped.
- Fonts are included, nothing loads from outside.

## 0.1.0

- First release.
