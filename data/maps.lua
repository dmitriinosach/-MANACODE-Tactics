local _, ns = ...
ns.mapScale = {
    IcecrownCitadel = {
        [0] = { w = 12200.0, h = 8133.3 },
        [1] = { w = 1355.5, h = 903.6 },
        [2] = { w = 1067.0, h = 711.3 },
        [3] = { w = 195.5, h = 130.3 },
        [4] = { w = 773.7, h = 515.8 },
        [5] = { w = 1148.7, h = 765.8 },
        [6] = { w = 373.7, h = 249.1 },
        [7] = { w = 293.3, h = 195.5 },
        [8] = { w = 247.9, h = 165.3 },
    },
    Ulduar = {
        [1] = { w = 3287.5, h = 2191.7 },
        [2] = { w = 669.5, h = 446.3 },
        [3] = { w = 1328.5, h = 885.6 },
        [4] = { w = 910.5, h = 607.0 },
        [5] = { w = 1569.5, h = 1046.3 },
        [6] = { w = 619.5, h = 413.0 },
    },
    TheArgentColiseum = {
        [0] = { w = 2600.0, h = 1733.3 },
        [1] = { w = 370.0, h = 246.7 },
        [2] = { w = 740.0, h = 493.3 },
    },
    TheRubySanctum = {
        [0] = { w = 752.1, h = 502.1 },
    },
    Arathi = { [0] = { w = 3600.0, h = 2400.0 } },
    Elwynn = { [0] = { w = 3470.8, h = 2314.6 } },
    Stormwind = { [0] = { w = 1737.5, h = 1158.3 } },
    Durotar = { [0] = { w = 5287.5, h = 3525.0 } },
    Ogrimmar = { [0] = { w = 1402.6, h = 935.4 } },
}
ns.mapTerrain = {
    Ulduar = true,
}
ns.rooms = {
    lanathel = { area = "IcecrownCitadel", floor = 6, cx = 511, cy = 310, r = 160 },
    lichking = { area = "IcecrownCitadel", floor = 7, cx = 500, cy = 349, r = 255 },
    marrowgar = { area = "IcecrownCitadel", floor = 1, cx = 390, cy = 402, r = 66 },
    deathwhisper = { area = "IcecrownCitadel", floor = 1, cx = 390, cy = 540, r = 66 },
    gunship = { area = "IcecrownCitadel", floor = 2, cx = 625, cy = 318, r = 100 },
    deathbringer = { area = "IcecrownCitadel", floor = 3, cx = 520, cy = 300, r = 230 },
    festergut = { area = "IcecrownCitadel", floor = 5, cx = 199, cy = 440, r = 48 },
    rotface = { area = "IcecrownCitadel", floor = 5, cx = 199, cy = 270, r = 48 },
    putricide = { area = "IcecrownCitadel", floor = 5, cx = 125, cy = 355, r = 52 },
    council = { area = "IcecrownCitadel", floor = 5, cx = 518, cy = 95, r = 58 },
    valithria = { area = "IcecrownCitadel", floor = 5, cx = 769, cy = 475, r = 85 },
    sindragosa = { area = "IcecrownCitadel", floor = 4, cx = 365, cy = 115, r = 78 },
    frostmourne = { area = "IcecrownCitadel", floor = 8, cx = 470, cy = 365, r = 130 },
    halion = { area = "TheRubySanctum", floor = 0, cx = 495, cy = 366, r = 80 },
    leviathan = { area = "Ulduar", floor = 1, cx = 493, cy = 276, r = 40 },
    razorscale = { area = "Ulduar", floor = 1, cx = 537, cy = 175, r = 30 },
    ignis = { area = "Ulduar", floor = 1, cx = 374, cy = 177, r = 28 },
    xt002 = { area = "Ulduar", floor = 1, cx = 487, cy = 103, r = 30 },
    ironcouncil = { area = "Ulduar", floor = 2, cx = 165, cy = 366, r = 92 },
    kologarn = { area = "Ulduar", floor = 2, cx = 372, cy = 91, r = 80 },
    algalon = { area = "Ulduar", floor = 2, cx = 796, cy = 307, r = 72 },
    hodir = { area = "Ulduar", floor = 3, cx = 674, cy = 425, r = 32 },
    auriaya = { area = "Ulduar", floor = 3, cx = 549, cy = 488, r = 46 },
    thorim = { area = "Ulduar", floor = 3, cx = 691, cy = 322, r = 47 },
    freya = { area = "Ulduar", floor = 3, cx = 521, cy = 160, r = 40 },
    vezax = { area = "Ulduar", floor = 4, cx = 531, cy = 416, r = 92 },
    yogg = { area = "Ulduar", floor = 4, cx = 682, cy = 263, r = 100 },
    mimiron = { area = "Ulduar", floor = 5, cx = 439, cy = 271, r = 38 },
    tocArena = { area = "TheArgentColiseum", floor = 1, cx = 505, cy = 356, r = 165 },
    tocAnubarak = { area = "TheArgentColiseum", floor = 2, cx = 514, cy = 219, r = 85 },
}
local function P(id, name, room)
    return { id = id, room = room or id, name = name }
end
ns.raids = {
    { id = "ICC", area = "IcecrownCitadel", name = "RAID_ICC", places = {
        P("marrowgar", "BOSS_MARROWGAR"), P("deathwhisper", "BOSS_DEATHWHISPER"), P("gunship", "BOSS_GUNSHIP"),
        P("deathbringer", "BOSS_SAURFANG"), P("festergut", "BOSS_FESTERGUT"), P("rotface", "BOSS_ROTFACE"),
        P("putricide", "BOSS_PUTRICIDE"), P("council", "BOSS_COUNCIL"), P("lanathel", "BOSS_LANATHEL"),
        P("valithria", "BOSS_VALITHRIA"), P("sindragosa", "BOSS_SINDRAGOSA"), P("lichking", "BOSS_LICHKING"),
        P("frostmourne", "BOSS_FROSTMOURNE"),
    } },
    { id = "RS", area = "TheRubySanctum", name = "RAID_RS", places = { P("halion", "BOSS_HALION") } },
    { id = "TOC", area = "TheArgentColiseum", name = "RAID_TOC", places = {
        P("tocBeasts", "BOSS_BEASTS", "tocArena"), P("tocJaraxxus", "BOSS_JARAXXUS", "tocArena"),
        P("tocChampions", "BOSS_CHAMPIONS", "tocArena"), P("tocTwins", "BOSS_TWINS", "tocArena"),
        P("tocAnubarak", "BOSS_ANUBARAK"),
    } },
    { id = "ULD", area = "Ulduar", name = "RAID_ULD", places = {
        P("leviathan", "BOSS_LEVIATHAN"), P("ignis", "BOSS_IGNIS"), P("razorscale", "BOSS_RAZORSCALE"),
        P("xt002", "BOSS_XT002"), P("ironcouncil", "BOSS_IRONCOUNCIL"), P("kologarn", "BOSS_KOLOGARN"),
        P("auriaya", "BOSS_AURIAYA"), P("hodir", "BOSS_HODIR"), P("thorim", "BOSS_THORIM"), P("freya", "BOSS_FREYA"),
        P("mimiron", "BOSS_MIMIRON"), P("vezax", "BOSS_VEZAX"), P("yogg", "BOSS_YOGG"), P("algalon", "BOSS_ALGALON"),
    } },
}
function ns.PlaceDef(id)
    if not id then return nil, nil end
    for i = 1, #ns.raids do
        local raid = ns.raids[i]
        for j = 1, #raid.places do
            if raid.places[j].id == id then return raid.places[j], raid end
        end
    end
    return nil, nil
end
ns.CANVAS_W = 1002
ns.CANVAS_H = 668
ns.minimapYards = {
    outdoor = { [0] = 466 + 2 / 3, [1] = 400, [2] = 333 + 1 / 3, [3] = 266 + 2 / 3, [4] = 200, [5] = 133 + 1 / 3 },
    indoor = { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 },
}
