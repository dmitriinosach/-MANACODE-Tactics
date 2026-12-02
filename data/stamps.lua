local _, ns = ...
ns.stampDefs = {
    target = { target = true, name = "STAMP_TARGET" },
    skull = { mark = 8, global = "RAID_TARGET_8" },
    cross = { mark = 7, global = "RAID_TARGET_7" },
    square = { mark = 6, global = "RAID_TARGET_6" },
    moon = { mark = 5, global = "RAID_TARGET_5" },
    triangle = { mark = 4, global = "RAID_TARGET_4" },
    diamond = { mark = 3, global = "RAID_TARGET_3" },
    circle = { mark = 2, global = "RAID_TARGET_2" },
    star = { mark = 1, global = "RAID_TARGET_1" },
    tank = { role = "tank", global = "TANK" },
    healer = { role = "heal", global = "HEALER" },
    dps = { role = "dd", global = "DAMAGER" },
    marrowgar = { tex = "Interface\\Icons\\Achievement_Boss_LordMarrowgar", name = "BOSS_MARROWGAR" },
    deathwhisper = { tex = "Interface\\Icons\\Achievement_Boss_LadyDeathwhisper", name = "BOSS_DEATHWHISPER" },
    saurfang = { tex = "Interface\\Icons\\Achievement_Boss_Saurfang", name = "BOSS_SAURFANG" },
    festergut = { tex = "Interface\\Icons\\Achievement_Boss_FestergutRotface", name = "BOSS_FESTERGUT" },
    rotface = { tex = "Interface\\Icons\\Achievement_Boss_FestergutRotface", name = "BOSS_ROTFACE" },
    putricide = { tex = "Interface\\Icons\\Achievement_Boss_ProfPutricide", name = "BOSS_PUTRICIDE" },
    council = { tex = "Interface\\Icons\\Achievement_Boss_PrinceTaldaram", name = "BOSS_COUNCIL" },
    lanathel = { tex = "Interface\\Icons\\Achievement_Boss_Lanathel", name = "BOSS_LANATHEL" },
    sindragosa = { tex = "Interface\\Icons\\Achievement_Boss_Sindragosa", name = "BOSS_SINDRAGOSA" },
    lichking = { tex = "Interface\\Icons\\Achievement_Boss_LichKing", name = "BOSS_LICHKING" },
    valkyr = { spell = 69037 },
    horror = { spell = 70372 },
    spirit = { spell = 69200 },
    vile = { spell = 70498 },
    defile = { spell = 72762 },
}
ns.stampCommon = { "target", "skull", "cross", "square", "moon", "triangle", "diamond", "circle", "star", "tank", "healer", "dps" }
ns.stampFloor = {
    ["IcecrownCitadel:1"] = { "marrowgar", "deathwhisper" },
    ["IcecrownCitadel:3"] = { "saurfang" },
    ["IcecrownCitadel:4"] = { "sindragosa" },
    ["IcecrownCitadel:5"] = { "festergut", "rotface", "putricide", "council" },
    ["IcecrownCitadel:6"] = { "lanathel" },
    ["IcecrownCitadel:7"] = { "lichking", "valkyr", "horror", "spirit", "vile", "defile" },
    ["IcecrownCitadel:8"] = { "lichking", "spirit" },
}
function ns.StampsFor(key)
    local out = {}
    local own = key and ns.stampFloor[key]
    if own then
        for i = 1, #own do out[#out + 1] = own[i] end
    end
    for i = 1, #ns.stampCommon do out[#out + 1] = ns.stampCommon[i] end
    return out
end
function ns.StampTexture(id)
    local d = ns.stampDefs[id]
    if not d then return nil end
    if d.role then return ns.Kit.RolePicFile(d.role) end
    return ns.ART .. "stamps\\" .. id
end
function ns.StampName(id)
    local d = ns.stampDefs[id]
    if not d then return id end
    if d.spell then return (GetSpellInfo(d.spell)) or id end
    if d.global then return _G[d.global] or id end
    return ns.T(d.name or id)
end
