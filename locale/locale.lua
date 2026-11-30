local _, ns = ...
function ns.T(key)
    local loc = GetLocale()
    if loc == "enGB" then loc = "enUS" elseif loc == "esMX" then loc = "esES" end
    local t = ns.L[loc] or ns.L.enUS
    return t[key] or ns.L.enUS[key] or ("[" .. key .. "]")
end
