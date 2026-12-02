-- ZeroTrace B1: the latest hacker state sent by B2 ("zt_state" message, a JSON string).
-- Filled by B1/Zoi/ZeroTraceToast.lua; read by the phone app (Tier 2).
-- Ask for a fresh copy with State.request(hackerId); the reply arrives a moment later.

local State = {
    json = nil,       -- last JSON string (see HANDOFF "Tier 2 bridge" for the fields)
    entityId = nil,   -- the Zoi it belongs to
    onUpdate = nil,   -- optional callback(json, entityId), set by the UI
}

function State.set(entityId, json)
    State.entityId, State.json = entityId, json
    if State.onUpdate then
        local ok, err = pcall(State.onUpdate, json, entityId)
        if not ok then
            print("[ZeroTrace] state callback: " .. tostring(err))
        end
    end
end

function State.request(hackerId)
    inzoi.message.send_to_sim(hackerId, "zt_state_req", tostring(hackerId))
end

-- action = "accept" | "abandon"
function State.contract(hackerId, action)
    inzoi.message.send_to_sim(hackerId, "zt_contract", action .. "|" .. tostring(hackerId))
end

return State
