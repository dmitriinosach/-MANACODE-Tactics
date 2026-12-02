local _, ns = ...
local Tab = {}
ns.Tab = Tab
local KEY = "tactics"
local api
local stub
local function Api()
    local a = ManaCodeRaidHelperShell
    if type(a) ~= "table" or (tonumber(a.VERSION) or 0) < 1 or type(a.Page) ~= "function" then return nil end
    return a
end
local function Theme()
    local rh = ManaCodeRaidHelperDB
    local s = type(rh) == "table" and type(rh.settings) == "table" and rh.settings or nil
    if not s then return end
    local Kit = ns.Kit
    if type(s.theme) == "string" and s.theme ~= Kit.Key() then Kit.SetTheme(s.theme) end
    local fd = tonumber(s.fontDelta)
    if fd and Kit.SetFontDelta then Kit.SetFontDelta(fd) end
end
local function PaintStub(host)
    if not stub then return end
    if host == "tab" then stub:Hide() else stub:Show() end
end
local function Build(page)
    local Kit = ns.Kit
    stub = CreateFrame("Frame", nil, page)
    stub:SetAllPoints(page)
    local text = Kit.Str(stub, "GameFontHighlight")
    text:SetPoint("BOTTOM", stub, "CENTER", 0, 8)
    text:SetText(ns.T("TAB_AWAY"))
    Kit.Text(text, "text.secondary")
    local back = Kit.Button(stub, nil)
    back:SetText(ns.T("TAB_BACK"))
    back:SetWidth(ns.UI.TextWidth(back))
    back:SetPoint("TOP", stub, "CENTER", 0, -4)
    ns.UI.Tip(back, ns.T("TAB_BACK"), { { key = ns.T("KEY_LMB"), text = ns.T("ACT_TAB_BACK") } })
    back.onClick = function() ns.BoardView.ShowInTab(page) end
    stub:Hide()
end
function Tab.Attach()
    local a = Api()
    if not a then return end
    a.Page(KEY, {
        label = function() return ns.T("TITLE") end,
        build = Build,
        show = function(page)
            ns.BoardView.ShowInTab(page)
            PaintStub(ns.BoardView.Host())
        end,
        hide = function() ns.BoardView.HideTab() end,
        size = function(_, w, h) ns.BoardView.TabSize(w, h) end,
        theme = Theme,
    })
    if a.Has and a.Has(KEY) then
        api = a
        ns.BoardView.onHost = PaintStub
    end
end
function Tab.On()
    return api ~= nil
end
function Tab.Toggle()
    if api then api.Toggle(KEY) else ns.BoardView.Toggle() end
end
function Tab.Close()
    if api and api.IsOpen(KEY) then api.Toggle(KEY) end
    local win = ns.BoardView.Frame()
    if win and win:IsShown() then win:Hide() end
end
function Tab.Open()
    if api then
        if not api.IsOpen(KEY) then api.Open(KEY) end
    elseif not ns.BoardView.IsShown() then
        ns.BoardView.Toggle()
    end
end
