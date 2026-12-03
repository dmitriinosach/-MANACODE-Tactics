local ADDON, ns = ...
local FORMAT = 3
local N_SKIP = 64
if ns.GROUND_ON == nil then ns.GROUND_ON = true end
local BOARD_TOOLS = { curve = true, line = true, circle = true, arrow = true, mark = true }
local function Defaults(db)
    if type(db) ~= "table" then db = {} end
    local was = tonumber(db.format) or FORMAT
    db.format = FORMAT
    if type(db.boards) ~= "table" then db.boards = {} end
    if was < 3 then
        local old = {}
        for key in pairs(db.boards) do
            if type(key) == "string" and key:sub(1, 2) == "R:" then old[#old + 1] = key end
        end
        for _, key in ipairs(old) do
            local b = db.boards[key]
            db.boards[key] = nil
            if type(b) == "table" then
                local mine = "M:" .. key:sub(3)
                local into = type(db.boards[mine]) == "table" and db.boards[mine] or { strokes = {} }
                into.strokes = into.strokes or {}
                into.marks = into.marks or {}
                for _, st in ipairs(b.strokes or {}) do into.strokes[#into.strokes + 1] = st end
                for _, mk in ipairs(b.marks or {}) do into.marks[#into.marks + 1] = mk end
                db.boards[mine] = into
            end
        end
    end
    db.n = tonumber(db.n) or 0
    if not BOARD_TOOLS[db.tool or ""] then db.tool = "curve" end
    db.width = tonumber(db.width)
    if not db.width or db.width < 1 or db.width > ns.Wire.WIDTHS then db.width = ns.Wire.WIDTH end
    if not ns.stampDefs[db.stamp or ""] then db.stamp = "target" end
    if not ns.THEME.ink[db.color or 0] then db.color = 1 end
    if type(db.win) ~= "table" then db.win = {} end
    if type(db.mini) ~= "table" then db.mini = {} end
    if db.mini.show == nil then db.mini.show = true end
    db.mini.angle = tonumber(db.mini.angle) or 245
    if type(db.ground) ~= "table" then db.ground = {} end
    local g = db.ground
    if was < 2 then g.height = nil end
    g.on = false
    g.dist = tonumber(g.dist) or 15
    g.pitch = tonumber(g.pitch) or 25
    g.fov, g.viewDist = nil, nil
    g.height = tonumber(g.height) or 1.6
    g.top = nil
    g.zoom = tonumber(g.zoom)
    g.follow = g.follow == true or nil
    g.flip = tonumber(g.flip)
    g.grid = g.grid == true
    if type(db.pen) ~= "table" then db.pen = {} end
    if not BOARD_TOOLS[db.pen.tool or ""] then db.pen.tool = "curve" end
    if not ns.THEME.ink[db.pen.color or 0] then db.pen.color = 1 end
    if not ns.stampDefs[db.pen.stamp or ""] then db.pen.stamp = "target" end
    if type(db.scale) ~= "table" then db.scale = {} end
    for k, v in pairs(db.scale) do
        if type(k) ~= "string" or type(v) ~= "number" or v <= 0 then db.scale[k] = nil end
    end
    if type(db.places) ~= "table" then db.places = {} end
    if type(db.places.open) ~= "table" then db.places.open = { ICC = true } end
    db.view3d = db.view3d == true
    local phaseOk = false
    for _, k in ipairs(ns.Scene3D.PHASES) do if db.phase == k then phaseOk = true end end
    if not phaseOk then db.phase = "p1" end
    return db
end
ns.Defaults = Defaults
local ev = CreateFrame("Frame")
local function Solo()
    ns.db.all = nil
    ns.Board.DropOthers(UnitName("player"))
end
local function OnChange(key, what, a, b)
    if what == "ping" then
        ns.BoardView.OnAddonPing(key, a, b)
        return
    end
    if what == "view" then
        ns.BoardView.OnLeadView(key, a and a.pts, a and a.half, a and a.id)
        return
    end
    ns.BoardView.OnChange(key)
    ns.ReplayPen.OnChange(key)
    if what == "rights" then ns.BoardView.PaintBar() end
end
local function OnEvent(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        ManaCodeTacticsDB = Defaults(ManaCodeTacticsDB)
        ns.db = ManaCodeTacticsDB
        ns.KitReady()
        ns.Board.Bind(ns.db.boards, (ns.db.n + N_SKIP) % 4095)
        ns.Where.Bind(ns.db.scale)
        ns.BoardView.Bind(ns.db)
        ns.Places.Bind(ns.db.places.open)
        ns.Scene3D.Bind(ns.db)
        ns.MiniButton.Bind(ns.db.mini)
        ns.Net.onChange = OnChange
        ns.Options.Register()
    elseif event == "PLAYER_LOGIN" then
        if ns.GROUND_ON then
            ns.GroundView.Bind(ns.db.ground)
            ns.GroundView.Hook()
        end
        ns.MiniButton.Apply()
        ns.ReplayPen.Attach()
        ns.Tab.Attach()
    elseif event == "PLAYER_LOGOUT" then
        ns.db.n = ns.Board.LastN()
        if ns.GROUND_ON then ns.GroundView.SetOn(false) end
    elseif event == "CHAT_MSG_ADDON" then
        local prefix, msg, channel, sender = ...
        ns.Net.OnAddon(prefix, msg, channel, sender)
    elseif event == "MINIMAP_PING" then
        if ns.BoardView.IsShown() then ns.BoardView.OnMinimapPing(...) end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS"
        or event == "ZONE_CHANGED_NEW_AREA" then
        ns.Where.ForgetIndoors()
        if ns.GROUND_ON then ns.GroundView.OnZone() end
        if event == "PLAYER_ENTERING_WORLD" then
            local first = ns.inGroup == nil
            ns.inGroup = ns.Rights.Group() ~= "solo"
            if ns.inGroup then
                ns.Where.Refresh()
                ns.Net.Restore()
                ns.Net.Query(ns.Where.Key())
            elseif first then
                Solo()
            end
        end
        ns.BoardView.Refresh()
    elseif event == "RAID_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" then
        local was = ns.inGroup
        ns.inGroup = ns.Rights.Group() ~= "solo"
        if ns.Rights.Group() ~= "raid" then ns.Rights.all = false end
        if ns.inGroup and not was then
            ns.Where.Refresh()
            ns.Net.Query(ns.Where.Key())
            ns.BoardView.Refresh()
        elseif was and not ns.inGroup then
            Solo()
            ns.BoardView.Refresh()
        else
            ns.BoardView.OnRoster()
        end
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        ns.BoardView.SyncKeys(event == "PLAYER_REGEN_DISABLED")
    end
end
ev:SetScript("OnEvent", OnEvent)
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LOGOUT", "CHAT_MSG_ADDON", "MINIMAP_PING",
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
    "RAID_ROSTER_UPDATE", "PARTY_MEMBERS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    ev:RegisterEvent(e)
end
