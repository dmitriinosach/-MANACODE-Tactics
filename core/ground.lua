local _, ns = ...
local cos = math.cos
local rad = math.rad
local sin = math.sin
local sqrt = math.sqrt
local tan = math.tan
local NEAR = 0.3
local JUMP_V = 7.95555
local GRAVITY = 19.29110527
local FOV = 54
local VIEW_LETTERS = { "A", "B", "C", "D", "E" }
local G = { NEAR = NEAR, JUMP_V = JUMP_V, GRAVITY = GRAVITY, FOV = FOV }
ns.Ground = G
function G.Camera(px, py, facing, cal, h, lift)
    local th = rad(cal.pitch)
    local a = facing + rad(cal.yaw or 0)
    local Fx, Fy = -sin(a), cos(a)
    local c, s = cos(th), sin(th)
    local d = cal.dist
    local cam = {}
    cam.cx = px - d * c * Fx
    cam.cy = py - d * c * Fy
    cam.cz = cal.height + d * s + (lift or 0)
    cam.fx, cam.fy, cam.fz = c * Fx, c * Fy, -s
    cam.rx, cam.ry = Fy, -Fx
    cam.ux = cam.ry * cam.fz
    cam.uy = -cam.rx * cam.fz
    cam.uz = cam.rx * cam.fy - cam.ry * cam.fx
    cam.k = (h / 2) / tan(rad(cal.fov or FOV) / 2)
    return cam
end
function G.ReadView(slot, get)
    local l = VIEW_LETTERS[slot]
    if not l then return nil, nil, nil end
    local p, d = tonumber(get("cameraPitch" .. l)), tonumber(get("cameraDistance" .. l))
    if not p or not d then return nil, nil, nil end
    return p, d, tonumber(get("cameraYaw" .. l)) or 0
end
local function View(cam, X, Y, Z)
    local vx, vy, vz = X - cam.cx, Y - cam.cy, Z - cam.cz
    return vx * cam.rx + vy * cam.ry, vx * cam.ux + vy * cam.uy + vz * cam.uz, vx * cam.fx + vy * cam.fy + vz * cam.fz
end
G.View = View
function G.Project(cam, X, Y)
    local x, y, z = View(cam, X, Y, 0)
    if z < NEAR then return nil, nil end
    return x / z * cam.k, -y / z * cam.k
end
function G.Segment(cam, AX, AY, BX, BY)
    local x1, y1, z1 = View(cam, AX, AY, 0)
    local x2, y2, z2 = View(cam, BX, BY, 0)
    if z1 < NEAR and z2 < NEAR then return nil, nil, nil, nil end
    if z1 < NEAR then
        local t = (NEAR - z1) / (z2 - z1)
        x1, y1, z1 = x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, NEAR
    elseif z2 < NEAR then
        local t = (NEAR - z2) / (z1 - z2)
        x2, y2, z2 = x2 + (x1 - x2) * t, y2 + (y1 - y2) * t, NEAR
    end
    local k = cam.k
    return x1 / z1 * k, -y1 / z1 * k, x2 / z2 * k, -y2 / z2 * k
end
function G.World(x, y, ypp)
    return x * ypp, -y * ypp
end
function G.Canvas(X, Y, ypp)
    return X / ypp, -Y / ypp
end
function G.Unproject(cam, sx, sy)
    local dx, dy, dz = sx / cam.k, -sy / cam.k, 1
    local wx = dx * cam.rx + dy * cam.ux + dz * cam.fx
    local wy = dx * cam.ry + dy * cam.uy + dz * cam.fy
    local wz = dy * cam.uz + dz * cam.fz
    if wz >= -1e-6 then return nil, nil end
    local t = -cam.cz / wz
    return cam.cx + wx * t, cam.cy + wy * t
end
function G.JumpLift(t)
    local z = JUMP_V * t - GRAVITY * t * t / 2
    if z < 0 then return 0 end
    return z
end
function G.ClipRange(ax, ay, bx, by, px, py, R)
    local dx, dy = bx - ax, by - ay
    local fx, fy = ax - px, ay - py
    local a = dx * dx + dy * dy
    local inA = fx * fx + fy * fy <= R * R
    local gx, gy = bx - px, by - py
    local inB = gx * gx + gy * gy <= R * R
    if inA and inB then return ax, ay, bx, by end
    if a < 1e-12 then return nil, nil, nil, nil end
    local b = 2 * (fx * dx + fy * dy)
    local c = fx * fx + fy * fy - R * R
    local disc = b * b - 4 * a * c
    if disc < 0 then return nil, nil, nil, nil end
    local r = sqrt(disc)
    local t1, t2 = (-b - r) / (2 * a), (-b + r) / (2 * a)
    if t1 < 0 then t1 = 0 end
    if t2 > 1 then t2 = 1 end
    if t1 >= t2 then return nil, nil, nil, nil end
    return ax + dx * t1, ay + dy * t1, ax + dx * t2, ay + dy * t2
end
function G.Dist(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return sqrt(dx * dx + dy * dy)
end
