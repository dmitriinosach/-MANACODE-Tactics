local _, ns = ...
local T = {}
ns.Ticker = T
local subs = {}
local count = 0
local frame
local ticking = false
local pending = {}
local function OnUpdate(self, elapsed)
    ticking = true
    for _, s in pairs(subs) do
        s.left = s.left - elapsed
        if s.left <= 0 then
            s.left = s.every
            s.fn(elapsed)
        end
    end
    ticking = false
    for key, s in pairs(pending) do
        pending[key] = nil
        if s then
            if not subs[key] then count = count + 1 end
            subs[key] = s
        end
    end
    if count == 0 then self:SetScript("OnUpdate", nil) end
end
function T.On(key, every, fn)
    local s = { every = every, left = 0, fn = fn }
    if ticking and not subs[key] then
        pending[key] = s
    else
        if not subs[key] then count = count + 1 end
        subs[key] = s
    end
    if not frame then frame = CreateFrame("Frame") end
    frame:SetScript("OnUpdate", OnUpdate)
end
function T.Off(key)
    if pending[key] then pending[key] = false end
    if not subs[key] then return end
    subs[key] = nil
    count = count - 1
    if count == 0 and frame and not ticking then frame:SetScript("OnUpdate", nil) end
end
function T.Has(key)
    return subs[key] ~= nil or (pending[key] and true or false)
end
