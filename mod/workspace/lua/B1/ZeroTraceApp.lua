-- ZeroTrace B1: bridge from the HackerManye phone app (UI mod) to the B2 hack logic.
-- The app queues commands in this mod's cfg file (section "bridge", key "cmd") as
-- "<seq>|<command>|<argument>|<zoiId>" entries joined by ";" (the app adds the id of the
-- Zoi the player controls: entity.get_possessed is sim-thread only and fails from B1 Lua). This module polls that file from
-- B1/Main.lua on_tick and forwards each new command to B2 as a "zt_app" message. B2 answers the app directly with send_to_client.

local App = {
    modId = "ZeroTrace_B5204066",
    lastSeq = nil,      -- highest command already handled (nil until the first read)
    wait = 0,           -- seconds until the next poll
    busy = 0,           -- seconds of fast polling left after a command
}

local FAST, SLOW, BUSY_TIME = 0.25, 0.8, 20

local function readQueue()
    local ok, _, data = inzoi.cli.execute("uimod.cfg_load mod_id=" .. App.modId .. " section=bridge key=cmd")
    if not ok or not data then
        return ""
    end
    return string.match(data, '"value":"([^"]*)"') or ""
end

local function dispatch(command, argument, id)
    inzoi.message.send_to_sim(id, "zt_app", command .. "|" .. argument .. "|" .. id)
end

function App.tick(dt)
    dt = tonumber(dt) or 0
    App.wait = App.wait - dt
    App.busy = math.max(0, App.busy - dt)
    if App.wait > 0 then
        return
    end
    App.wait = App.busy > 0 and FAST or SLOW
    local queue = readQueue()
    local first = App.lastSeq == nil
    local newest = App.lastSeq or 0
    for entry in string.gmatch(queue, "[^;]+") do
        local seqText, command, argument, idText = string.match(entry, "^(%d+)|([%w_]+)|([^|]*)|(%d+)$")
        local seq, id = tonumber(seqText), tonumber(idText)
        if seq and id and seq > newest then
            newest = seq
            -- Commands left over from an earlier session are skipped, not replayed.
            if not first then
                App.busy = BUSY_TIME
                local ok, err = pcall(dispatch, command, argument, id)
                if not ok then
                    print("[ZeroTrace] app bridge: " .. tostring(err))
                end
            end
        end
    end
    App.lastSeq = newest
end

return App
