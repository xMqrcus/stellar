cfg = {
   allowlist = true,

   -- Shows what the scripts are doing in the server console and in F8.
   -- Turn it off on a live server, everyone who opens F8 sees the client part.
   toggleDebug = false,

   -- What a player gets on their first join
   startMoney = { cash = 0, bank = 0 },
   defaultJob = { name = 'unemployed', grade = 0 }, -- must exist in cfg/jobs.lua
   startItems = {}, -- for example { { name = 'water', amount = 2 } }, from cfg/items.lua

   -- Notifications, shown by the resource noxen_notify
   notify = {
      time = 5000, -- in milliseconds
      sound = false,
      -- Tell players when these change
      money = true,
      items = true,
      job = true,
      vehicles = true
   },

   inventory = {
      slots = 30,
      maxWeight = 30000, -- in grams
      key = 'F2' -- Players can change it themselves under Key Bindings in the settings
   }
}