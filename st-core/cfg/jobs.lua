-- Grades are numbered from 0. Salary is only stored here, nothing pays it out yet.
cfg.jobs = {
    unemployed = {
        label = 'Arbejdsløs',
        grades = {
            [0] = { title = 'Arbejdsløs', salary = 0 }
        }
    },
    police = {
        label = 'Politi',
        grades = {
            [0] = { title = 'Politielev', salary = 500 },
            [1] = { title = 'Betjent', salary = 750 },
            [2] = { title = 'Politichef', salary = 1000 }
        }
    },
    ambulance = {
        label = 'Ambulance',
        grades = {
            [0] = { title = 'Redderelev', salary = 500 },
            [1] = { title = 'Paramediciner', salary = 750 },
            [2] = { title = 'Overlæge', salary = 1000 }
        }
    }
}
