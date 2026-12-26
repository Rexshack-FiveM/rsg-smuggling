-- The places for a drop come from the game's own crate drop (am_crate_drop.c): four spots where crates land, and where the plane comes from.
-- The buyers stand where the game sends weapon deliveries (gb_gunrunning.c); which way they face is an estimate.
-- The game script this is based on (fm_content_arms_trafficking.c) has no places for drops or buyers in it: those come from Rockstar's servers.

Config.Places = {
    { at = vector3(2320.90, 1452.71, 62.24), from = vector3(3319.88, 1396.30, 177.91), -- RON wind farm
        spots = { vector4(2320.90, 1452.71, 62.24, 354.5), vector4(2353.57, 1510.12, 53.16, 98.8), vector4(2294.48, 1508.46, 61.16, 284.4), vector4(2287.75, 1476.69, 69.90, 313.3) } },
    { at = vector3(1063.98, 2338.24, 48.61), from = vector3(-361.99, 2414.31, 471.97), -- Great Chaparral
        spots = { vector4(1063.98, 2338.24, 48.61, 350.1), vector4(1008.18, 2370.16, 54.57, 265.7), vector4(1128.30, 2345.03, 52.29, 72.4), vector4(1075.68, 2394.36, 51.50, 178.5) } },
    { at = vector3(1725.84, 3028.07, 61.22), from = vector3(768.11, 4080.21, 438.65), -- Grand Senora Desert, rocks
        spots = { vector4(1725.84, 3028.07, 61.22, 67.0), vector4(1609.88, 3047.90, 46.80, 263.2), vector4(1674.13, 3113.69, 43.66, 30.7), vector4(1731.60, 3019.93, 61.43, 157.6) } },
    { at = vector3(1002.52, 4324.70, 39.19), from = vector3(-865.82, 4403.58, 604.22), -- north shore of the Alamo Sea
        spots = { vector4(1002.52, 4324.70, 39.19, 3.4), vector4(1019.28, 4405.16, 42.18, 73.8), vector4(995.63, 4394.13, 47.87, 355.3), vector4(972.67, 4352.73, 43.76, 282.6) } },
    { at = vector3(-1714.58, 4954.13, 7.25), from = vector3(-688.85, 7607.53, 349.11), -- Raton Canyon coast
        spots = { vector4(-1714.58, 4954.13, 7.25, 116.4), vector4(-1689.05, 4954.64, 10.65, 102.0), vector4(-1714.61, 4982.89, 7.95, 148.2), vector4(-1733.63, 4983.35, 5.29, 172.4) } },
    { at = vector3(-2405.70, 4210.71, 10.51), from = vector3(-3820.06, 4296.78, 220.07), -- North Chumash
        spots = { vector4(-2405.70, 4210.71, 10.51, 146.9), vector4(-2382.96, 4205.87, 21.62, 121.7), vector4(-2407.65, 4137.37, 17.56, 35.9), vector4(-2375.45, 4184.97, 22.81, 93.2) } },
    { at = vector3(1892.23, 592.24, 189.37), from = vector3(2961.06, -102.18, 483.75), -- Tataviam Mountains reservoir
        spots = { vector4(1892.23, 592.24, 189.37, 249.6), vector4(1927.44, 591.72, 177.82, 159.7), vector4(1906.45, 577.16, 174.87, 198.9), vector4(1896.54, 584.77, 177.40, 211.7) } },
    { at = vector3(1422.10, -2184.86, 61.84), from = vector3(2283.10, -1684.92, 109.89), -- El Burro oil fields
        spots = { vector4(1422.10, -2184.86, 61.84, 30.7), vector4(1394.92, -2087.58, 53.44, 201.3), vector4(1391.63, -2205.37, 60.47, 18.7), vector4(1357.79, -2191.32, 58.68, 108.7) } },
    { at = vector3(2790.81, 2842.27, 35.18), from = vector3(3896.27, 2191.89, 350.81), -- Davis Quartz
        spots = { vector4(2790.81, 2842.27, 35.18, 41.2), vector4(2796.61, 2874.40, 39.16, 131.4), vector4(2778.49, 2831.88, 39.72, 35.0), vector4(2756.63, 2855.26, 36.86, 279.9) } },
    { at = vector3(2466.81, 3784.97, 39.98), from = vector3(1528.50, 5012.70, 555.90), -- Stab City hills
        spots = { vector4(2466.81, 3784.97, 39.98, 150.9), vector4(2491.59, 3769.75, 43.35, 88.8), vector4(2477.98, 3761.75, 40.93, 24.6), vector4(2450.20, 3755.67, 40.97, 67.8) } },
    { at = vector3(1917.19, 4609.00, 37.63), from = vector3(3711.55, 4878.36, 404.15), -- Grapeseed fields
        spots = { vector4(1917.19, 4609.00, 37.63, 154.3), vector4(1932.69, 4649.75, 39.50, 244.4), vector4(1876.04, 4609.20, 36.26, 180.4), vector4(1927.87, 4635.51, 39.43, 88.5) } },
    { at = vector3(574.23, 2924.32, 39.73), from = vector3(-1071.61, 2496.11, 332.69), -- Harmony scrapland
        spots = { vector4(574.23, 2924.32, 39.73, 213.2), vector4(541.81, 2870.41, 42.13, 288.7), vector4(625.12, 2877.85, 38.16, 87.2), vector4(598.08, 2930.77, 39.91, 321.4) } },
    { at = vector3(-519.83, 3036.58, 34.82), from = vector3(-2460.68, 2015.02, 839.10), -- Zancudo River
        spots = { vector4(-519.83, 3036.58, 34.82, 209.6), vector4(-459.05, 2991.12, 25.77, 78.4), vector4(-531.21, 2980.93, 25.18, 168.8), vector4(-461.06, 3029.61, 27.94, 297.3) } },
    { at = vector3(-417.44, 4308.39, 63.35), from = vector3(-2603.97, 4864.05, 631.50), -- Cassidy Creek
        spots = { vector4(-417.44, 4308.39, 63.35, 234.5), vector4(-438.71, 4340.65, 61.07, 278.5), vector4(-368.85, 4339.04, 57.18, 77.1), vector4(-393.70, 4374.43, 54.22, 64.5) } },
}

Config.Buyers = {
    vector4(2508.89, 4215.86, 38.93, 60.0), -- east of the Alamo Sea
    vector4(1374.14, -2217.43, 59.7, 90.0), -- El Burro Heights
    vector4(-107.09, 2795.58, 52.3, 150.0), -- Grand Senora Desert
    vector4(917.25, 3567.43, 32.77, 180.0), -- south shore of the Alamo Sea
    vector4(227.65, -3133.41, 4.79, 270.0), -- Elysian Island
    vector4(909.16, -2093.44, 29.49, 180.0), -- Cypress Flats
    vector4(-673.68, -2391.01, 12.89, 60.0), -- near the airport
    vector4(-230.97, 6350.82, 31.43, 45.0), -- Paleto Bay
}
