# st-core

The core of the Stellar server: joining, allowlist, bans, player data, jobs, money, inventory, clothing, vehicles and notifications.

- [Setup](#setup)
- [Users, players and vehicles](#users-players-and-vehicles)
- [Calling the functions](#calling-the-functions)
- [Players and characters](#players-and-characters)
- [Bans and allowlist](#bans-and-allowlist)
- [Money](#money)
- [Jobs](#jobs)
- [Inventory](#inventory)
- [Vehicles](#vehicles)
- [Notifications](#notifications)
- [Examples](#examples)
- [Inside st-core](#inside-st-core)
- [Debugging](#debugging)

## Setup

Requires [oxmysql](https://github.com/overextended/oxmysql). Notifications are shown by `noxen_notify`. Start both first in `server.cfg`:

```cfg
ensure oxmysql
ensure noxen_notify
ensure st-core
```

`st-core` also works without `noxen_notify`, but then players get no notifications.

Vehicles need OneSync, so turn it on in txAdmin or with `set onesync on`.

The database tables are created automatically, and tables from older versions are updated the first time `st-core` starts. Make a backup of the database before you update. After the update, older versions of `st-core` can't use the database.

| Setting | File | What it does |
|---|---|---|
| `allowlist` | `cfg/config.lua` | Only lets allowlisted players join |
| `toggleDebug` | `cfg/config.lua` | Turns on [debug output](#debugging) |
| `startMoney` | `cfg/config.lua` | Cash and bank a player gets on their first join |
| `defaultJob` | `cfg/config.lua` | Job a player gets on their first join. Must exist in `cfg/jobs.lua` |
| `startItems` | `cfg/config.lua` | Items a player gets on their first join. Must exist in `cfg/items.lua` |
| `inventory` | `cfg/config.lua` | Number of slots, max weight in grams and the default key |
| `notify` | `cfg/config.lua` | How long [notifications](#notifications) are shown, if they have sound, and which changes players are told about |
| `cfg.jobs` | `cfg/jobs.lua` | All jobs, with their grades, titles and salaries |
| `cfg.items` | `cfg/items.lua` | All items, with their label, weight and stack size |
| `cfg.vehicles` | `cfg/vehicles.lua` | All vehicles a player can own, with their label and type |

## Users, players and vehicles

A **user** is the whole person. A **player** is the character they play.

| ID | Example | Belongs to | Table | Use it for |
|---|---|---|---|---|
| `playerId` | `1` | The user. Shown as UID when they join | `userdata` | Bans, allowlist |
| `characterId` | `3MD41UQDYSID` | The player, meaning the character | `playerdata` | Money, job, inventory, health, location, clothing |
| `vehicleId` | `VH2375718571` | One vehicle | `vehicles` | Owner, plate, condition, mods |
| `source` | `12` | The connection. Changes every time they join | None | Events and commands, while they are online |

Note that `playerId` is the ID of the **user**, even though the name says player.

The first three are permanent. Always save data under one of them, never under `source`. Vehicles have one row each in `vehicles`, with the `characterId` of the owner.

For now each user has one character. New data for a character needs a column in `playerdataColumns` in `server/db.lua`.

## Calling the functions

All functions below are server-side. Call them from a server script in any resource:

```lua
local characterId = exports['st-core']:getCharacterId(source)
```

- Add `dependency 'st-core'` to the `fxmanifest.lua` of the resource that uses them.
- Functions that take a `playerId`, `characterId` or `vehicleId` also work while the player is offline.
- Some functions wait for the database, so call them inside an event, a command or a `CreateThread`.
- They return `false` when something is wrong, for example if the character doesn't exist.

## Players and characters

### getCharacterId(source)

Returns the `characterId` of an online player, or `false` if their data isn't loaded.

### getPlayerId(source)

Returns the `playerId` of an online player, or `false`.

### getCharacterIds(playerId)

Returns a list of all character IDs that belong to a player. The list is empty if there are none.

### getPlayerData(characterId)

Returns everything about a character, or `false` if it doesn't exist:

```lua
{
    source = 12,                  -- false while they are offline
    playerId = 1,
    characterId = '3MD41UQDYSID',
    license = 'license:...',
    name = 'PlayerName',          -- FiveM name, updated when they join
    money = { cash = 500, bank = 5000 },
    job = {
        name = 'police',
        label = 'Politi',
        grade = 1,
        title = 'Betjent',
        salary = 750
    },
    health = 200,                 -- 200 is full, 100 and below is dead
    armour = 0,                   -- 0 to 100
    location = { x = 1.0, y = 2.0, z = 3.0, h = 90.0 }, -- false if nothing is saved yet
    clothing = { ... },           -- false if nothing is saved yet
    inventory = {                 -- by slot, empty slots are left out
        [1] = { name = 'water', amount = 2 }
    }
}
```

Health, armour and location are updated every 10 seconds while they are online. Vehicles are not included, use [getVehicles](#vehicles).

This is a copy, so changing it changes nothing. Use `addMoney`, `setJob` and so on instead. If you only need the job, money or items, use `getJob`, `getMoney`, `hasItem` or `getInventory`, they are faster.

### getAllPlayerData()

Returns the same data for everyone online, by character ID:

```lua
for characterId, data in pairs(exports['st-core']:getAllPlayerData()) do
    print(characterId, data.name, data.job.title)
end
```

## Bans and allowlist

These use the `playerId`, so they count for all of a player's characters.

### checkBan(playerId)

Returns `{ banreason = '...', bannedby = '...' }` if the player is banned, otherwise `false`. It also returns `false` if the player doesn't exist.

### checkAllowlist(playerId)

Returns `true` if the player is allowlisted, otherwise `false`. It doesn't matter if `allowlist` is turned on in the config.

There are no functions to ban or allowlist someone yet. Change `banned`, `banreason`, `bannedby` and `allowlisted` in the `userdata` table. It counts from the next time they join.

## Money

`account` is `'cash'` or `'bank'`. `amount` must be a whole number from 0 and up, and a balance never goes below 0. Changes are saved right away.

| Function | Returns |
|---|---|
| `getMoney(characterId, account)` | The balance, or `false` |
| `addMoney(characterId, account, amount, silent)` | `true` if it was added, otherwise `false` |
| `removeMoney(characterId, account, amount, silent)` | `true` if it was taken. `false` if they can't afford it, and then nothing is taken |
| `setMoney(characterId, account, amount, silent)` | `true` if it was set, otherwise `false` |

Always check what `removeMoney` returns before giving the player something. There is no need to call `getMoney` first. The player gets a [notification](#notifications), unless `silent` is `true`.

## Jobs

### getJob(characterId)

Returns the job, or `false` if the character doesn't exist. It has the same `name`, `label`, `grade`, `title` and `salary` as in [getPlayerData](#getplayerdatacharacterid).

### setJob(characterId, name, grade, silent)

Returns `true`, or `false` if the character, job or grade doesn't exist. `grade` is 0 if you leave it out. The player gets a [notification](#notifications) if the job is new, unless `silent` is `true`.

### Adding a job

Add it to `cfg/jobs.lua`. Grades are numbered from 0:

```lua
mechanic = {
    label = 'Mekaniker',
    grades = {
        [0] = { title = 'Lærling', salary = 400 },
        [1] = { title = 'Mekaniker', salary = 700 }
    }
}
```

If you remove a job, the characters who had it get `defaultJob` when they are loaded. Salaries are only stored, nothing pays them out yet.

## Inventory

Players open it with F2, or the key they pick in their FiveM settings. They can move, stack, split and use items.

`name` is the item name from `cfg/items.lua`. `amount` is 1 if you leave it out. Changes are saved right away.

| Function | Returns |
|---|---|
| `getInventory(characterId)` | The items by slot, or `false` if the character doesn't exist |
| `getItemCount(characterId, name)` | How many they have in total, or `false` if the character doesn't exist |
| `hasItem(characterId, name, amount)` | `true` if they have at least that many |
| `canCarryItem(characterId, name, amount, info)` | `true` if there is room for all of it |
| `addItem(characterId, name, amount, info, silent)` | `true` if it was added. `false` if there isn't room for all of it, and then nothing is added |
| `removeItem(characterId, name, amount, slot, silent)` | `true` if it was taken. `false` if they don't have enough, and then nothing is taken. With `slot`, it only takes from that slot |
| `moveItem(characterId, from, to, amount)` | `true` if it was moved, stacked or swapped. Moves everything in the slot if you leave `amount` out. Otherwise `false` and the reason |

`info` is an optional table with extra data for that item, like `{ serial = 'AB123' }`. Items only stack if their `info` is the same.

Always check what `removeItem` and `addItem` return. There is no need to call `hasItem` or `canCarryItem` first. The player gets a [notification](#notifications), unless `silent` is `true`.

To loop through an inventory, use `pairs`, because there can be empty slots:

```lua
for slot, item in pairs(exports['st-core']:getInventory(characterId) or {}) do
    print(slot, item.name, item.amount)
end
```

### Giving an item from the console

`giveitem 3MD41UQDYSID water 5`, or with the server ID while they are online: `giveitem 12 water 5`

It works in the server console, and in the game for admins with the ace permission `command.giveitem`.

### Adding an item

Add it to `cfg/items.lua`:

```lua
burger = { label = 'Burger', description = 'Med ekstra ost', weight = 350, stack = 5 },
```

`weight` is in grams for one, and `stack` is how many fit in one slot. With `heal = 25`, players can use the item to get 25 health, and it is used up.

If you remove an item from the file, players keep the ones they have, but they weigh nothing and can't be used. They work again if you add it back.

### registerUsableItem(name, callback)

Makes an item do something when a player uses it. The callback has to remove the item itself, if it should be used up:

```lua
exports['st-core']:registerUsableItem('water', function(source, item)
    -- item has name, amount, slot and info
    local characterId = exports['st-core']:getCharacterId(source)

    if characterId and exports['st-core']:removeItem(characterId, item.name, 1, item.slot) then
        -- It was used up, now give them something for it
    end
end)
```

Returns `false` if the item isn't in `cfg/items.lua`. Each item has one callback, the last one registered counts. Register again if `st-core` has been restarted.

## Vehicles

Each vehicle has a permanent `vehicleId`: `VH` and 10 digits. It belongs to a character and keeps its ID when it gets a new owner.

| Function | Returns |
|---|---|
| `createVehicle(characterId, model, mods, silent)` | The new `vehicleId`, or `false` if the character or model doesn't exist. `mods` is optional. It doesn't put the vehicle in the world |
| `getVehicle(vehicleId)` | [Everything about it](#vehicle-data), or `false` |
| `getVehicles(characterId)` | A list with the same data for every vehicle they own |
| `setVehicleOwner(vehicleId, characterId, silent)` | `true`, or `false` if one of them doesn't exist |
| `setVehicleMods(vehicleId, mods)` | `true`, or `false` if a [mod](#mods) is invalid, and then nothing is changed. Changes only the mods you pass |
| `setVehicleFuel(vehicleId, fuel)` | `true` if it was set. `fuel` is from 0 to 100 |
| `deleteVehicle(vehicleId)` | `true` if it was deleted for good |
| `spawnVehicle(vehicleId, location)` | The network ID, or `false` if it is already out. `location` is `{ x, y, z, h }` by name. Leave it out to use the place it was last |
| `storeVehicle(vehicleId)` | `true` if it was saved and removed from the world, `false` if it wasn't out |
| `getVehicleId(netId)` | The `vehicleId` of a vehicle in the world, or `false` if it isn't a saved one |

The old and the new owner get a [notification](#notifications), unless `silent` is `true`.

These functions don't check who is asking. In a garage, check on the server that `getVehicle(vehicleId).characterId` is the player's own `characterId`.

```lua
local vehicleId = exports['st-core']:createVehicle(characterId, 'sultan', { primaryColour = 27, turbo = true })
local netId = vehicleId and exports['st-core']:spawnVehicle(vehicleId, { x = 215.8, y = -810.1, z = 30.7, h = 160.0 })
```

The condition and location are saved every 10 seconds while the vehicle is out, if they changed. When `st-core` stops, all vehicles are saved and removed from the world. They don't come back by themselves, spawn them again.

### Vehicle data

```lua
{
    vehicleId = 'VH2375718571',
    characterId = '3MD41UQDYSID', -- the owner
    model = 'sultan',
    label = 'Karin Sultan',
    plate = 'AB12345',
    engineHealth = 1000,          -- 0 to 1000, like the next two
    bodyHealth = 1000,
    tankHealth = 1000,
    fuel = 100,                   -- 0 to 100, nothing uses fuel yet
    dirt = 0,                     -- 0 to 15
    mods = { engine = 3, turbo = true, livery = 1 },
    damage = { tyres = { 0 }, windows = { 1 } }, -- burst tyres and broken windows, by the game's numbers
    location = { x = 1.0, y = 2.0, z = 3.0, h = 90.0 }, -- where it was last, or false
    netId = 1234                  -- false while it isn't out
}
```

### Mods

Mods you leave out are standard. Pass `false` to `setVehicleMods` to remove one.

| Mod | Value |
|---|---|
| `engine`, `brakes`, `transmission`, `suspension`, `armour`, `horn`, `spoiler`, `frontWheels` and the other parts in `shared/vehicleparts.lua` | The number of the part, from 0 |
| `livery`, `roofLivery` | The number of the livery, from 0 |
| `turbo`, `xenon`, `customTyres`, `bulletproofTyres` | `true` |
| `primaryColour`, `secondaryColour`, `pearlColour`, `wheelColour`, `interiorColour`, `dashboardColour` | The game's colour number. 0 is black |
| `customPrimary`, `customSecondary`, `neonColour`, `tyreSmokeColour` | `{ r = 255, g = 0, b = 0 }` |
| `neon` | `{ left = true, right = true, front = true, back = true }` |
| `extras` | `{ [1] = true, [2] = false }` |
| `wheelType`, `windowTint`, `plateStyle`, `xenonColour` | The game's number |

For a tuning shop, `exports['st-core']:getVehicleMods(vehicle)` in a **client** script reads all mods from a vehicle in this format. Send them to your own server script, check the price there and save them with `setVehicleMods`.

### Adding a vehicle

Add it to `cfg/vehicles.lua`. The key is the spawn name in lowercase:

```lua
bati = { label = 'Pegassi Bati 801', type = 'bike' },
```

If you remove a vehicle from the file, players keep it, but it can't be spawned until you add it back.

### Vehicle commands

They work in the server console, and in the game for admins with the ace permission `command.<name>`.

| Command | What it does |
|---|---|
| `givevehicle <character id or server id> <model>` | Creates a vehicle and shows its ID |
| `spawnvehicle <vehicle id> [server id]` | Spawns it in front of that player, or yourself |
| `storevehicle <vehicle id>` | Saves it and removes it from the world |

## Notifications

### notify(source, message, type, title, time)

Shows a notification to an online player. Only `source` and `message` are required:

```lua
exports['st-core']:notify(source, 'Du er for langt væk', 'error')
```

- `type` is `'success'`, `'error'`, `'info'` or `'warning'`. It is `'info'` if you leave it out.
- `title` is a standard title for the type if you leave it out.
- `time` is in milliseconds. It is `cfg.notify.time` if you leave it out.
- The text can have color tags from `noxen_notify`, like `~r~`. HTML is shown as plain text.

Returns `false` if the player isn't online or `noxen_notify` isn't running.

### Automatic notifications

Online players are told about these by themselves. Turn each one off in `cfg.notify`:

| Setting | When |
|---|---|
| `money` | Money is added, taken or set, or `removeMoney` is refused because they can't afford it |
| `items` | Items are added or taken, or `addItem` is refused because there isn't room |
| `job` | They get a new job or grade |
| `vehicles` | They get a vehicle, or it gets another owner |

To show your own message instead, pass `true` as `silent`, the last argument of the function. Use `nil` for the ones you skip: `addItem(characterId, 'water', 1, nil, true)`.

Players are also told when they use an item with `heal`, when an item can't be moved, and when their data isn't loaded. Admins get the answer to their commands as a notification.

## Examples

Sell something. Set the price on the server, because a player can change anything their client sends:

```lua
RegisterNetEvent('st-shop:buyWater', function()
    local src = source
    local characterId = exports['st-core']:getCharacterId(src)

    if characterId and exports['st-core']:removeMoney(characterId, 'cash', 25) then
        -- They paid. Give the money back if they can't carry the water
        if not exports['st-core']:addItem(characterId, 'water') then
            exports['st-core']:addMoney(characterId, 'cash', 25)
        end
    end
end)
```

Only for the police:

```lua
RegisterCommand('cuff', function(source)
    local characterId = exports['st-core']:getCharacterId(source)
    local job = characterId and exports['st-core']:getJob(characterId)

    if job and job.name == 'police' then
        -- Cuff someone
    end
end)
```

Set a job from the server console, also if the player is offline: `setjob 3MD41UQDYSID police 1`

```lua
RegisterCommand('setjob', function(source, args)
    if source ~= 0 then return end -- 0 is the server console

    local changed = exports['st-core']:setJob(args[1], args[2], args[3])
    print(changed and 'Job changed' or 'Character, job or grade not found')
end, true)
```

## Inside st-core

These are only available to scripts in `st-core` itself.

| Function | File | What it does |
|---|---|---|
| `debugPrint(category, message, ...)` | `shared/debug.lua` | Prints when `toggleDebug` is on. Client and server |
| `notifyChange(characterId, category, message, type, title)` | `server/notify.lua` | A notification if the character is online and `category` is on in `cfg.notify` |
| `replyToCommand(source, message, success, keep)` | `server/notify.lua` | Answers a command in the console or as a notification, or in the chat if `noxen_notify` isn't running. With `keep`, always in the chat too |
| `getOnlinePlayer(characterId)` | `server/player/playerdata.lua` | The live data of an online character, or `nil`. Changing it doesn't save it |
| `getPlayerBySource(source)` | `server/player/playerdata.lua` | The same, by `source` |
| `updateOffline(query, parameters)` | `server/player/playerdata.lua` | Runs an `UPDATE` for an offline character. Use it so a player who joins at the same moment gets the new data |
| `getStatus(player)` | `server/player/status.lua` | Health, armour and location, for the client |
| `toLocation(value)` | `server/player/status.lua` | A clean `{ x, y, z, h }`, or `nil` if it isn't a location |
| `getJobInfo(name, grade)` | `server/player/job.lua` | Job info from `cfg/jobs.lua`, or `nil` |
| `deepCopy(value)` | `server/player/playerdata.lua` | A copy of a table and everything in it |
| `decodeInventory(value)` | `server/player/inventory.lua` | Turns the saved JSON into items by slot |
| `createStartInventory()` | `server/player/inventory.lua` | `startItems` as JSON, for a new character |
| `waitForInventorySave(characterId)` | `server/player/inventory.lua` | Waits if the inventory is being saved. Call it before reading one from the database |
| `isUsableItem(name)` | `server/player/useitem.lua` | If something is registered for the item |
| `checkAccess(playerId)` | `server/core.lua` | If a player may join: `true`, `'notAllowlisted'`, the ban, or `false` if they don't exist |
| `checkUserIds(identifiers)` | `server/core.lua` | Finds the `playerId` from FiveM identifiers, or `nil` |
| `insertIds(identifiers)` | `server/core.lua` | Creates a new player and returns the `playerId`, or `nil` |
| `getLicense(identifiers)` | `server/core.lua` | Finds the license in a list of identifiers, or `false` |
| `toPlayerId(value)` | `server/identifiers.lua` | The value as a player ID, or `nil` if it can't be one |
| `toCharacterId(value)` | `server/identifiers.lua` | The value as a character ID in uppercase, or `nil` if it can't be one |
| `generateCharacterId()` | `server/identifiers.lua` | Makes a new, unused character ID |
| `toVehicleId(value)` | `server/identifiers.lua` | The value as a vehicle ID in uppercase, or `nil` if it can't be one |
| `generateVehicleId()` | `server/identifiers.lua` | Makes a new, unused vehicle ID |
| `mergeMods(mods, changes)` | `server/vehicle/mods.lua` | The mods with the changes added, or `nil` and the invalid one |
| `withVehicle(vehicleId, action)` | `server/vehicle/vehicledata.lua` | Runs `action` while nothing else changes the vehicle |
| `readVehicle(vehicleId)` | `server/vehicle/vehicledata.lua` | The live data if it is out, otherwise read from the database |
| `updateCondition(spawned)` | `server/vehicle/spawn.lua` | Reads damage and location from the world |
| `sendVehicleSetup(vehicleId)` | `server/vehicle/spawn.lua` | Puts the saved mods on a vehicle that is out |
| `removeFromWorld(vehicleId)` | `server/vehicle/spawn.lua` | Saves and removes it. Call it inside `withVehicle` |
| `SavePlayerStatus()` | `client/status.lua` | Sends health, armour and location to the server |
| `LoadPlayerStatus(status)` | `client/status.lua` | Puts the player at the saved location, with the saved health and armour |
| `GetPlayerAppearance(ped)` | `client/clothing.lua` | Reads model, clothes, props and hair. Uses your own ped if you leave it out |
| `LoadPlayerAppearance(appearance)` | `client/clothing.lua` | Puts a saved appearance on the player |

### Clothing and status events

Clothing, health, armour and location are saved every 10 seconds and loaded when a player spawns. After a death, the player gets full health instead of the saved health.

| Event | Direction | What it does |
|---|---|---|
| `nex_server:playerSpawned` | Client to server | Asks for the saved clothing |
| `nex_client:playerSpawned` | Server to client | Sends the clothing, or `false` for a new character, and the health, armour and location |
| `nex_server:registerPlayerAppearance` | Client to server | Saves the first clothing. Ignored if some is already saved |
| `nex_client:savePlayerAppearance` | Server to client | Asks the client to save |
| `nex_server:savePlayerAppearance` | Client to server | Saves the clothing |
| `nex_server:savePlayerStatus` | Client to server | Saves health, armour and location |

### Inventory events

The player only gets their items when they open the inventory, and after that only the slots that change.

| Event | Direction | What it does |
|---|---|---|
| `nex_server:openInventory` | Client to server | Asks for the items, and for changes until it is closed |
| `nex_client:openInventory` | Server to client | Sends all items and opens the window |
| `nex_client:updateInventory` | Server to client | Sends the slots that changed |
| `nex_server:closeInventory` | Client to server | Stops the changes |
| `nex_server:moveItem` | Client to server | Moves, stacks, splits or swaps |
| `nex_server:useItem` | Client to server | Uses the item in a slot |
| `nex_client:heal` | Server to client | Gives health from an item with `heal` |

The window itself is in `client/ui`.

### Vehicle events

The server spawns the vehicle and puts plate, fuel, mods and damage in the state bag `vehicleSetup`. The client that controls the vehicle puts them on, and then sends `nex_server:vehicleReady`. From then on the server reads the damage itself.

## Debugging

Set `toggleDebug = true` in `cfg/config.lua` and restart `st-core`. Server output is in the server console and client output is in F8:

```
[debug:money] 3MD41UQDYSID cash -25, balance is now 475
```

Turn it off on a live server.
