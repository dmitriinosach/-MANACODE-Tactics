local _, ns = ...
local abs = math.abs
local max = math.max
local min = math.min
local ZOOM_MAX = 50
local VIEW_SLOT = 5
local READ_EVERY = 0.1
local LOOK_HOLD = 0.25
local PITCH_MIN = 10
local PITCH_SPEED = 90
local UP_EXTRA = 0.3
local VIEW_BLEND = 1
local ZOOM_SPEED = 8.33
local ZOOM_SETTLE = 0.2
local ZOOM_WAIT_MAX = 5
local C = {}
ns.GroundCam = C
local G = ns.Ground
local db
local live, probed = false, false
local yaw, yawSeen = 0, false
local readAt
local free, freeAt, lookAt, rmbAt
local jumpAt
local known, saved = false, false
local below = 0
local steps
local posing = false
local stepAt = 0
local zoomUntil = 0
local dirty = false
local savedDist
local view = { dist = 0, pitch = 0, height = 0, yaw = 0 }
function C.Bind(base)
    db = base
end
function C.MaxZoom()
    local m = (tonumber(GetCVar("cameraDistanceMax")) or 15) * (tonumber(GetCVar("cameraDistanceMaxFactor")) or 1)
    return max(1, min(ZOOM_MAX, m))
end
function C.Speed()
    local s = tonumber(GetCVar("cameraPitchMoveSpeed"))
    if not s or s <= 0 then return PITCH_SPEED end
    return s
end
local function ZoomSpeed()
    local s = tonumber(GetCVar("cameraDistanceSmoothSpeed"))
    if not s or s <= 0 then return ZOOM_SPEED end
    return s
end
function C.Pitch()
    if live then return db.pitch end
    return db.top - below
end
function C.Live()
    return live
end
function C.Known()
    return live or known
end
function C.Moving()
    return steps ~= nil
end
local function Touching()
    return lookAt ~= nil or rmbAt ~= nil or (IsMouselooking and IsMouselooking() and true or false)
end
function C.Read()
    if not db or (probed and not live) then return end
    probed = true
    SaveView(VIEW_SLOT)
    local p, d, y = G.ReadView(VIEW_SLOT, GetCVar)
    live = p ~= nil
    if live then
        db.pitch, db.dist, yaw = p, d, y
        if y ~= 0 then yawSeen = true end
    end
end
local function SaveIfSettled()
    if not dirty or steps or Touching() or GetTime() < zoomUntil then return end
    SaveView(VIEW_SLOT)
    savedDist = db.dist
    saved, dirty = true, false
end
local Next
local function Finish(s, el)
    if s.dir == "up" then
        MoveViewUpStop()
        below = s.full and 0 or max(0, below - C.Speed() * el)
    elseif s.dir == "down" then
        MoveViewDownStop()
        below = below + C.Speed() * el
    end
end
local function Tick()
    if not steps then
        ns.Ticker.Off("groundpose")
        return
    end
    local s = steps[1]
    local el = GetTime() - stepAt
    if el < s.dur then return end
    Finish(s, el)
    table.remove(steps, 1)
    Next()
end
function Next()
    local s = steps and steps[1]
    if not s then
        steps = nil
        ns.Ticker.Off("groundpose")
        if not live then
            known = true
            if posing then dirty = true end
            db.pitch = C.Pitch()
        end
        posing = false
        return
    end
    stepAt = GetTime()
    if s.dir == "up" then MoveViewUpStart() elseif s.dir == "down" then MoveViewDownStart() end
end
local function Run(list)
    if steps then Finish(steps[1], GetTime() - stepAt) end
    steps = list
    posing = false
    for i = 1, #list do
        if list[i].dir ~= "blend" then posing = true end
    end
    ns.Ticker.On("groundpose", 0, Tick)
    Next()
end
function C.Pose(target)
    if not db then return end
    local top = db.top
    target = max(PITCH_MIN, min(top, target or top))
    local list = { { dir = "up", dur = 180 / C.Speed() + UP_EXTRA, full = true } }
    if not live and target < top - 0.01 then list[2] = { dir = "down", dur = (top - target) / C.Speed() } end
    known = false
    CameraZoomOut(ZOOM_MAX)
    Run(list)
end
function C.Step(delta)
    if not db or live or steps then return end
    if not known then
        C.Pose(db.top + min(0, delta))
        return
    end
    local now = C.Pitch()
    local target = max(PITCH_MIN, min(db.top, now + delta))
    if target >= db.top - 0.01 then
        Run({ { dir = "up", dur = (db.top - now) / C.Speed() + UP_EXTRA, full = true } })
    elseif target > now then
        Run({ { dir = "up", dur = (target - now) / C.Speed() } })
    elseif target < now then
        Run({ { dir = "down", dur = (now - target) / C.Speed() } })
    end
end
local function Return()
    if live or not known then return end
    if not saved then
        known = false
        return
    end
    SetView(VIEW_SLOT)
    if savedDist then db.dist = savedDist end
    dirty = false
    Run({ { dir = "blend", dur = VIEW_BLEND } })
end
function C.Zoom(delta)
    if not db or live then return end
    local was = db.dist
    db.dist = max(0, min(C.MaxZoom(), db.dist + delta))
    local wait = min(ZOOM_WAIT_MAX, abs(db.dist - was) / ZoomSpeed() + ZOOM_SETTLE)
    zoomUntil = max(zoomUntil, GetTime() + wait)
    if known then dirty = true end
end
function C.Look(down)
    if down then
        lookAt = GetTime()
        return
    end
    local held = lookAt and GetTime() - lookAt or 0
    lookAt = nil
    if held < LOOK_HOLD then return end
    if live then
        local x, y = ns.Where.Unit("player")
        free, freeAt = true, x and { x, y } or nil
    else
        Return()
    end
end
function C.Turn(down)
    if down then
        rmbAt = GetTime()
        free, freeAt = false, nil
        return
    end
    local held = rmbAt and GetTime() - rmbAt or 0
    rmbAt = nil
    if held >= LOOK_HOLD then Return() end
end
function C.Jump()
    if IsSwimming() or IsFlying() or IsFalling() then return end
    jumpAt = GetTime()
end
function C.Lift()
    if not jumpAt then return 0 end
    local t = GetTime() - jumpAt
    if t > 0.15 and not IsFalling() then
        jumpAt = nil
        return 0
    end
    return G.JumpLift(t)
end
function C.Tick()
    if not db then return end
    local now = GetTime()
    if not readAt or now - readAt >= READ_EVERY then
        readAt = now
        C.Read()
    end
    if free and freeAt then
        local x, y = ns.Where.Unit("player")
        if x and (x - freeAt[1]) ^ 2 + (y - freeAt[2]) ^ 2 > 0.25 then free, freeAt = false, nil end
    end
    SaveIfSettled()
end
function C.State()
    if live then
        if yawSeen then return "ready" end
        if free or (lookAt and GetTime() - lookAt >= LOOK_HOLD) then return "look" end
        return "ready"
    end
    if steps and steps[1].dir ~= "blend" then return "wait" end
    if not known then return "none" end
    if lookAt and GetTime() - lookAt >= LOOK_HOLD then return "look" end
    if steps or Touching() or GetTime() < zoomUntil then return "fade" end
    return "ready"
end
function C.View()
    view.dist, view.pitch, view.height = db.dist, C.Pitch(), db.height
    view.yaw = live and yaw or 0
    return view
end
function C.Yaw()
    return yaw
end
function C.Off()
    if steps then
        Finish(steps[1], GetTime() - stepAt)
        steps = nil
        ns.Ticker.Off("groundpose")
        if not live and posing then known = false end
        posing = false
    end
end
local hooked = false
function C.Hook()
    if hooked then return end
    hooked = true
    hooksecurefunc("CameraZoomIn", function(d) C.Zoom(-(tonumber(d) or 1)) end)
    hooksecurefunc("CameraZoomOut", function(d) C.Zoom(tonumber(d) or 1) end)
    hooksecurefunc("CameraOrSelectOrMoveStart", function() C.Look(true) end)
    hooksecurefunc("CameraOrSelectOrMoveStop", function() C.Look(false) end)
    hooksecurefunc("TurnOrActionStart", function() C.Turn(true) end)
    hooksecurefunc("TurnOrActionStop", function() C.Turn(false) end)
    hooksecurefunc("JumpOrAscendStart", function() C.Jump() end)
end
