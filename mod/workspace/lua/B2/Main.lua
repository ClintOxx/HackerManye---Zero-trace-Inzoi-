-- ZeroTrace: runs a hack when a Zoi finishes one of the ZeroTrace menu options.
local ZeroTrace = require("ZeroTraceHacks")

-- B1 bound scripts only receive messages addressed to Zois of the player's household.
-- While Remote Drive has the player in another household's Zoi, B1 messages go to
-- the hacker (the household Zoi who started the link) instead.
local function remoteRoute(entityId)
    return ZeroTrace.remoteHackerId or entityId
end

local HACKS = {
    ZT_Phone_Skim = function(hackerId)
        ZeroTrace.skim(hackerId)
    end,
    ZT_Phone_WipeSelf = function(hackerId)
        ZeroTrace.wipe(hackerId, hackerId)
    end,
    ZT_Talk_Frame = function(hackerId, targetId)
        if ZeroTrace.isAdult(targetId) then
            ZeroTrace.frame(hackerId, targetId)
        end
    end,
    ZT_Talk_Messages = function(hackerId, targetId)
        if ZeroTrace.isAdult(targetId) then
            ZeroTrace.plantMessages(hackerId, targetId)
        end
    end,
    -- Business hacks (talk options on staff and customers of household businesses).
    ZT_Talk_GetFired = function(hackerId, targetId)
        ZeroTrace.staffHack(hackerId, targetId, "FireHouseholdBizEmployee", "Fire",
            "[ZERO TRACE] their boss got an anonymous tip. They're fired.")
    end,
    ZT_Talk_PayRaise = function(hackerId, targetId)
        ZeroTrace.staffHack(hackerId, targetId, "AdjustHouseholdBizSalaryLevel", "Up",
            "[ZERO TRACE] payroll edited. They just got a raise.")
    end,
    ZT_Talk_PayCut = function(hackerId, targetId)
        ZeroTrace.staffHack(hackerId, targetId, "AdjustHouseholdBizSalaryLevel", "Down",
            "[ZERO TRACE] payroll edited. Their pay was cut.")
    end,
    ZT_Talk_RuinVisit = function(hackerId)
        ZeroTrace.talkHack(hackerId, "[ZERO TRACE] their order got scrambled. Visit ruined.")
    end,
    -- Object hacks: the effect itself is a data script (FinishScriptIds); Lua logs the trace.
    ZT_Device_Overload = function(hackerId, targetId)
        ZeroTrace.objectHack(hackerId, "ZT_Device_Overload", targetId, "[ZERO TRACE] device overloaded.")
    end,
    ZT_Door_Bypass = function(hackerId, targetId)
        ZeroTrace.objectHack(hackerId, "ZT_Door_Bypass", targetId, "[ZERO TRACE] locks bypassed for 3 hours.")
    end,
    ZT_Door_LockDown = function(hackerId, targetId)
        ZeroTrace.lockDoor(hackerId, targetId)
    end,
    ZT_Biz_HackRegister = function(hackerId, targetId)
        ZeroTrace.objectHack(hackerId, "ZT_Biz_HackRegister", targetId, "[ZERO TRACE] register skimmed.")
    end,
    ZT_Car_Hijack = function(hackerId, targetId)
        ZeroTrace.objectHack(hackerId, "ZT_Car_Hijack", targetId, "[ZERO TRACE] car hijacked.")
    end,
    -- Remote Drive: finding the car and switching control happen on the game thread (B1).
    -- Used by the hacker it opens a link; used by the hijacked driver it closes it.
    ZT_Phone_RemoteDrive = function(userId)
        local to = remoteRoute(userId)
        if to == userId then
            ZeroTrace.remoteHackerId = userId
        end
        inzoi.message.send_to_client(to, "zt_remote", tostring(userId))
    end,
}

-- Interactions that mean "this Zoi is getting out of a car".
local EXIT_VEHICLE = {
    ExitVehicle = true,
    ExitVehicle_Player = true,
    ExitFromAutoDriveVehicle = true,
    ExitVehicleByDisaster = true,
}

-- The Zoi the player is controlling, or nil.
---@return number|nil
local function getPlayerZoi()
    local ok, _, data = inzoi.cli.execute("entity.get_possessed")
    return ok and tonumber(string.match(data or "", '"entity_id":(%d+)')) or nil
end

-- Remote Drive ends as soon as the hijacked driver starts getting out (the player's own
-- exit from the car menu can end as "canceled" when the car despawns, so don't wait for
-- "finished"). B1 checks whether it is the linked driver; repeats are ignored.
local function onStarted(payload)
    if ZeroTrace.remoteHackerId and EXIT_VEHICLE[tostring(payload.interaction_bag_id)] and payload.entity_id then
        inzoi.message.send_to_client(ZeroTrace.remoteHackerId, "zt_exit_vehicle", tostring(payload.entity_id))
    end
end

-- Hacks only count for the Zoi the player is controlling, never for NPCs
-- or household members acting on their own.
local function onFinished(payload)
    -- Any interaction finishing anywhere is a cheap moment to re-assert door locks.
    if next(ZeroTrace.lockedDoors) then
        pcall(ZeroTrace.enforceLocks)
    end
    local hack = HACKS[tostring(payload.interaction_bag_id)]
    if not hack then
        return
    end
    local hackerId = tonumber(payload.entity_id)
    if not hackerId or hackerId ~= getPlayerZoi() then
        return
    end
    ZeroTrace.playerId = hackerId
    local passed, err = pcall(hack, hackerId, tonumber(payload.target_entity_id))
    if not passed then
        print("[ZeroTrace] " .. tostring(err))
    end
end

-- Every in-game hour the player's trace cools down a little.
local function onHour()
    local doorsOk, doorsErr = pcall(ZeroTrace.tickDoors)
    if not doorsOk then
        print("[ZeroTrace] " .. tostring(doorsErr))
    end
    local playerId = getPlayerZoi()
    if not playerId then
        return
    end
    local passed, err = pcall(ZeroTrace.coolDown, playerId)
    if not passed then
        print("[ZeroTrace] " .. tostring(err))
    end
end

-- This file can be loaded more than once; keep a single subscription each.
if ZeroTrace.eventHandle then
    inzoi.event.off("interaction.finished", ZeroTrace.eventHandle)
end
if ZeroTrace.startHandle then
    inzoi.event.off("interaction.started", ZeroTrace.startHandle)
end
if ZeroTrace.hourHandle then
    inzoi.event.off("time.hour_changed", ZeroTrace.hourHandle)
end
ZeroTrace.eventHandle = inzoi.event.on("interaction.finished", onFinished)
ZeroTrace.startHandle = inzoi.event.on("interaction.started", onStarted)
ZeroTrace.hourHandle = inzoi.event.on("time.hour_changed", onHour)
