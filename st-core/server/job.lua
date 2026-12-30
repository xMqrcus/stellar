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

function getJob(src)
    local player = getPlayer(src)
    return player and getJobInfo(player.job.name, player.job.grade) or false
end

-- Returns false if the player isn't loaded, or the job or grade doesn't exist
function setJob(src, name, grade)
    local player = getPlayer(src)
    local job = getJobInfo(name, grade or 0)
    if not player or not job then
        return false
    end

    player.job = job
    MySQL.update('UPDATE playerdata SET job = ?, job_grade = ? WHERE id = ?', {job.name, job.grade, player.id})
    return true
end

exports('getJob', getJob)
exports('setJob', setJob)
