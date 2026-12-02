-- HackerManye: Zero Trace — hacker career state (simulation thread).
--
-- One record per hacker Zoi: rank 1-10 (from XP), street cred, heat, the active
-- Dark Net contract and a few counters. Everything reads it through the small API
-- below, including the Tier 2 phone app (Rank.get / Rank.toJson return plain data).
--
-- Saving: the Lua on_savegame / on_loadgame hooks are never called in the current game
-- build (checked 2026-12-02 with a Main module and a Zoi binding, menu save and lobby save).
-- So XP, cred and the counters are written as entity tags on the hacker
-- ("ZT_<field>_<digit position>_<digit>"); the game saves tags with the Zoi.
-- Heat, the camera cover and the active contract live in memory only.

local Rank = {
    byZoi = {},   -- [entityId] = record
    clock = 0,    -- in-game hours seen since the game was loaded (heat / contract timers)
}

-- Total XP needed for each rank.
Rank.THRESHOLDS = { 0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200 }
Rank.TITLES = {
    "Script Kiddie", "Lurker", "Packet Sniffer", "Phreaker", "Grey Hat",
    "Black Hat", "Ghost", "Netrunner", "Zero-Day", "Zero Trace",
}
Rank.MAX = #Rank.THRESHOLDS

local ARREST_CRED_LOSS = 20
-- A hack takes roughly 20-40 in-game minutes, so heat must cool slower than one
-- hack per hour or it never builds up.
local HEAT_COOL_PER_HOUR = 0.5

local function newRecord()
    return {
        xp = 0,
        cred = 0,
        rank = 1,
        heat = 0,         -- recent hacks; cools by HEAT_COOL_PER_HOUR every in-game hour
        ghostHours = 0,   -- Camera Feed: hours left with fewer witnesses
        hacks = 0,        -- clean hacks
        contractsDone = 0,
        arrests = 0,
        reported = false, -- the hacking trace reached 100 (police report filed)
        lastFramed = nil, -- last Zoi hit by Plant Evidence (for Tip Off Police)
        contract = nil,   -- active Dark Net contract (see ZeroTraceContracts)
    }
end

local function rankForXp(xp)
    local rank = 1
    for i = 1, Rank.MAX do
        if xp >= Rank.THRESHOLDS[i] then
            rank = i
        end
    end
    return rank
end

-- Saved fields and their number of decimal digits.
local SAVED_FIELDS = {
    { "xp", 5 }, { "cred", 4 }, { "hacks", 4 }, { "contractsDone", 3 }, { "arrests", 3 },
}
local SAVED_MARKER = "ZT_Saved"
local TAG_MINUTES = 5000000 -- entity tags need a lifetime; this is about nine in-game years

---@param entityId number
local function scriptContext(entityId)
    local id = inzoi.FB1EntityId()
    id.Value = entityId
    return inzoi.FB2ScriptContext(id, id, inzoi.EB1ScriptReason.None)
end

local function hasTag(entityId, tag)
    local condition = inzoi.FB1Condition()
    condition.BaseObject = inzoi.EB1BaseObject.Self
    condition.Command = inzoi.EB1ConditionType.HasEntityTag
    condition.CompareType = inzoi.EB1CompareType.Equal
    condition.S1 = tag
    return inzoi.FB2Script_Entity.Condition_HasEntityTag(scriptContext(entityId), condition) == true
end

local function setTag(entityId, tag, on)
    local order = inzoi.FB1Execute()
    order.BaseObject = inzoi.EB1BaseObject.Self
    order.Command = on and inzoi.EB1ExecuteType.AddEntityTag or inzoi.EB1ExecuteType.RemoveEntityTag
    order.S1 = tag
    order.F1 = on and TAG_MINUTES or 0
    order.Prob = 1
    if on then
        inzoi.FB2Script_Entity.Execute_AddEntityTag(scriptContext(entityId), order)
    else
        inzoi.FB2Script_Entity.Execute_RemoveEntityTag(scriptContext(entityId), order)
    end
end

local function digitTag(field, position, digit)
    return "ZT_" .. field .. "_" .. position .. "_" .. digit
end

local function digitAt(value, position)
    return math.floor(value / 10 ^ (position - 1)) % 10
end

-- Reads a saved record from the Zoi's tags, or nil.
local function loadFromTags(entityId)
    if not hasTag(entityId, SAVED_MARKER) then
        return nil
    end
    local rec = newRecord()
    rec.saved = {}
    for _, field in ipairs(SAVED_FIELDS) do
        local name, digits = field[1], field[2]
        local value = 0
        for position = 1, digits do
            for digit = 1, 9 do
                if hasTag(entityId, digitTag(name, position, digit)) then
                    value = value + digit * 10 ^ (position - 1)
                    break
                end
            end
        end
        rec[name] = math.floor(value)
        rec.saved[name] = rec[name]
    end
    rec.rank = rankForXp(rec.xp)
    return rec
end

-- Writes changed fields to the Zoi's tags (only the digits that changed).
function Rank.persist(entityId)
    local rec = Rank.byZoi[entityId]
    if not rec then
        return
    end
    local ok, err = pcall(function()
        if not rec.saved then
            rec.saved = {}
            setTag(entityId, SAVED_MARKER, true)
        end
        for _, field in ipairs(SAVED_FIELDS) do
            local name, digits = field[1], field[2]
            local value = math.max(0, math.min(10 ^ digits - 1, math.floor(rec[name] or 0)))
            local old = rec.saved[name]
            if old ~= value then
                for position = 1, digits do
                    local newDigit = digitAt(value, position)
                    local oldDigit = old and digitAt(old, position)
                    if oldDigit ~= newDigit then
                        if oldDigit and oldDigit > 0 then
                            setTag(entityId, digitTag(name, position, oldDigit), false)
                        end
                        if newDigit > 0 then
                            setTag(entityId, digitTag(name, position, newDigit), true)
                        end
                    end
                end
                rec.saved[name] = value
            end
        end
    end)
    if not ok then
        print("[ZeroTrace] persist failed: " .. tostring(err))
    end
end

---@param entityId number
function Rank.record(entityId)
    local rec = Rank.byZoi[entityId]
    if not rec then
        local ok, loaded = pcall(loadFromTags, entityId)
        rec = ok and loaded or newRecord()
        Rank.byZoi[entityId] = rec
    end
    return rec
end


-- Payouts grow 15% per rank above 1 (x2.35 at rank 10).
function Rank.payMultiplier(entityId)
    return 1 + (Rank.record(entityId).rank - 1) * 0.15
end

-- Chance (0-1) that a government hack trips the firewall: 45% at rank 1, 0 at rank 10.
function Rank.govFailChance(entityId)
    return (Rank.MAX - Rank.record(entityId).rank) * 0.05
end

-- Adds XP and cred. Returns the new rank when it went up, else nil.
function Rank.reward(entityId, xp, cred)
    local rec = Rank.record(entityId)
    rec.xp = rec.xp + math.max(0, math.floor(xp or 0))
    rec.cred = rec.cred + math.floor(cred or 0)
    if rec.cred < 0 then
        rec.cred = 0
    end
    local newRank = rankForXp(rec.xp)
    Rank.persist(entityId)
    if newRank > rec.rank then
        rec.rank = newRank
        return newRank
    end
    return nil
end

-- A hacking arrest: one rank down (XP back to that rank's floor) and cred lost.
function Rank.arrested(entityId)
    local rec = Rank.record(entityId)
    rec.rank = math.max(1, rec.rank - 1)
    rec.xp = Rank.THRESHOLDS[rec.rank]
    rec.cred = math.max(0, rec.cred - ARREST_CRED_LOSS)
    rec.arrests = rec.arrests + 1
    rec.reported = false
    rec.heat = 0
    rec.contract = nil
    Rank.persist(entityId)
    return rec.rank, ARREST_CRED_LOSS
end

function Rank.title(rank)
    return Rank.TITLES[rank] or Rank.TITLES[1]
end

-- Every in-game hour: heat cools, the camera cover wears off, contracts tick.
function Rank.tick()
    Rank.clock = Rank.clock + 1
    for _, rec in pairs(Rank.byZoi) do
        if rec.heat > 0 then
            rec.heat = math.max(0, rec.heat - HEAT_COOL_PER_HOUR)
        end
        if rec.ghostHours > 0 then
            rec.ghostHours = rec.ghostHours - 1
        end
    end
end

-- Read API: a plain snapshot for UI (the phone app) and toasts.
---@param entityId number
function Rank.get(entityId)
    local rec = Rank.record(entityId)
    local nextXp = Rank.THRESHOLDS[rec.rank + 1]
    local view = {
        entity_id = entityId,
        rank = rec.rank,
        max_rank = Rank.MAX,
        title = Rank.title(rec.rank),
        xp = rec.xp,
        xp_next = nextXp,   -- nil at max rank
        cred = rec.cred,
        heat = rec.heat,
        ghost_hours = rec.ghostHours,
        hacks = rec.hacks,
        contracts_done = rec.contractsDone,
        arrests = rec.arrests,
        pay_multiplier = Rank.payMultiplier(entityId),
        gov_fail_chance = Rank.govFailChance(entityId),
        contract = nil,
    }
    local c = rec.contract
    if c then
        local steps = {}
        for i, step in ipairs(c.steps) do
            steps[i] = { text = step.text, done = step.done == true }
        end
        view.contract = {
            pay = c.pay,
            xp = c.xp,
            cred = c.cred,
            hours_left = c.hoursLeft,
            steps = steps,
        }
    end
    return view
end

local function jsonValue(v)
    local t = type(v)
    if t == "number" then
        return (v == math.floor(v)) and string.format("%d", v) or string.format("%.2f", v)
    elseif t == "boolean" then
        return tostring(v)
    elseif t == "string" then
        return '"' .. string.gsub(v, '["\\]', "\\%0") .. '"'
    elseif t == "table" then
        if #v > 0 or next(v) == nil then
            local parts = {}
            for i, item in ipairs(v) do
                parts[i] = jsonValue(item)
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local parts = {}
        for k, item in pairs(v) do
            parts[#parts + 1] = '"' .. tostring(k) .. '":' .. jsonValue(item)
        end
        table.sort(parts)
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

-- Same snapshot as a JSON string (for messages to B1 / the UI mod).
function Rank.toJson(entityId)
    return jsonValue(Rank.get(entityId))
end

-- One-line status for toasts.
function Rank.summary(entityId)
    local v = Rank.get(entityId)
    local xpText = v.xp_next and (v.xp .. "/" .. v.xp_next .. " XP") or (v.xp .. " XP, max rank")
    return "Rank " .. v.rank .. " " .. v.title .. " (" .. xpText .. "), cred " .. v.cred
end

-- Save data for one Zoi (nil when they never hacked).
function Rank.export(entityId)
    local rec = Rank.byZoi[entityId]
    if not rec then
        return nil
    end
    local data = {
        xp = rec.xp, cred = rec.cred, rank = rec.rank, heat = rec.heat,
        ghostHours = rec.ghostHours, hacks = rec.hacks,
        contractsDone = rec.contractsDone, arrests = rec.arrests,
        reported = rec.reported, lastFramed = rec.lastFramed,
    }
    local c = rec.contract
    if c then
        local steps = {}
        for i, step in ipairs(c.steps) do
            steps[i] = { bag = step.bag, target = step.target, text = step.text, done = step.done == true }
        end
        data.contract = { pay = c.pay, xp = c.xp, cred = c.cred, hoursLeft = c.hoursLeft, steps = steps }
    end
    return data
end

function Rank.import(entityId, data)
    if type(data) ~= "table" or type(data.xp) ~= "number" then
        return
    end
    local rec = newRecord()
    rec.xp = math.max(0, data.xp)
    rec.cred = math.max(0, tonumber(data.cred) or 0)
    rec.rank = math.max(1, math.min(Rank.MAX, tonumber(data.rank) or rankForXp(rec.xp)))
    rec.heat = tonumber(data.heat) or 0
    rec.ghostHours = tonumber(data.ghostHours) or 0
    rec.hacks = tonumber(data.hacks) or 0
    rec.contractsDone = tonumber(data.contractsDone) or 0
    rec.arrests = tonumber(data.arrests) or 0
    rec.reported = data.reported == true
    rec.lastFramed = tonumber(data.lastFramed)
    local c = data.contract
    if type(c) == "table" and type(c.steps) == "table" then
        local steps = {}
        for i, step in ipairs(c.steps) do
            steps[i] = { bag = step.bag, target = tonumber(step.target), text = step.text, done = step.done == true }
        end
        if #steps > 0 then
            rec.contract = {
                pay = tonumber(c.pay) or 0, xp = tonumber(c.xp) or 0, cred = tonumber(c.cred) or 0,
                hoursLeft = tonumber(c.hoursLeft) or 24, steps = steps,
            }
        end
    end
    Rank.byZoi[entityId] = rec
end

return Rank
