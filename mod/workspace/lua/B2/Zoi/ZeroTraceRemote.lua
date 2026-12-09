-- HackerManye: Zero Trace B2 (sim thread), bound to every Zoi.
-- * Saves and loads each hacker's rank record with the game (on_savegame / on_loadgame).
-- * B1 tells us when a Remote Drive link is up, so the hack is logged as a crime here
--   (crime records are sim-thread only).

local ZeroTrace = require("ZeroTraceHacks")
local Rank = require("ZeroTraceRank")
local Contracts = require("ZeroTraceContracts")

local M = {}

---@param owner FB2Character
local function ownerId(owner)
    local ok, id = pcall(function()
        return owner:GetEntityId().Value
    end)
    return ok and tonumber(id) or nil
end

local function sendState(id)
    ZeroTrace.sendState(id)
end

---@param self table
---@param owner FB2Character
function M.on_savegame(self, owner)
    local id = ownerId(owner)
    local data = id and Rank.export(id)
    if data then
        data.entityId = id
    end
    return data
end

-- Called as (self, owner, data) or (self, data) depending on the runtime; accept both.
function M.on_loadgame(self, first, second)
    local data = type(second) == "table" and second or first
    if type(data) ~= "table" then
        return
    end
    local id = tonumber(data.entityId) or (type(second) == "table" and ownerId(first))
    if id then
        Rank.import(id, data)
    end
end

---@param self table
---@param owner FB2Character
---@param msgType string
---@param content string
function M.on_lua_message(self, owner, msgType, content)
    local kind = tostring(msgType)
    -- Test hook: "<entityId>|<xp>" grants XP (used to check rank-gated hacks).
    if kind == "zt_dev_xp" then
        local id, xp = string.match(tostring(content or ""), "^(%d+)|(%d+)$")
        if id then
            Rank.reward(tonumber(id), tonumber(xp), 0)
            print("[ZeroTrace] dev xp -> " .. Rank.summary(tonumber(id)))
        end
        return
    end
    if kind == "zt_camscan_ids" then
        local hacker, people = string.match(tostring(content or ""), "^(%d+)|(.*)$")
        if hacker then
            pcall(ZeroTrace.sendCameraFeed, tonumber(hacker), people)
        end
        return
    end
    if kind == "zt_govsites" then
        ZeroTrace.setGovSites(content)
        return
    end
    -- Phone app bridge (B1 -> B2). Content = the hacker's entity id (empty = this Zoi).
    -- Reply: send_to_client(hacker, "zt_state", <Rank.toJson + "trace">).
    if kind == "zt_state_req" then
        local id = tonumber(content) or ownerId(owner)
        if id then
            sendState(id)
        end
        return
    end
    -- Content = "accept" | "abandon", optionally "<action>|<entityId>".
    -- Shows the result as a toast, then replies with a fresh zt_state.
    if kind == "zt_contract" then
        local action, idText = string.match(tostring(content or ""), "^(%a+)|?(%d*)$")
        local id = tonumber(idText) or ownerId(owner)
        local handler = action and Contracts[action]
        if id and (action == "accept" or action == "abandon") and handler then
            local ok, text = pcall(handler, id)
            if ok and text then
                ZeroTrace.notifyTo(id, text)
            else
                print("[ZeroTrace] contract " .. action .. ": " .. tostring(text))
            end
            sendState(id)
        end
        return
    end
    -- HackerManye phone app (UI mod -> cfg file -> B1 Main -> here).
    -- Content = "<command>|<argument>|<hackerId>"; commands: state, accept, abandon, mg.
    if kind == "zt_app" then
        local command, argument, idText = string.match(tostring(content or ""), "^([%w_]+)|([^|]*)|(%d*)$")
        local id = tonumber(idText) or ownerId(owner)
        if not command or not id then
            return
        end
        if command == "accept" or command == "abandon" then
            local ok, text = pcall(Contracts[command], id)
            if ok and text then
                ZeroTrace.notifyTo(id, text)
            else
                print("[ZeroTrace] contract " .. command .. ": " .. tostring(text))
            end
        elseif command == "mg" then
            local result, bagId = string.match(argument, "^(%a+):?(.*)$")
            local ok, err = pcall(ZeroTrace.minigameResult, id, result, bagId)
            if not ok then
                print("[ZeroTrace] minigame: " .. tostring(err))
            end
        elseif command == "grades" then
            local targetId = tonumber(argument)
            local rec = Rank.record(id)
            local need = ZeroTrace.REQUIRED_RANK.ZT_Phone_Grades or 2
            if rec.rank < need then
                ZeroTrace.notifyTo(id, "[ZERO TRACE] locked: needs rank " .. need .. " (" .. Rank.title(need) .. ").")
            else
                inzoi.message.send_to_client(id, "zt_hack_anim", tostring(id) .. "|Patching school gradebook...")
                ZeroTrace.playerId = id
                ZeroTrace.pending = nil
                local ok, worked = pcall(ZeroTrace.grades, id, targetId)
                if ok and worked then
                    pcall(ZeroTrace.afterHack, id, "ZT_Phone_Grades", targetId or id)
                    if ZeroTrace.getTrace(id) < 100 then
                        pcall(ZeroTrace.startMinigame, id, "ZT_Phone_Grades", "SCHOOL SERVER")
                    end
                end
            end
        elseif command == "hijack_car" then
            local carId = tonumber(argument)
            if carId then
                inzoi.message.send_to_client(id, "zt_hijack_car", tostring(id) .. "|" .. tostring(carId))
            else
                ZeroTrace.notifyTo(id, "[ZERO TRACE] no parked car selected.")
            end
        elseif command == "idol_sabotage" then
            local targetId = tonumber(argument)
            inzoi.message.send_to_client(id, "zt_hack_anim", tostring(id) .. "|Hijacking stage soundboard...")
            local ok, err = pcall(ZeroTrace.sabotageStage, id, targetId)
            if not ok then
                print("[ZeroTrace] idol_sabotage: " .. tostring(err))
            end
        elseif command == "ping" then
            local count = tonumber(argument) or 0
            inzoi.message.send_to_client(id, "zt_ping_fx", tostring(id) .. "|" .. tostring(count))
        end
        sendState(id)
        if command == "state" then
            ZeroTrace.resendMinigame(id)
        end
        return
    end
    if kind == "zt_hijack_car_ok" then
        local hacker, car, mode, carName = string.match(tostring(content or ""), "^(%d+)|(%d+)|(%a+)|(.*)$")
        local hackerId, carId = tonumber(hacker), tonumber(car)
        if hackerId and carId then
            local ok, err = pcall(ZeroTrace.hijackParkedCarResult, hackerId, carId, mode, carName)
            if not ok then
                print("[ZeroTrace] hijack_car_ok: " .. tostring(err))
            end
        end
        return
    end
    if kind ~= "zt_remote_ok" then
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
    local ok, err = pcall(ZeroTrace.afterHack, hackerId, "ZT_Phone_RemoteDrive", tonumber(driverId))
    if not ok then
        print("[ZeroTrace] " .. tostring(err))
    end
end

return M
