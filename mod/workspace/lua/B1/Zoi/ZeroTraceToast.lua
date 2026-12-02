-- ZeroTrace B1 (game thread), bound to Zois.
-- The hack logic runs in B2 and addresses player-facing text to the hacker's entity;
-- toast.show only works on the game thread, so it is shown from here.
-- Remote Drive also lives here: the vehicle scan/info commands are game-thread only.
-- No on_tick: delayed toasts are counted down by B1/Main.lua (ZeroTraceDelayed).

local Delayed = require("ZeroTraceDelayed")

local M = {}

-- One remote link at a time, shared by every Zoi this script is bound to.
local link = {
    hackerId = nil,   -- the Zoi who hacked (control goes back to them)
    driverId = nil,   -- the Zoi whose car the player is driving
}

local SEARCH_RADIUS = 100   -- metres
-- Leaving the driving view clears toasts shown during the switch, so the
-- "link closed" toast waits until the exit animation is over.
local SWITCH_BACK_DELAY = 4 -- seconds

local toast = Delayed.show

-- Switch the player to another Zoi (works across households).
local function possess(entityId)
    local ok = inzoi.cli.execute("entity.possess entity_id=" .. entityId)
    if not ok then
        ok = inzoi.cli.execute("character.possess character_id=" .. entityId)
    end
    return ok
end

-- Nearest car within range that a real Zoi (not the hacker) is driving.
-- Traffic cars have no real driver, so they are skipped.
---@return number|nil driverId
---@return string|nil carName
local function findDriver(hackerId)
    local ok, _, data = inzoi.cli.execute("entity.scan_vehicles radius=" .. SEARCH_RADIUS
        .. " limit=40 ref=pawn sort=distance")
    if not ok then
        return nil
    end
    for vehicleId in string.gmatch(data or "", '"entity_id":(%d+)') do
        local found, _, info = inzoi.cli.execute("entity.get_vehicle_info entity_id=" .. vehicleId)
        local driverId = found and tonumber(string.match(info or "", '"driver_id":(%d+)'))
        if driverId and driverId ~= hackerId then
            return driverId, string.match(info or "", '"display_name":"([^"]*)"')
        end
    end
    return nil
end

local function disconnect(text)
    local hackerId = link.hackerId
    link.hackerId, link.driverId = nil, nil
    if hackerId then
        possess(hackerId)
    end
    Delayed.later(text, SWITCH_BACK_DELAY)
end

-- Remote Drive was used by `userId` (the Zoi the player controls).
local function remoteDrive(userId)
    if link.driverId and userId == link.driverId then
        disconnect("[ZERO TRACE] remote link closed.")
        return
    end
    local driverId, carName = findDriver(userId)
    if not driverId then
        toast("[ZERO TRACE] no one is driving nearby. Wait for a Zoi to drive past.")
        return
    end
    if not possess(driverId) then
        toast("[ZERO TRACE] couldn't break into that car.")
        return
    end
    link.hackerId, link.driverId = userId, driverId
    -- B2 logs the crime and shows the trace.
    inzoi.message.send_to_sim(userId, "zt_remote_ok",
        tostring(userId) .. "|" .. tostring(driverId) .. "|" .. tostring(carName or "car"))
end

function M.on_lua_message(self, owner, msgType, content)
    local kind = tostring(msgType)
    if kind == "zt_toast" then
        toast(content)
    elseif kind == "zt_remote" then
        local userId = tonumber(content)
        if userId then
            remoteDrive(userId)
        end
    elseif kind == "zt_exit_vehicle" then
        -- The hijacked driver got out: hand control back to the hacker.
        if link.driverId and tonumber(content) == link.driverId then
            disconnect("[ZERO TRACE] they left the car. Remote link closed.")
        end
    end
end

return M
