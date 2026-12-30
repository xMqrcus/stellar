-- Prints to the console when cfg.toggleDebug is true: the server console for
-- server scripts and F8 for client scripts. Every %s in the message is filled
-- in with the values after it, for example:
--   debugPrint('money', '%s now has %s', characterId, amount)
function debugPrint(category, message, ...)
    if cfg.toggleDebug then
        print(('[debug:%s] %s'):format(category, message:format(...)))
    end
end
