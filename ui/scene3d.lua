local _, ns = ...
local atan2 = math.atan2 or math.atan
local cos = math.cos
local sin = math.sin
local TURN_PX = 0.01
local TILT_PX = 0.004
local PHASES = { "p1", "t1", "p2", "t2", "p3" }
local S = { on = false }
ns.Scene3D = S
local frame, stage, btn, phaseBtn
local db
local roomId = {}
function S.Bind(saved)
    db = saved
    for i = 1, #ns.raids do
        local places = ns.raids[i].places
        for j = 1, #places do
            local def = places[j]
            if not roomId[def.room] then roomId[def.room] = def.id end
        end
    end
end
function S.Api()
    local api = ManaCodeRaidHelperReplay
    if type(api) ~= "table" or (tonumber(api.VERSION) or 0) < 2 or type(api.Stage) ~= "function"
        or type(api.RoomState) ~= "function" then
        return nil
    end
    return api
end
local flats = {}
function S.Flat(p, cx, cy, pinId)
    local api = ManaCodeRaidHelperReplay
    if type(api) ~= "table" or (tonumber(api.VERSION) or 0) < 3 or type(api.Flat) ~= "function" then return nil end
    local id = S.RoomFor(p, cx, cy, pinId)
    if not id then return nil end
    local f = flats[id]
    if f == nil then
        f = api.Flat(id)
        if type(f) ~= "table" or type(f.path) ~= "string" or type(f.coords) ~= "table" or not tonumber(f.half) then f = false end
        flats[id] = f
    end
    return f or nil
end
local floors = {}
function S.FloorBase(p)
    local api = ManaCodeRaidHelperReplay
    if not p or type(api) ~= "table" or (tonumber(api.VERSION) or 0) < 4 or type(api.Floor) ~= "function" then return nil end
    local key = p.area .. ":" .. p.floor
    local f = floors[key]
    if f == nil then
        f = api.Floor(p.area, p.floor)
        if type(f) ~= "string" then f = false end
        floors[key] = f
    end
    return f or nil
end
function S.RoomFor(p, cx, cy, pinId)
    if not p then return nil end
    local room = ns.Where.RoomAt(p, cx, cy)
    if not room then return nil end
    local def = ns.PlaceDef(pinId)
    if def and ns.rooms[def.room] == room then return pinId end
    for key, r in pairs(ns.rooms) do
        if r == room then return roomId[key] end
    end
    return nil
end
function S.Build(map)
    frame = CreateFrame("Frame", nil, map)
    frame:SetAllPoints(map)
    frame:SetFrameLevel(map:GetFrameLevel() + 1)
    return frame
end
local painted
local function PaintButton(tip)
    if not btn then return end
    local api = S.Api()
    local key = table.concat({ tostring(api ~= nil), tostring(db.view3d), tostring(S.on), tostring(S.id), tostring(tip),
                               tostring(stage and stage.phase) }, "|")
    if key == painted then return end
    painted = key
    if not api then
        if btn:IsShown() then btn:Hide() end
        if phaseBtn:IsShown() then phaseBtn:Hide() end
        return
    end
    if not btn:IsShown() then btn:Show() end
    btn:SetLabel(ns.T(db.view3d and "VIEW_3D" or "VIEW_FLAT"))
    if btn.active ~= S.on then btn:SetActive(S.on) end
    local lines = { { text = ns.T("TIP_VIEW_3D") }, { key = ns.T("KEY_LMB"), text = ns.T(db.view3d and "ACT_FLAT" or "ACT_3D") },
                    { key = ns.T("KEY_ALT_LMB"), text = ns.T("ACT_TURN") } }
    if db.view3d and not S.on and tip then lines[#lines + 1] = { text = tip, tone = "bad" } end
    ns.UI.Tip(btn, ns.T("VIEW_3D"), lines)
    local phases = S.zal and stage:Phases()
    if phases then
        if not phaseBtn:IsShown() then phaseBtn:Show() end
        local key = stage.phase or "p1"
        phaseBtn:SetLabel(ns.T("PHASE_" .. key))
        ns.UI.Tip(phaseBtn, ns.T("PHASE_LONG_" .. key), { { text = ns.T("TIP_PHASE") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_PHASE") } })
    elseif phaseBtn:IsShown() then
        phaseBtn:Hide()
    end
end
function S.Sync(p, cx, cy, pinId)
    local api = S.Api()
    local want = api ~= nil and db ~= nil and db.view3d
    local id = want and S.RoomFor(p, cx, cy, pinId) or nil
    local floorBase = want and S.FloorBase(p) or nil
    local tip
    local zal = false
    if id then
        local state, hint = api.RoomState(id)
        if state == "on" then
            stage = stage or api.Stage(frame)
            zal = stage ~= nil and stage:Use(id)
            if zal and stage.phase and stage.phase ~= db.phase then stage:Phase(db.phase) end
        elseif not floorBase then
            tip = hint or ns.T("TIP_NO_3D")
        end
    elseif want and not floorBase then
        tip = ns.T("TIP_NO_3D")
    end
    local on = zal or (floorBase ~= nil and want)
    if on and not stage then stage = api.Stage(frame) end
    if on and stage == nil then on = false end
    if not zal and stage and S.zal then stage:Release() end
    if not on and stage and S.on then stage:Hide() end
    S.on, S.zal, S.id, S.floor = on, zal, zal and id or nil, on and floorBase or nil
    if not zal then S.zalHidden = false end
    PaintButton(tip)
    return on
end
function S.Draw(cx, cy, zoom, size, alpha)
    if not S.on then return end
    stage:Look(cx, cy, zoom, size, size)
    if S.zal then
        local a = alpha or 1
        if frame:GetAlpha() ~= a then frame:SetAlpha(a) end
        if a <= 0.01 then
            if not S.zalHidden then
                stage:Hide()
                S.zalHidden = true
            end
        else
            S.zalHidden = false
            if not stage:Draw() then S.zal = false end
        end
    end
end
function S.ToScreen(x, y)
    return stage:ToScreen(x, y)
end
function S.ToCanvas(sx, sy)
    return stage:ToCanvas(sx, sy)
end
function S.Delta(dx, dy)
    local ax, ay = stage:ToCanvas(0, 0)
    local bx, by = stage:ToCanvas(dx, dy)
    if not ax or not bx then return 0, 0 end
    return bx - ax, by - ay
end
function S.Turn(dx, dy)
    if S.on then stage:Turn(dx * TURN_PX, -dy * TILT_PX) end
end
function S.Facing(x, y, facing)
    local ax, ay = stage:ToScreen(x, y)
    local bx, by = stage:ToScreen(x - sin(facing) * 10, y - cos(facing) * 10)
    if not ax or not bx then return facing end
    return atan2(-(bx - ax), -(by - ay))
end
function S.Hide()
    if stage then stage:Release() end
    S.on, S.zal, S.id, S.floor = false, false, nil, nil
end
function S.Buttons(head, top, onChange)
    btn = ns.Kit.ToolButton(head, "ManaCodeTacticsView3D")
    btn.onClick = function()
        db.view3d = not db.view3d
        onChange()
        ns.Kit.TipShow(btn)
    end
    btn:Hide()
    top:Add(btn)
    phaseBtn = ns.Kit.ToolButton(head, "ManaCodeTacticsPhase")
    phaseBtn.onClick = function()
        local cur = db.phase
        for i = 1, #PHASES do
            if PHASES[i] == cur then
                db.phase = PHASES[i % #PHASES + 1]
                break
            end
        end
        onChange()
        ns.Kit.TipShow(phaseBtn)
    end
    phaseBtn:Hide()
    top:Add(phaseBtn)
    PaintButton(nil)
end
S.PHASES = PHASES
