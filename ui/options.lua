local ADDON, ns = ...
local O = {}
ns.Options = O
function O.Register()
    local db = ns.db
    local keys = {
        { id = "board", label = "KEY_BOARD", run = function() ns.Tab.Toggle() end },
        { id = "window", label = "KEY_WINDOW", run = function() ns.BoardView.Toggle() end },
    }
    if ns.GROUND_ON then
        keys[#keys + 1] = { id = "ground", label = "KEY_GROUND", run = function() ns.GroundView.Toggle() end }
        keys[#keys + 1] = { id = "topview", label = "KEY_TOPVIEW", run = function() ns.GroundView.TopView() end }
    end
    O.panel, O.keys = ns.SysOpts.Register({
        name = "ManaCode Tactics",
        T = ns.T,
        version = function() return GetAddOnMetadata(ADDON, "Version") end,
        verKey = "VERSION",
        frame = "ManaCodeTacticsOptions",
        items = {
            {
                kind = "button", label = "OPT_OPEN", close = true,
                run = function() ns.Tab.Open() end,
            },
            {
                kind = "check", label = "OPT_MINI", tip = "OPT_MINI_TIP", default = true,
                get = function() return db.mini.show end,
                set = function(v)
                    db.mini.show = v and true or false
                    ns.MiniButton.Apply()
                end,
            },
        },
        keys = {
            header = "MANACODETACTICS",
            global = "ManaCodeTacticsKey",
            list = keys,
        },
    })
end
