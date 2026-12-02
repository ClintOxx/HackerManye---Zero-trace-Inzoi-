-- ZeroTrace B2 (sim thread), bound to Zois.
-- B1 tells us when a Remote Drive link is up, so the hack is logged as a crime here
-- (crime records are sim-thread only).

local ZeroTrace = require("ZeroTraceHacks")

local M = {}

function M.on_lua_message(self, owner, msgType, content)
    if tostring(msgType) ~= "zt_remote_ok" then
        return
    end
    local hacker, driverId, carName = string.match(tostring(content or ""), "^(%d+)|(%d+)|(.*)$")
    local hackerId = tonumber(hacker)
    if not hackerId then
        return
    end
    ZeroTrace.playerId = hackerId
    ZeroTrace.objectHack(hackerId, "ZT_Phone_RemoteDrive", tonumber(driverId) or hackerId,
        "[ZERO TRACE] you're driving their " .. (carName or "car") .. ". Get out or use Remote Drive again to disconnect.")
end

return M
