cfg = {
   allowlist = true,

   -- Shows what the scripts are doing in the server console and in F8.
   -- Turn it off on a live server, everyone who opens F8 sees the client part.
   toggleDebug = false,

   -- What a player gets on their first join
   startMoney = { cash = 0, bank = 0 },
   defaultJob = { name = 'unemployed', grade = 0 } -- must exist in cfg/jobs.lua
}