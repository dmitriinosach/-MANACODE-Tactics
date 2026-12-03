local _, ns = ...
local abs = math.abs
local deg = math.deg
local floor = math.floor
local max = math.max
local min = math.min
local ZOOM_MAX = 50
local VIEW_SLOT = 5
local VIEW_PITCH = 10
local VIEW_DIST = 13.88
local STOP = 89
local PITCH_MIN = 10
local PITCH_SPEED = 90
local UP_EXTRA = 0.3
local LAG_FRAMES = 2
local ZOOM_SPEED = 8.33
local ZOOM_SETTLE = 0.2
local ZOOM_WAIT_MAX = 5
local BLEND = "cameraViewBlendStyle"
local BLEND_INSTANT = "2"
local FAR = "cameraDistanceMax"
local FAR_FACTOR = "cameraDistanceMaxFactor"
local SPEED = "cameraPitchMoveSpeed"
local MODE_SPEED = 30
local DRIFT_MOVES = 8
local DRAG_DEG = 0.3
local MOUNT_LIFT = 1.5
local DRAG_STEP_PX = 24
local DRAG_STEP = 3
local C = {}
ns.GroundCam = C
local G = ns.Ground
local db
local on = false
local saved, dirty = false, false
local pitch, want = VIEW_PITCH, VIEW_PITCH
local move
local yaw = 0
local dragging = false
local dragY = 0
local facing
local zoomUntil = 0
local lastAt
local frame = 0
local jumpAt
local starts = 0
local view = { dist = 0, pitch = 0, height = 0, yaw = 0 }
local function Restore()
    local saved = db.cvars
    if not saved then return end
    for name, value in pairs(saved) do SetCVar(name, value) end
    db.cvars = nil
end
local function Borrow(name, value)
    local saved = db.cvars
    if not saved then
        saved = {}
        db.cvars = saved
    end
    if saved[name] == nil then saved[name] = GetCVar(name) end
    SetCVar(name, value)
end
local function Turn(a)
    FlipCameraYaw(a)
    yaw = (yaw + a + 180) % 360 - 180
    db.flip = yaw ~= 0 and yaw or nil
end
local function Unturn()
    local a = db.flip
    if a and a ~= 0 then FlipCameraYaw(-a) end
    db.flip, yaw = nil, 0
end
function C.Bind(base)
    db = base
    if db.blend then
        SetCVar(BLEND, db.blend)
        db.blend = nil
    end
    Restore()
    Unturn()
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
    return max(-STOP, min(STOP, pitch))
end
function C.Yaw()
    return yaw
end
function C.Moving()
    return move ~= nil
end
function C.Locked()
    return on and saved and not dirty and not move and not dragging and GetTime() >= zoomUntil
end
local function Advance(now, el)
    local m = move
    if not m then return end
    local travel = C.Speed() * max(0, now - m.t0 - LAG_FRAMES * el)
    pitch = m.base + (m.up and travel or -travel)
end
local function Halt()
    local m = move
    if not m then return end
    if m.up then MoveViewUpStop() else MoveViewDownStop() end
    move = nil
    if pitch > STOP then pitch = STOP elseif pitch < -STOP then pitch = -STOP end
    dirty = true
end
function C.Aim(target, age)
    if not on then return end
    want = max(PITCH_MIN, min(STOP, target or STOP))
    local up = want > pitch
    if move and move.up == up then return end
    Halt()
    if abs(want - pitch) < 0.01 then return end
    move = { up = up, t0 = GetTime() - (age or 0), base = pitch }
    starts = starts + 1
    if up then MoveViewUpStart() else MoveViewDownStart() end
end
function C.Step(delta)
    C.Aim(want + delta)
end
function C.On(target)
    if not db or on then return end
    on = true
    Borrow(BLEND, BLEND_INSTANT)
    Borrow(FAR, tostring(floor(ZOOM_MAX / max(1, tonumber(GetCVar(FAR_FACTOR)) or 1))))
    Borrow(SPEED, tostring(min(C.Speed(), MODE_SPEED)))
    ResetView(VIEW_SLOT)
    SetView(VIEW_SLOT)
    pitch, want, yaw, move, starts = VIEW_PITCH, VIEW_PITCH, 0, nil, 0
    local far = db.zoom
    db.dist = VIEW_DIST
    saved, dirty, dragging, lastAt = false, true, false, nil
    facing = GetPlayerFacing()
    if far and far > VIEW_DIST then
        CameraZoomOut(far - VIEW_DIST)
    elseif far and far < VIEW_DIST then
        CameraZoomIn(VIEW_DIST - far)
    end
    C.Aim(target)
end
function C.Off()
    if not on then return end
    Halt()
    on, saved, dirty, dragging = false, false, false, false
    db.zoom = db.dist
    Unturn()
    SaveView(VIEW_SLOT)
    Restore()
end
function C.DragStart()
    if not on then return end
    dragging, dragY = true, 0
end
function C.Drag(dx, dy)
    if not dragging then return end
    if dx ~= 0 then Turn(-dx * DRAG_DEG) end
    dragY = dragY + dy
    local n = dragY >= 0 and floor(dragY / DRAG_STEP_PX) or -floor(-dragY / DRAG_STEP_PX)
    if n == 0 then return end
    dragY = dragY - n * DRAG_STEP_PX
    C.Aim(want + n * DRAG_STEP, frame / 2)
end
function C.DragStop()
    if not dragging then return end
    dragging = false
    dirty = true
end
function C.Zoom(delta)
    if not on then return end
    local was = db.dist
    db.dist = max(0, min(C.MaxZoom(), db.dist + delta))
    local wait = min(ZOOM_WAIT_MAX, abs(db.dist - was) / ZoomSpeed() + ZOOM_SETTLE)
    zoomUntil = max(zoomUntil, GetTime() + wait)
    dirty = true
end
function C.Jump()
    if not on or IsSwimming() or IsFlying() or IsFalling() then return end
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
    if not on then return end
    local now = GetTime()
    local el = lastAt and now - lastAt or 0
    lastAt, frame = now, el
    local f = GetPlayerFacing()
    if f and facing and not db.follow then
        local d = (deg(f - facing) + 180) % 360 - 180
        if d ~= 0 then
            Turn(-d)
            dirty = true
        end
    end
    facing = f
    local m = move
    if m then
        Advance(now, el)
        local speed = C.Speed()
        if want >= STOP then
            if pitch >= STOP + speed * UP_EXTRA then
                Halt()
                starts = 0
            end
        elseif (m.up and pitch >= want - speed * el / 2) or (not m.up and pitch <= want + speed * el / 2) then
            Halt()
        end
    end
    if move or dragging or now < zoomUntil then return end
    if dirty then
        SaveView(VIEW_SLOT)
        saved, dirty = true, false
    end
    if saved then SetView(VIEW_SLOT) end
end
function C.Drift()
    return on and starts >= DRIFT_MOVES
end
function C.State()
    if not on then return "none" end
    if GetTime() < zoomUntil then return "fade" end
    return "ready"
end
function C.View()
    view.dist, view.pitch, view.yaw = db.dist, C.Pitch(), yaw
    view.height = db.height + (IsMounted() and MOUNT_LIFT or 0)
    return view
end
local hooked = false
function C.Hook()
    if hooked then return end
    hooked = true
    hooksecurefunc("CameraZoomIn", function(d) C.Zoom(-(tonumber(d) or 1)) end)
    hooksecurefunc("CameraZoomOut", function(d) C.Zoom(tonumber(d) or 1) end)
    hooksecurefunc("JumpOrAscendStart", function() C.Jump() end)
end
