-- The tables, and which permanent id each one belongs to:
--   userdata    the user, the whole person (playerId)
--   playerdata  the character: job, inventory, health, location, clothing... (characterId)
--   vehicles    one row per vehicle (vehicleId), with the characterId of the owner
-- New data for a character needs a column in playerdataColumns below.

-- Added to playerdata if missing, so tables from older versions are updated too
local playerdataColumns = {
    { name = 'character_id', definition = 'CHAR(12) NULL UNIQUE' },
    { name = 'name',         definition = "VARCHAR(255) NOT NULL DEFAULT ''" },
    { name = 'cash',         definition = 'BIGINT NOT NULL DEFAULT 0' },
    { name = 'bank',         definition = 'BIGINT NOT NULL DEFAULT 0' },
    { name = 'job',          definition = "VARCHAR(50) NOT NULL DEFAULT 'unemployed'" },
    { name = 'job_grade',    definition = 'INT NOT NULL DEFAULT 0' },
    { name = 'inventory',    definition = 'LONGTEXT NULL' }, -- JSON
    { name = 'health',       definition = 'INT NOT NULL DEFAULT 200' },
    { name = 'armour',       definition = 'INT NOT NULL DEFAULT 0' },
    { name = 'location',     definition = 'VARCHAR(255) NULL' } -- JSON with x, y, z and h
}

-- True once all tables and columns exist
databaseReady = false

local function tableExists(name)
    return MySQL.scalar.await('SELECT 1 FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', {name}) ~= nil
end

-- The columns of a table by name, with key and collation
local function getColumns(name)
    local columns = {}
    for _, column in ipairs(MySQL.query.await('SELECT COLUMN_NAME AS name, COLUMN_KEY AS columnKey, COLLATION_NAME AS collation FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', {name})) do
        columns[column.name] = column
    end
    return columns
end

-- The table was called user in older versions. A rename keeps every row.
local function renameUserTable()
    if not tableExists('user') then
        return
    end
    if tableExists('userdata') then
        print('The database has both a user and a userdata table. st-core uses userdata and ignores user.')
        return
    end
    debugPrint('db', 'renaming the table user to userdata')
    MySQL.query.await('RENAME TABLE `user` TO `userdata`')
end

-- In older versions playerdata was keyed by the user, in a column called id.
-- Every step can be repeated, so it continues where it was if the server stops in the middle.
local function keyPlayerdataByCharacter()
    local columns = getColumns('playerdata')
    if columns.character_id.columnKey ~= 'PRI' then
        debugPrint('db', 'changing the key of playerdata to character_id')
        -- The foreign key to the user needs an index of its own before the old key can go
        if not MySQL.scalar.await("SELECT 1 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'playerdata' AND INDEX_NAME = 'uq_playerdata_user'") then
            MySQL.query.await('ALTER TABLE `playerdata` ADD UNIQUE KEY `uq_playerdata_user` (`id`)')
        end
        MySQL.query.await('ALTER TABLE `playerdata` MODIFY `character_id` CHAR(12) NOT NULL, DROP PRIMARY KEY, ADD PRIMARY KEY (`character_id`)')
    end
    if columns.id then
        debugPrint('db', 'renaming the column id in playerdata to user_id')
        MySQL.query.await('ALTER TABLE `playerdata` CHANGE `id` `user_id` INT UNSIGNED NOT NULL')
    end
end

-- The location was saved inside the clothing in older versions
local function moveLocationsOutOfClothing()
    for _, row in ipairs(MySQL.query.await("SELECT character_id, clothing FROM playerdata WHERE location IS NULL AND clothing LIKE '%\"coords\"%'")) do
        local clothing = json.decode(row.clothing)
        local location = clothing and toLocation(clothing.coords)
        if location then
            clothing.coords = nil
            MySQL.update.await('UPDATE playerdata SET location = ?, clothing = ? WHERE character_id = ?', {json.encode(location), json.encode(clothing), row.character_id})
            debugPrint('db', 'moved the location of %s out of the clothing', row.character_id)
        end
    end
end

-- Creates the tables on startup if they don't exist, and updates tables from older versions
MySQL.ready(function()
    renameUserTable()

    MySQL.query.await([[
CREATE TABLE IF NOT EXISTS `userdata` (
    `id`          INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `identifier`  VARCHAR(64)  NOT NULL,            -- "license:..."
    `ip`          VARCHAR(64)  NOT NULL,            -- "ip:..."
    -- INT on purpose: oxmysql returns TINYINT(1)/BOOLEAN as true/false,
    -- but server/core.lua compares these with 0 and 1
    `allowlisted` INT          NOT NULL DEFAULT 0,
    `banned`      INT          NOT NULL DEFAULT 0,
    -- never NULL, because the ban message concatenates them
    `banreason`   VARCHAR(255) NOT NULL DEFAULT '',
    `bannedby`    VARCHAR(100) NOT NULL DEFAULT '',
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_user_identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])

    MySQL.query.await([[
CREATE TABLE IF NOT EXISTS `playerdata` (
    `character_id` CHAR(12)     NOT NULL,
    `user_id`      INT UNSIGNED NOT NULL,           -- same as userdata.id
    `clothing`     LONGTEXT     NULL,               -- JSON
    PRIMARY KEY (`character_id`),
    -- One character per user for now
    UNIQUE KEY `uq_playerdata_user` (`user_id`),
    CONSTRAINT `fk_playerdata_user` FOREIGN KEY (`user_id`)
        REFERENCES `userdata` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])

    local existing = getColumns('playerdata')
    for _, column in ipairs(playerdataColumns) do
        if not existing[column.name] then
            debugPrint('db', 'adding column %s to playerdata', column.name)
            MySQL.query.await(('ALTER TABLE `playerdata` ADD COLUMN `%s` %s'):format(column.name, column.definition))
        end
    end

    -- Characters from before character ids existed
    if existing.id then
        for _, row in ipairs(MySQL.query.await('SELECT id FROM playerdata WHERE character_id IS NULL')) do
            MySQL.update.await('UPDATE playerdata SET character_id = ? WHERE id = ?', {generateCharacterId(), row.id})
        end
    end

    keyPlayerdataByCharacter()
    moveLocationsOutOfClothing()

    -- A foreign key only works between columns with the same collation, and an older
    -- playerdata table can have another one than the database uses for new tables
    MySQL.query.await(([[
CREATE TABLE IF NOT EXISTS `vehicles` (
    `vehicle_id`    CHAR(12)    NOT NULL,           -- VH and 10 digits
    `character_id`  CHAR(12)    NOT NULL,           -- the owner
    `model`         VARCHAR(50) NOT NULL,           -- a name from cfg/vehicles.lua
    `plate`         VARCHAR(8)  NOT NULL,
    `engine_health` FLOAT       NOT NULL DEFAULT 1000,
    `body_health`   FLOAT       NOT NULL DEFAULT 1000,
    `tank_health`   FLOAT       NOT NULL DEFAULT 1000,
    `fuel`          FLOAT       NOT NULL DEFAULT 100,
    `dirt`          FLOAT       NOT NULL DEFAULT 0,
    `mods`          LONGTEXT    NULL,               -- JSON: tuning, looks, colours and livery
    `damage`        LONGTEXT    NULL,               -- JSON: burst tyres and broken windows
    `location`      VARCHAR(255) NULL,              -- JSON with x, y, z and h
    PRIMARY KEY (`vehicle_id`),
    UNIQUE KEY `uq_vehicles_plate` (`plate`),
    KEY `idx_vehicles_character` (`character_id`),
    CONSTRAINT `fk_vehicles_playerdata` FOREIGN KEY (`character_id`)
        REFERENCES `playerdata` (`character_id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=%s
    ]]):format(getColumns('playerdata').character_id.collation))

    databaseReady = true
    debugPrint('db', 'tables are ready')
end)
