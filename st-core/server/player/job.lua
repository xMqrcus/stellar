-- Builds the full job info from cfg/jobs.lua, or returns nil if the job or grade doesn't exist
function getJobInfo(name, grade)
    grade = math.tointeger(tonumber(grade))
    local job = cfg.jobs[name]
    local gradeInfo = job and grade and job.grades[grade]
    if not gradeInfo then
        return nil
    end

    return {
        name = name,
        label = job.label,
        grade = grade,
        title = gradeInfo.title,
        salary = gradeInfo.salary
    }
end

-- These work online and offline
function getJob(characterId)
    local player = getOnlinePlayer(characterId) or getPlayerData(characterId)
    debugPrint('job', 'getJob %s: %s', characterId, player and player.job.name or 'character not found')
    return player and deepCopy(player.job) or false
end

-- Returns false if the character, job or grade doesn't exist
function setJob(characterId, name, grade)
    local job = getJobInfo(name, grade or 0)
    if not job then
        debugPrint('job', 'setJob %s refused, job %s (grade %s) does not exist', characterId, name, grade or 0)
        return false
    end
    if not getPlayerData(characterId) then
        debugPrint('job', 'setJob refused, character %s not found', characterId)
        return false
    end

    local query = 'UPDATE playerdata SET job = ?, job_grade = ? WHERE character_id = ?'
    local parameters = {job.name, job.grade, toCharacterId(characterId)}

    -- Checked after getPlayerData, because they can join or leave while it reads
    local player = getOnlinePlayer(characterId)
    if player then
        player.job = job
        MySQL.update(query, parameters)
    else
        updateOffline(query, parameters)
    end
    debugPrint('job', 'setJob %s: %s (grade %s), %s', characterId, job.name, job.grade, player and 'online' or 'offline')
    return true
end

exports('getJob', getJob)
exports('setJob', setJob)
