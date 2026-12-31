-- Added to playerdata if missing, so tables from older versions are updated too
local playerdataColumns = {
    { name = 'character_id', definition = 'CHAR(12) NULL UNIQUE' },
    { name = 'name',         definition = "VARCHAR(255) NOT NULL DEFAULT ''" },
    { name = 'cash',         definition = 'BIGINT NOT NULL DEFAULT 0' },
    { name = 'bank',         definition = 'BIGINT NOT NULL DEFAULT 0' },
    { name = 'job',          definition = "VARCHAR(50) NOT NULL DEFAULT 'unemployed'" },
    { name = 'job_grade',    definition = 'INT NOT NULL DEFAULT 0' },
    { name = 'inventory',    definition = 'LONGTEXT NULL' } -- JSON
}

-- True once all tables and columns exist
databaseReady = false

-- Creates the tables on startup if they don't exist
MySQL.ready(function()
    MySQL.query.await([[
CREATE TABLE IF NOT EXISTS `user` (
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
    `id`       INT UNSIGNED NOT NULL,               -- same as user.id
    `clothing` LONGTEXT     NULL,                   -- JSON
    PRIMARY KEY (`id`),
    CONSTRAINT `fk_playerdata_user` FOREIGN KEY (`id`)
        REFERENCES `user` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])

    local existing = {}
    for _, column in ipairs(MySQL.query.await("SELECT COLUMN_NAME AS name FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'playerdata'")) do
        existing[column.name] = true
    end
    for _, column in ipairs(playerdataColumns) do
        if not existing[column.name] then
            debugPrint('db', 'adding column %s to playerdata', column.name)
            MySQL.query.await(('ALTER TABLE `playerdata` ADD COLUMN `%s` %s'):format(column.name, column.definition))
        end
    end

    -- Characters from before character ids existed
    for _, row in ipairs(MySQL.query.await('SELECT id FROM playerdata WHERE character_id IS NULL')) do
        MySQL.update.await('UPDATE playerdata SET character_id = ? WHERE id = ?', {generateCharacterId(), row.id})
    end

    databaseReady = true
    debugPrint('db', 'tables are ready')
end)
