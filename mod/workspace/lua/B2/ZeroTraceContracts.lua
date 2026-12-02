-- HackerManye: Zero Trace — Dark Net contracts (simulation thread).
--
-- A contract is 1-3 steps built from the mod's own hacks. Zoi steps name a real Zoi
-- on the hacker's current lot (or someone they know); other steps accept any target.
-- Steps can be done in any order. Pay, XP and step count grow with rank.
-- State lives in the hacker's rank record (Rank.record(id).contract), so it is saved.

local Rank = require("ZeroTraceRank")

local Contracts = {}

local CONTRACT_HOURS = 24
local DROP_CRED_LOSS = 3

local ADULT = { Youth = true, Adult = true, Old = true, Elderly = true }

-- zoi = the step names a specific Zoi; married = that Zoi must be married.
local TEMPLATES = {
    { bag = "ZT_Talk_Messages", rank = 1, zoi = true, text = "Plant messages on %s" },
    { bag = "ZT_Talk_Cheating", rank = 2, zoi = true, married = true, text = "Frame %s for cheating" },
    { bag = "ZT_Talk_Smear", rank = 2, zoi = true, text = "Smear %s on Bubbly" },
    { bag = "ZT_Talk_Frame", rank = 3, zoi = true, text = "Plant evidence on %s (from a police station or city hall)" },
    { bag = "ZT_Talk_Blackmail", rank = 4, zoi = true, text = "Blackmail %s" },
    { bag = "ZT_Biz_HackRegister", rank = 1, text = "Skim a shop's cash register" },
    { bag = "ZT_Device_Overload", rank = 1, text = "Overload someone's device" },
    { bag = "ZT_Cam_Feed", rank = 1, text = "Tap a security camera feed" },
    { bag = "ZT_Car_Hijack", rank = 1, text = "Hijack a parked car" },
    { bag = "ZT_Talk_RuinVisit", rank = 1, text = "Ruin a shop customer's visit" },
    { bag = "ZT_Door_LockDown", rank = 2, text = "Lock down a door" },
    { bag = "ZT_Talk_GetFired", rank = 3, text = "Get a shop worker fired" },
}

local function roundTo(value, step)
    return math.floor(value / step + 0.5) * step
end

local function shuffle(list)
    for i = #list, 2, -1 do
        local j = math.random(i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

-- Adult Zois the hacker could target: people on the same lot first, then people they know.
---@param hackerId number
---@return table list of {id, name, married}
local function findTargets(hackerId)
    local targets, seen = {}, { [hackerId] = true }
    local ok, _, data = inzoi.cli.execute("site.get_visitors")
    if ok and data then
        for entry in string.gmatch(data, "{[^{}]*}") do
            local id = tonumber(string.match(entry, '"entity_id":(%d+)'))
            local age = string.match(entry, '"age_group":"(%a+)"')
            if id and not seen[id] and ADULT[age or ""] then
                seen[id] = true
                targets[#targets + 1] = {
                    id = id,
                    name = (string.match(entry, '"first_name":"([^"]*)"') or "?") .. " "
                        .. (string.match(entry, '"last_name":"([^"]*)"') or ""),
                    married = string.find(entry, '"is_married":true', 1, true) ~= nil,
                    nearby = true,
                }
            end
        end
    end
    if #targets < 2 then
        local okRel, _, rel = inzoi.cli.execute("relationships.list owner_id=" .. hackerId .. " min_value=5")
        if okRel and rel then
            for id, first, last in string.gmatch(rel, '"target_id":(%d+),"first_name":"([^"]*)","last_name":"([^"]*)"') do
                local entityId = tonumber(id)
                if entityId and not seen[entityId] and #targets < 6 then
                    seen[entityId] = true
                    targets[#targets + 1] = { id = entityId, name = first .. " " .. last, married = false }
                end
            end
        end
    end
    return shuffle(targets)
end

-- The hacker's active contract, or nil.
function Contracts.active(hackerId)
    return Rank.record(hackerId).contract
end

-- Builds and stores a new contract. Returns it.
---@param hackerId number
function Contracts.create(hackerId)
    local rec = Rank.record(hackerId)
    local maxSteps = rec.rank <= 3 and 1 or (rec.rank <= 6 and 2 or 3)
    local wanted = math.random(math.max(1, maxSteps - 1), maxSteps)
    local targets = findTargets(hackerId)
    local steps, usedBags = {}, {}
    local pool = {}
    for i, template in ipairs(TEMPLATES) do
        pool[i] = template
    end
    for _, template in ipairs(shuffle(pool)) do
        if #steps >= wanted then
            break
        end
        if template.rank <= rec.rank and not usedBags[template.bag] then
            local step
            if template.zoi then
                for index, target in ipairs(targets) do
                    if not template.married or target.married then
                        step = { bag = template.bag, target = target.id, text = string.format(template.text, target.name) }
                        table.remove(targets, index)
                        break
                    end
                end
            else
                step = { bag = template.bag, text = template.text }
            end
            if step then
                usedBags[template.bag] = true
                steps[#steps + 1] = step
            end
        end
    end
    local count = #steps
    local contract = {
        steps = steps,
        pay = roundTo((350 + 350 * count) * Rank.payMultiplier(hackerId), 50),
        xp = 25 + 50 * count,
        cred = 4 * count,
        hoursLeft = CONTRACT_HOURS,
    }
    rec.contract = contract
    return contract
end

-- "1) ... 2) ..." with finished steps marked.
function Contracts.describe(contract)
    local parts = {}
    for i, step in ipairs(contract.steps) do
        parts[i] = i .. ") " .. step.text .. (step.done and " [DONE]" or "")
    end
    return table.concat(parts, "  ")
end

local function formatMoney(amount)
    local text = tostring(math.floor(amount))
    while true do
        local replaced, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
        text = replaced
        if count == 0 then
            break
        end
    end
    return text
end
Contracts.formatMoney = formatMoney

function Contracts.offerText(contract)
    return "[ZERO TRACE] DARK NET JOB: " .. formatMoney(contract.pay) .. " Mew, +" .. contract.xp
        .. " XP, " .. contract.hoursLeft .. "h. " .. Contracts.describe(contract)
end

-- Phone app actions (Tier 2 bridge). Each returns the toast text.
-- accept: take a new job (or show the running one). abandon: drop the running job.
function Contracts.accept(hackerId)
    local contract = Rank.record(hackerId).contract
    if contract then
        return "[ZERO TRACE] JOB (" .. contract.hoursLeft .. "h left): " .. Contracts.describe(contract)
    end
    return Contracts.offerText(Contracts.create(hackerId))
end

function Contracts.abandon(hackerId)
    local rec = Rank.record(hackerId)
    if not rec.contract then
        return "[ZERO TRACE] no job running."
    end
    rec.contract = nil
    rec.cred = math.max(0, rec.cred - DROP_CRED_LOSS)
    Rank.persist(hackerId)
    return "[ZERO TRACE] contract dropped. The client won't forget (-" .. DROP_CRED_LOSS .. " cred)."
end

-- "Check Contracts" while a job is running: show it; a second check within the hour drops it.
-- Returns the toast text.
function Contracts.check(hackerId)
    local contract = Rank.record(hackerId).contract
    if not contract then
        return Contracts.accept(hackerId)
    end
    if contract.checkedAt == Rank.clock then
        return Contracts.abandon(hackerId)
    end
    contract.checkedAt = Rank.clock
    return "[ZERO TRACE] JOB (" .. contract.hoursLeft .. "h left): " .. Contracts.describe(contract)
        .. "  Check again within the hour to drop it."
end

-- A hack succeeded. Marks a matching step. Returns "done" (contract finished),
-- "step" (a step finished) or nil.
function Contracts.onHack(hackerId, bagId, targetId)
    local contract = Rank.record(hackerId).contract
    if not contract then
        return nil
    end
    local matched = false
    for _, step in ipairs(contract.steps) do
        if not step.done and step.bag == bagId and (not step.target or step.target == targetId) then
            step.done = true
            matched = true
            break
        end
    end
    if not matched then
        return nil
    end
    for _, step in ipairs(contract.steps) do
        if not step.done then
            return "step"
        end
    end
    return "done"
end

-- Closes a finished contract and returns it (the caller pays out).
function Contracts.finish(hackerId)
    local rec = Rank.record(hackerId)
    local contract = rec.contract
    rec.contract = nil
    if contract then
        rec.contractsDone = rec.contractsDone + 1
    end
    return contract
end

-- Hourly. Returns the ids of hackers whose contract just expired.
function Contracts.tick()
    local expired = {}
    for hackerId, rec in pairs(Rank.byZoi) do
        local contract = rec.contract
        if contract then
            contract.hoursLeft = contract.hoursLeft - 1
            if contract.hoursLeft <= 0 then
                rec.contract = nil
                rec.cred = math.max(0, rec.cred - DROP_CRED_LOSS)
                Rank.persist(hackerId)
                expired[#expired + 1] = hackerId
            end
        end
    end
    return expired
end

return Contracts
