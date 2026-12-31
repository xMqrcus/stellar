# st-garage

Garages where players take out and park their own vehicles. The vehicles themselves are in [st-core](../st-core/README.md#vehicles).

## Setup

Requires `st-core`. Start it first in `server.cfg`:

```cfg
ensure st-core
ensure st-garage
```

Messages are shown with `notify` in `st-core`. If that isn't available, they are shown in the chat.

| Setting | File | What it does |
|---|---|---|
| `toggleDebug` | `cfg/config.lua` | Shows what the scripts do in the server console and in F8. Turn it off on a live server |
| `maxVehiclesOut` | `cfg/config.lua` | How many vehicles a player can have out at the same time |
| `recall` | `cfg/config.lua` | Lets players bring a vehicle that is out back to the garage, if nobody is in it |
| `blip` | `cfg/config.lua` | The icon on the map |
| `cfg.garages` | `cfg/garages.lua` | All garages, with where to open them, where to park and where vehicles come out |

## How it works

- Players press E on foot at the garage to see their vehicles. They can take out any of them at every garage, also boats and aircraft.
- The vehicle comes out on the first free spot, and the player is put in it.
- To park, the owner drives into the white circle and presses E. The condition is saved, so a damaged vehicle is still damaged next time.
- A vehicle is out when `st-core` says it is. Nothing is saved here, and there is no database table.

The server checks the owner, the distance, the number of vehicles out and the free spots.

There is no impound yet.

## Events

`garageId` is the number of the garage in `cfg/garages.lua`.

| Event | Direction | What it does |
|---|---|---|
| `st-garage:open` | Client to server | Asks for the vehicles at a garage |
| `st-garage:open` | Server to client | Sends the vehicles and opens the window |
| `st-garage:update` | Server to client | Sends the vehicles again, if the window is open |
| `st-garage:close` | Server to client | Closes the window |
| `st-garage:takeOut` | Client to server | Takes out a vehicle, by `garageId` and `vehicleId` |
| `st-garage:enter` | Server to client | Puts the player in the vehicle |
| `st-garage:recall` | Client to server | Brings a vehicle back, by `garageId` and `vehicleId` |
| `st-garage:park` | Client to server | Parks the vehicle the player is driving |
| `st-garage:leave` | Server to client | Makes the player get out before it is parked |
