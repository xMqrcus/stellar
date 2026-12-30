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
end)
