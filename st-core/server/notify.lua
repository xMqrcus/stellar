-- Notifications on the player's screen, shown by the resource noxen_notify

local NOXEN = 'noxen_notify'
local TITLES = { success = 'Udført', error = 'Fejl', info = 'Information', warning = 'Advarsel' }
local ESCAPES = { ['&'] = '&amp;', ['<'] = '&lt;', ['>'] = '&gt;', ['"'] = '&quot;', ["'"] = '&#39;' }

-- noxen_notify shows the text as HTML, so without this a name could run code on someone's screen
local function escape(text)
    return (tostring(text):gsub('[&<>"\']', ESCAPES))
end

-- Shows a notification to an online player. kind is 'success', 'error', 'info' or 'warning', and
-- 'info' if you leave it out. title and time (in milliseconds) are optional.
-- Returns false if the player isn't online or noxen_notify isn't running.
function notify(src, message, kind, title, time)
    src = tonumber(src)
    if not src or src <= 0 or not GetPlayerName(src) then
        debugPrint('notify', 'not sent, source %s is not online', src)
        return false
    end
    if GetResourceState(NOXEN) ~= 'started' then
        debugPrint('notify', 'not sent to source %s, %s is not running', src, NOXEN)
        return false
    end

    kind = TITLES[kind] and kind or 'info'
    TriggerClientEvent('noxen:notify', src, escape(title or TITLES[kind]), escape(message), kind,
        time or cfg.notify.time, cfg.notify.sound)
    debugPrint('notify', 'sent to source %s (%s): %s', src, kind, message)
    return true
end

-- Tells a character about a change to their data, if they are online and it is turned on in
-- cfg.notify. category is the name there: money, items, job or vehicles.
function notifyChange(characterId, category, message, kind, title)
    local player = cfg.notify[category] and getOnlinePlayer(characterId)
    return player and notify(player.source, message, kind, title) or false
end

-- The answer to a command: the console, or a notification with the chat as backup.
-- With keep it is always in the chat too, for things they have to copy.
function replyToCommand(src, message, success, keep)
    if src == 0 then
        print(message)
    elseif not notify(src, message, success and 'success' or 'error') or keep then
        TriggerClientEvent('chat:addMessage', src, { args = { message } })
    end
end

exports('notify', notify)
