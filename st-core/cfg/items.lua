-- Every item in the game. The key is the item name used in scripts and in the database.
--   label        the name players see
--   description  shown when the item is selected (optional)
--   weight       in grams, for one
--   stack        how many fit in one slot, 1 if they can't be stacked
--   heal         makes the item usable: it gives this much health and is used up (optional)
-- For anything else an item should do, see registerUsableItem in the README.
cfg.items = {
    water   = { label = 'Vand',    description = 'En flaske vand',         weight = 500, stack = 10 },
    bread   = { label = 'Brød',    description = 'Et friskbagt brød',      weight = 300, stack = 10 },
    bandage = { label = 'Bandage', description = 'Stopper blødninger',     weight = 100, stack = 10, heal = 25 },
    lockpick = { label = 'Dirk',   description = 'Kan åbne simple låse',   weight = 50,  stack = 5 },
    phone   = { label = 'Telefon', description = 'En helt almindelig mobil', weight = 200, stack = 1 }
}
