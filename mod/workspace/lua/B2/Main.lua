-- HackerManye: Zero Trace — runs a hack when the player's Zoi finishes one of the menu options.
local ZeroTrace = require("ZeroTraceHacks")
local Rank = require("ZeroTraceRank")
local Contracts = require("ZeroTraceContracts")
local Stealth = require("ZeroTraceStealth")

-- B1 bound scripts only receive messages addressed to Zois of the player's household.
-- While Remote Drive has the player in another household's Zoi, B1 messages go to
-- the hacker (the household Zoi who started the link) instead.
local function remoteRoute(entityId)
    return ZeroTrace.remoteHackerId or entityId
end

-- Each hack returns true when it worked; afterHack then adds heat, XP and contract progress.
local HACKS = {
    ZT_Phone_Skim = function(hackerId)
        return ZeroTrace.skim(hackerId)
    end,
    ZT_Phone_WipeSelf = function(hackerId)
        return ZeroTrace.wipe(hackerId, hackerId)
    end,
    ZT_Talk_Frame = function(hackerId, targetId)
        return ZeroTrace.isAdult(targetId) and ZeroTrace.frame(hackerId, targetId)
    end,
    ZT_Talk_Messages = function(hackerId, targetId)
        return ZeroTrace.isAdult(targetId) and ZeroTrace.plantMessages(hackerId, targetId)
    end,
    ZT_Talk_Blackmail = function(hackerId, targetId)
        return ZeroTrace.isAdult(targetId) and ZeroTrace.blackmail(hackerId, targetId)
    end,
    ZT_Talk_Cheating = function(hackerId, targetId)
        return ZeroTrace.isAdult(targetId) and ZeroTrace.frameCheating(hackerId, targetId)
    end,
    ZT_Talk_Smear = function(hackerId, targetId)
        return ZeroTrace.isAdult(targetId) and ZeroTrace.smear(hackerId, targetId)
    end,
    ZT_Talk_Boost = function(hackerId, targetId)
        return ZeroTrace.isAdult(targetId) and ZeroTrace.boost(hackerId, targetId)
    end,
    ZT_Phone_TipOff = function(hackerId)
        return ZeroTrace.tipOff(hackerId)
    end,
    ZT_Phone_Grades = function(hackerId)
        return ZeroTrace.grades(hackerId)
    end,
    ZT_Phone_Court = function(hackerId)
        return ZeroTrace.court(hackerId)
    end,
    ZT_Cam_Feed = function(hackerId, targetId)
        return ZeroTrace.cameraFeed(hackerId, targetId)
    end,
    -- Business hacks (talk options on staff and customers of household businesses).
    ZT_Talk_GetFired = function(hackerId, targetId)
        return ZeroTrace.staffHack(hackerId, targetId, "FireHouseholdBizEmployee", "Fire",
            "[ZERO TRACE] their boss got an anonymous tip. They're fired.")
    end,
    ZT_Talk_PayRaise = function(hackerId, targetId)
        return ZeroTrace.staffHack(hackerId, targetId, "AdjustHouseholdBizSalaryLevel", "Up",
            "[ZERO TRACE] payroll edited. They just got a raise.")
    end,
    ZT_Talk_PayCut = function(hackerId, targetId)
        return ZeroTrace.staffHack(hackerId, targetId, "AdjustHouseholdBizSalaryLevel", "Down",
            "[ZERO TRACE] payroll edited. Their pay was cut.")
    end,
    ZT_Talk_RuinVisit = function(hackerId)
        return ZeroTrace.talkHack(hackerId, "[ZERO TRACE] their order got scrambled. Visit ruined.")
    end,
    -- Object hacks: the effect itself is a data script (FinishScriptIds); Lua logs the trace.
    ZT_Device_Overload = function(hackerId, targetId)
        Stealth.triggerDistraction(hackerId)
        return ZeroTrace.objectHack(hackerId, "ZT_Device_Overload", targetId,
            "[ZERO TRACE] device overloaded — nearby Zois distracted! Awareness lowered.")
    end,
    ZT_Door_Bypass = function(hackerId, targetId)
        return ZeroTrace.objectHack(hackerId, "ZT_Door_Bypass", targetId, "[ZERO TRACE] locks bypassed for 3 hours.")
    end,
    ZT_Door_LockDown = function(hackerId, targetId)
        return ZeroTrace.lockDoor(hackerId, targetId)
    end,
    ZT_Biz_HackRegister = function(hackerId, targetId)
        return ZeroTrace.hackRegister(hackerId, targetId)
    end,
    ZT_Car_Hijack = function(hackerId, targetId)
        return ZeroTrace.objectHack(hackerId, "ZT_Car_Hijack", targetId, "[ZERO TRACE] car hijacked.")
    end,
    -- Remote Drive: finding the car and switching control happen on the game thread (B1).
    -- Used by the hacker it opens a link; used by the hijacked driver it closes it.
    -- Progress is counted when B1 confirms the link (B2/Zoi/ZeroTraceRemote.lua).
    ZT_Phone_RemoteDrive = function(userId)
        local to = remoteRoute(userId)
        if to == userId then
            ZeroTrace.remoteHackerId = userId
        end
        inzoi.message.send_to_client(to, "zt_remote", tostring(userId))
        return nil
    end,
    -- Dark Net contracts: offer a job, show progress, or drop it (second check within the hour).
    ZT_Phone_Contracts = function(hackerId)
        ZeroTrace.notify(Contracts.check(hackerId) .. "  [" .. Rank.summary(hackerId) .. "]")
        return nil
    end,
}

-- Big hacks get the hacker's "mainframe" line when they start.
local BIG_HACKS = {
    ZT_Phone_RemoteDrive = true, ZT_Car_Hijack = true, ZT_Phone_WipeSelf = true, ZT_Talk_Frame = true,
    ZT_Talk_GetFired = true, ZT_Biz_HackRegister = true, ZT_Talk_Blackmail = true, ZT_Phone_Court = true,
    ZT_Phone_TipOff = true, ZT_Phone_Grades = true, ZT_Cam_Feed = true, ZT_Phone_Skim = true,
}
local MAINFRAME_LINES = {
    "I'm hacking into the mainframe...",
    "I'm hacking into the mainframe...",
    "I'm hacking into the mainframe...",
    "Bypassing the firewall...",
    "Rerouting through seven proxies...",
    "Enhance... I'm in.",
}

-- What the phone app's mini-game says it is breaking into.
local MINIGAME_LABELS = {
    ZT_Phone_RemoteDrive = "DRIVE-BY-WIRE", ZT_Car_Hijack = "CAR IMMOBILIZER", ZT_Phone_WipeSelf = "POLICE DATABASE",
    ZT_Talk_Frame = "EVIDENCE LOCKER", ZT_Talk_GetFired = "HR SERVER", ZT_Biz_HackRegister = "POS TERMINAL",
    ZT_Talk_Blackmail = "PRIVATE CLOUD", ZT_Phone_Court = "COURT RECORDS", ZT_Phone_TipOff = "DISPATCH LINE",
    ZT_Phone_Grades = "SCHOOL SERVER", ZT_Cam_Feed = "CCTV NODE", ZT_Phone_Skim = "BANK GATEWAY",
}

-- Interactions that mean "this Zoi is getting out of a car".
local EXIT_VEHICLE = {
    ExitVehicle = true,
    ExitVehicle_Player = true,
    ExitFromAutoDriveVehicle = true,
    ExitVehicleByDisaster = true,
}

-- Vanilla police arrests.
local ARRESTS = { Self_Police_Arrest = true, Police_Arrest_After = true }

-- The Zoi the player is controlling, or nil.
---@return number|nil
local function getPlayerZoi()
    local ok, _, data = inzoi.cli.execute("entity.get_possessed")
    return ok and tonumber(string.match(data or "", '"entity_id":(%d+)')) or nil
end

-- A hacker with a hacking record got arrested: lose a rank and some cred (once per hour).
local function checkArrest(entityId)
    local rec = entityId and Rank.byZoi[entityId]
    if not rec or rec.arrestClock == Rank.clock then
        return
    end
    if not rec.reported and ZeroTrace.getTrace(entityId) < 100 then
        return
    end
    local rank, credLost = Rank.arrested(entityId)
    rec.arrestClock = Rank.clock
    ZeroTrace.notifyTo(entityId, "[ZERO TRACE] BUSTED. Your rep took a hit: rank down to " .. rank
        .. " " .. Rank.title(rank) .. ", -" .. credLost .. " cred. Any running job is lost.")
end

local function onStarted(payload)
    local bagId = tostring(payload.interaction_bag_id)
    local actorId = tonumber(payload.entity_id)
    if ZeroTrace.remoteHackerId and EXIT_VEHICLE[bagId] and actorId then
        inzoi.message.send_to_client(ZeroTrace.remoteHackerId, "zt_exit_vehicle", tostring(actorId))
    end
    if ARRESTS[bagId] then
        local targetId = tonumber(payload.target_entity_id)
        local playerZoi = getPlayerZoi()
        local victimId = (actorId == playerZoi and actorId) or (targetId == playerZoi and targetId) or nil
        if victimId then
            local rec = Rank.record(victimId)
            local evaded, chance = Stealth.tryEvadePolice(victimId, rec.rank)
            if evaded then
                ZeroTrace.notify("[ZERO TRACE] Police searched the area but lost your trail! (Evade " .. chance .. "%)")
                return
            end
        end
        checkArrest(actorId)
        checkArrest(targetId)
        return
    end
    if BIG_HACKS[bagId] and actorId and actorId == getPlayerZoi() then
        local line = MAINFRAME_LINES[math.random(#MAINFRAME_LINES)]
        if (bagId == "ZT_Phone_WipeSelf" or bagId == "ZT_Phone_Court") and ZeroTrace.getTrace(actorId) >= 75 then
            line = "PANIC WIPE! Shredding logs before trace locks!"
        end
        inzoi.message.send_to_client(remoteRoute(actorId), "zt_bubble", actorId .. "|" .. line)
        -- Government hacks check the distance to government lots; B1 knows the map's lots.
        if ZeroTrace.GOVERNMENT[bagId] then
            inzoi.message.send_to_client(remoteRoute(actorId), "zt_govsites_req", tostring(actorId))
        end
    end
end

-- Rank gate and government checks. Returns false (and tells the player) when the hack is refused.
local function allowed(hackerId, bagId)
    local need = ZeroTrace.REQUIRED_RANK[bagId]
    local rec = Rank.record(hackerId)
    if need and rec.rank < need then
        ZeroTrace.refundTalk(hackerId, bagId)
        ZeroTrace.notify("[ZERO TRACE] locked: needs rank " .. need .. " (" .. Rank.title(need)
            .. "). You are rank " .. rec.rank .. ". Do clean hacks and Dark Net jobs to level up.")
        return false
    end
    if ZeroTrace.GOVERNMENT[bagId] and not ZeroTrace.atGovSite(hackerId) then
        ZeroTrace.refundTalk(hackerId, bagId)
        ZeroTrace.notify("[ZERO TRACE] government servers are firewalled. Get close to a police station, "
            .. "court or city hall to reach them.")
        return false
    end
    return true
end

-- Hacks only count for the Zoi the player is controlling, never for NPCs
-- or household members acting on their own.
local function onFinished(payload)
    -- Any interaction finishing anywhere is a cheap moment to re-assert door locks.
    if next(ZeroTrace.lockedDoors) then
        pcall(ZeroTrace.enforceLocks)
    end
    local bagId = tostring(payload.interaction_bag_id)
    local hack = HACKS[bagId]
    if not hack then
        return
    end
    local hackerId = tonumber(payload.entity_id)
    if not hackerId or hackerId ~= getPlayerZoi() then
        return
    end
    ZeroTrace.playerId = remoteRoute(hackerId)
    ZeroTrace.pending = nil
    local targetId = tonumber(payload.target_entity_id)
    local passed, result = pcall(function()
        if not allowed(hackerId, bagId) then
            return false
        end
        if ZeroTrace.GOVERNMENT[bagId] and math.random() < Rank.govFailChance(hackerId) then
            ZeroTrace.govFail(hackerId, bagId, targetId)
            return false
        end
        return hack(hackerId, targetId)
    end)
    if not passed then
        print("[ZeroTrace] " .. tostring(result))
        return
    end
    if result then
        local ok, err = pcall(ZeroTrace.afterHack, hackerId, bagId, targetId)
        if not ok then
            print("[ZeroTrace] " .. tostring(err))
        end
        -- Big hacks then offer the HackerManye app's timed code-match mini-game. It starts only
        -- after the hack ends: opening the phone during a phone hack cancels the hack.
        if BIG_HACKS[bagId] and ZeroTrace.getTrace(hackerId) < 100 then
            local mgOk, mgErr = pcall(ZeroTrace.startMinigame, hackerId, bagId, MINIGAME_LABELS[bagId])
            if not mgOk then
                print("[ZeroTrace] minigame: " .. tostring(mgErr))
            end
        end
    end
end

-- A talk can play to the end and still be reported as canceled with reason TalkFinish
-- (e.g. the partner's follow-up got interrupted). The game then logs no crime, so do it
-- here and run the hack as if it had finished.
local function onCanceled(payload)
    local bagId = tostring(payload.interaction_bag_id)
    if not ZeroTrace.TALK[bagId] or tostring(payload.reason) ~= "TalkFinish" then
        return
    end
    local hackerId = tonumber(payload.entity_id)
    if not hackerId or hackerId ~= getPlayerZoi() then
        return
    end
    pcall(ZeroTrace.commitCrime, hackerId, bagId, tonumber(payload.target_entity_id))
    onFinished(payload)
end

-- Every in-game hour: trace cools, heat fades, doors and contracts tick.
local function onHour()
    local doorsOk, doorsErr = pcall(ZeroTrace.tickDoors)
    if not doorsOk then
        print("[ZeroTrace] " .. tostring(doorsErr))
    end
    Rank.tick()
    local expiredOk, expired = pcall(Contracts.tick)
    if expiredOk then
        for _, hackerId in ipairs(expired) do
            ZeroTrace.notifyTo(hackerId, "[ZERO TRACE] your Dark Net job expired. The client is not happy (-3 cred).")
        end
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
if ZeroTrace.cancelHandle then
    inzoi.event.off("interaction.canceled", ZeroTrace.cancelHandle)
end
ZeroTrace.eventHandle = inzoi.event.on("interaction.finished", onFinished)
ZeroTrace.startHandle = inzoi.event.on("interaction.started", onStarted)
ZeroTrace.hourHandle = inzoi.event.on("time.hour_changed", onHour)
ZeroTrace.cancelHandle = inzoi.event.on("interaction.canceled", onCanceled)

local M = {}
function M.on_begin(self)
    print("[ZeroTrace] B2 ready")
end
return M
