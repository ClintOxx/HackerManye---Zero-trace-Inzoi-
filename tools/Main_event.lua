-- ZeroTrace: runs a hack when a Zoi finishes one of the ZeroTrace menu options.
local ZeroTrace = require("ZeroTraceHacks")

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
}

local function onFinished(payload)
    local hack = HACKS[tostring(payload.interaction_bag_id)]
    if not hack then
        return
    end
    local passed, err = pcall(hack, tonumber(payload.entity_id), tonumber(payload.target_entity_id))
    if not passed then
        print("[ZeroTrace] " .. tostring(err))
    end
end

-- This file can be loaded more than once; keep a single subscription.
if ZeroTrace.eventHandle then
    inzoi.event.off("interaction.finished", ZeroTrace.eventHandle)
end
ZeroTrace.eventHandle = inzoi.event.on("interaction.finished", onFinished)
