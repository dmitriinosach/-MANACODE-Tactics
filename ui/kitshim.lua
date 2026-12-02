local _, ns = ...
ns.KitPrefix = "ManaCodeTactics"
local db = { settings = {} }
function ns.GetDB()
    return db
end
local ready = {}
local fired = false
function ns.OnReady(fn)
    if fired then
        fn()
    else
        ready[#ready + 1] = fn
    end
end
function ns.KitReady()
    local rh = ManaCodeRaidHelperDB
    local s = type(rh) == "table" and type(rh.settings) == "table" and rh.settings or nil
    if s then
        db.settings.theme = type(s.theme) == "string" and s.theme or nil
        db.settings.fontDelta = tonumber(s.fontDelta)
        db.settings.fontFace = type(s.fontFace) == "string" and s.fontFace or nil
    end
    fired = true
    for i = 1, #ready do ready[i]() end
    ready = {}
end
ns.Prof = ns.Prof or { on = false }
ns.Prof.Wrap = ns.Prof.Wrap or function(_, fn) return fn end
ns.Prof.Add = ns.Prof.Add or function() end
function ns.RowClick() end
