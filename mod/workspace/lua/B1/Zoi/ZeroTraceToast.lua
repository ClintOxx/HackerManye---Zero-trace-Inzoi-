-- ZeroTrace B1 (game thread), bound to Zois.
-- The hack logic runs in B2 and addresses player-facing text to the hacker's entity;
-- toast.show only works on the game thread, so it is shown from here.
-- Remote Drive also lives here: the vehicle scan/info commands are game-thread only.
-- No on_tick: delayed toasts are counted down by B1/Main.lua (ZeroTraceDelayed).

local Delayed = require("ZeroTraceDelayed")
local State = require("ZeroTraceState")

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

-- "I'm hacking into the mainframe..." above the hacker's head ("<entityId>|<line>").
local function bubble(content)
    local id, line = string.match(tostring(content or ""), "^(%d+)|(.*)$")
    if not id then
        return
    end
    line = string.gsub(line, '"', "'")
    local ok = inzoi.cli.execute('entity.show_speech_bubble entity_id=' .. id .. ' text="' .. line .. '" duration=5')
    if not ok then
        toast("[ZERO TRACE] " .. line)
    end
end

-- Readable name of an interaction (vanilla string table key convention).
local function activityName(bagId)
    if not bagId or bagId == "" or bagId == "None" then
        return "idle"
    end
    local key = "InteractionBag_DisplayInfo_" .. bagId .. "_DisplayTextId"
    local ok, _, data = inzoi.cli.execute("l10n.get key=" .. key)
    local text = ok and string.match(data or "", '":"([^"]*)"')
    if not text or text == "" or string.find(text, "MISSING", 1, true) then
        text = string.gsub(string.gsub(bagId, "^%a+_", ""), "_", " ")
    end
    return string.lower(text)
end

-- Camera Feed: "Name=BagId;Name=BagId" from B2, shown after the hack's own toast.
local function cameraFeed(content)
    local parts = {}
    for name, bagId in string.gmatch(tostring(content or ""), "([^=;]+)=([^;]*)") do
        parts[#parts + 1] = name .. ": " .. activityName(bagId)
    end
    local text = #parts > 0 and table.concat(parts, ", ") or "nobody in view."
    Delayed.later("[ZERO TRACE] CAM FEED - " .. text, 6.5)
end

-- Parked Car phone-trigger fallback (B1 has vehicle_info & EnterVehicle_Driver).
-- Attempts to queue EnterVehicle_Driver on the parked car; if the engine rejects it
-- (e.g. ambient city car), falls back to an ECU / keyfob clone hack so the phone
-- trigger always delivers a crisp hacking result.
local function hijackParkedCar(hackerId, carId)
    local okInfo, _, info = inzoi.cli.execute("entity.get_vehicle_info entity_id=" .. carId)
    local driverId = okInfo and tonumber(string.match(info or "", '"driver_id":(%d+)'))
    if driverId and driverId > 0 then
        toast("[ZERO TRACE] that car has a driver — use Remote Drive instead.")
        return
    end
    local carName = (okInfo and string.match(info or "", '"display_name":"([^"]*)"')) or "parked car"
    local entered = inzoi.cli.execute("interaction.execute entity_id=" .. hackerId
        .. " interaction_bag_id=EnterVehicle_Driver target_entity_id=" .. carId .. " insert_front=true")
    local mode = entered and "drive" or "ecu"
    if not entered then
        -- Play the phone-check hack animation on self so the Zoi visually hacks the keyfob.
        inzoi.cli.execute("interaction.execute entity_id=" .. hackerId
            .. " interaction_bag_id=Self_SmartPhone_Check target_entity_id=" .. hackerId .. " insert_front=true")
    end
    inzoi.message.send_to_sim(hackerId, "zt_hijack_car_ok",
        tostring(hackerId) .. "|" .. tostring(carId) .. "|" .. mode .. "|" .. tostring(carName))
end

-- Cyberpunk Ping pulse VFX/feedback on the hacker Zoi.
local function pingFx(content)
    local id, countStr = string.match(tostring(content or ""), "^(%d+)|(%d*)$")
    if not id then
        return
    end
    local count = tonumber(countStr) or 0
    local line = count > 0
        and ("// PING SENT: " .. count .. " network node(s) traced.")
        or "// PING SENT: scanning local mesh..."
    inzoi.cli.execute('entity.show_speech_bubble entity_id=' .. id .. ' text="' .. line .. '" duration=4')
end

-- Phone-deck flick animation + telemetry speech bubble for app-triggered hacks.
local function hackAnim(content)
    local id, line = string.match(tostring(content or ""), "^(%d+)|(.*)$")
    if not id then
        return
    end
    inzoi.cli.execute("interaction.execute entity_id=" .. id
        .. " interaction_bag_id=Self_SmartPhone_Check target_entity_id=" .. id .. " insert_front=true")
    if line and line ~= "" then
        line = string.gsub(line, '"', "'")
        inzoi.cli.execute('entity.show_speech_bubble entity_id=' .. id .. ' text="' .. line .. '" duration=4')
    end
end

function M.on_lua_message(self, owner, msgType, content)
    local kind = tostring(msgType)
    if kind == "zt_toast" then
        toast(content)
    elseif kind == "zt_state" then
        local id
        pcall(function()
            id = owner:GetEntityId().Value
        end)
        State.set(tonumber(id), content)
    elseif kind == "zt_bubble" then
        bubble(content)
    elseif kind == "zt_camfeed" then
        cameraFeed(content)
    elseif kind == "zt_camscan" then
        -- Camera Feed off a lot: name the Zois around the hacker; B2 adds what they are doing.
        local hackerId = tonumber(content)
        local ok, _, data = inzoi.cli.execute("entity.scan_characters radius=25 limit=6 ref=pawn sort=distance")
        local people = {}
        for id, name in string.gmatch(ok and data or "", '"entity_id":(%d+),"first_name":"([^"]*)"') do
            if tonumber(id) ~= hackerId then
                people[#people + 1] = id .. "=" .. name
            end
        end
        if hackerId then
            inzoi.message.send_to_sim(hackerId, "zt_camscan_ids", hackerId .. "|" .. table.concat(people, ";"))
        end
    elseif kind == "zt_govsites_req" then
        -- Police stations, courts and city halls of the loaded map, for the B2 distance check.
        local hackerId = tonumber(content)
        local ok, _, data = inzoi.cli.execute("world.get_loaded_sites")
        local ids = {}
        for id in string.gmatch(ok and data or "", '"id":"([^"]*)"') do
            if string.find(id, "Police", 1, true) or string.find(id, "Court", 1, true)
                or string.find(id, "CityHall", 1, true) or string.find(id, "Prison", 1, true) then
                ids[#ids + 1] = id
            end
        end
        if hackerId and #ids > 0 then
            inzoi.message.send_to_sim(hackerId, "zt_govsites", table.concat(ids, ";"))
        end
    elseif kind == "zt_remote" then
        local userId = tonumber(content)
        if userId then
            remoteDrive(userId)
        end
    elseif kind == "zt_hijack_car" then
        local hacker, car = string.match(tostring(content or ""), "^(%d+)|(%d+)$")
        if hacker and car then
            hijackParkedCar(tonumber(hacker), tonumber(car))
        end
    elseif kind == "zt_ping_fx" then
        pingFx(content)
    elseif kind == "zt_hack_anim" then
        hackAnim(content)
    elseif kind == "zt_exit_vehicle" then
        -- The hijacked driver got out: hand control back to the hacker.
        if link.driverId and tonumber(content) == link.driverId then
            disconnect("[ZERO TRACE] they left the car. Remote link closed.")
        end
    end
end

return M
