-- Every garage:
--   name    shown at the top of the window
--   garage  where players open the garage, on foot
--   park    where they drive in to park
--   spots   where vehicles come out, x, y, z and heading. The first free one is used.
cfg.garages = {
    {
        name = 'Legion Square',
        garage = vector3(213.61, -809.01, 30.51),
        park = vector3(215.83, -803.01, 30.80),
        spots = {
            vector4(205.91, -801.07, 31.01, 250.0),
            vector4(207.26, -798.62, 30.98, 250.0),
            vector4(208.19, -796.24, 30.96, 250.0),
            vector4(209.22, -793.68, 30.94, 250.0),
            vector4(209.76, -790.92, 30.93, 250.0),
            vector4(219.71, -809.04, 30.68, 250.0),
            vector4(220.67, -806.52, 30.69, 250.0),
            vector4(222.22, -804.23, 30.67, 250.0),
            vector4(223.20, -801.83, 30.66, 250.0),
            vector4(223.60, -799.12, 30.66, 250.0)
        }
    },
    {
        name = 'Adams Apple Bilforhandler',
        garage = vector3(-16.31, -1079.18, 26.67),
        park = vector3(-9.75, -1080.84, 26.67),
        spots = {
            vector4(-9.95, -1096.86, 26.67, 92.0),
            vector4(-10.91, -1099.96, 26.67, 92.0),
            vector4(-11.99, -1102.75, 26.67, 92.0),
            vector4(-14.19, -1107.03, 26.67, 92.0)
        }
    },
    {
        name = 'Jobcenter',
        garage = vector3(-6.28, -742.50, 44.16),
        park = vector3(-29.79, -734.23, 44.19),
        spots = {
            vector4(-12.80, -740.64, 43.78, 75.0),
            vector4(37.52, -713.40, 44.09, 155.0),
            vector4(41.09, -702.69, 44.09, 155.0)
        }
    },
    {
        name = 'Legion Square Bank',
        garage = vector3(99.29, -1076.96, 29.23),
        park = vector3(106.04, -1062.88, 29.19),
        spots = {
            vector4(107.50, -1080.57, 29.19, 155.0)
        }
    },
    {
        name = 'Innocence Boulevard',
        garage = vector3(-240.09, -1469.73, 31.51),
        park = vector3(-236.66, -1476.83, 31.42),
        spots = {
            vector4(-236.66, -1476.83, 31.42, 317.0)
        }
    },
    {
        name = 'Groove Street',
        garage = vector3(-65.35, -1826.93, 26.94),
        park = vector3(-62.94, -1840.78, 26.68),
        spots = {
            vector4(-62.94, -1840.78, 26.68, 317.0)
        }
    },
    {
        name = 'Elgin Ave',
        garage = vector3(536.09, -144.50, 58.46),
        park = vector3(540.69, -136.86, 59.39),
        spots = {
            vector4(540.69, -136.86, 59.39, 174.0)
        }
    },
    {
        name = 'Senora Freeway',
        garage = vector3(2762.80, 3493.60, 55.39),
        park = vector3(2774.46, 3484.84, 55.32),
        spots = {
            vector4(2774.46, 3484.84, 55.32, 63.0)
        }
    },
    {
        name = 'Paleto Tank',
        garage = vector3(159.09, 6590.36, 32.08),
        park = vector3(150.73, 6598.30, 31.84),
        spots = {
            vector4(150.73, 6598.30, 31.84, 177.0)
        }
    }
}
