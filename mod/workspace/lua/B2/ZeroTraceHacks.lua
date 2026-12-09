-- HackerManye: Zero Trace — hack logic (simulation thread).
--
-- Trace meter = the vanilla Crime_Hacking score. Each hack is a criminal behavior
-- of Crime_Hacking (Crime_patch appends one per hack, with its trace weight), so
-- the score is saved with the game and the vanilla police report fires at 100.
--
-- A hack function does its effect and calls reportTrace(text); Main then runs
-- ZeroTrace.afterHack, which adds heat, XP, contract progress and shows one toast.

local Rank = require("ZeroTraceRank")
local Contracts = require("ZeroTraceContracts")
local Stealth = require("ZeroTraceStealth")

local SETTINGS = {
    sabotageDrop = 40,     -- friendship points removed by Plant Messages
    coolPerHour = 3,       -- trace lost per in-game hour
    lockHours = 6,         -- how long Lock Down keeps a door locked
    skimPay = 500,         -- Skim Funds base pay (x rank multiplier)
    registerPay = 1000,    -- Hack Register base pay
    blackmailPay = 400,    -- Blackmail base pay
    blackmailDrop = 30,    -- friendship lost with the blackmailed Zoi
    cheatingRomanceDrop = 50,
    cheatingFriendDrop = 30,
    gradesPrep = 30,       -- exam preparation added per student
    gradesBonus = 15,      -- exam study bonus added per student
    carEcuPay = 600,       -- parked car ECU/keyfob clone fallback base pay
    cameraHours = 3,       -- Camera Feed: hours with fewer witnesses
    heatFree = 2,          -- hacks in the heat window before trace gets multiplied
    heatStep = 0.25,       -- extra trace per hack above heatFree
}

local CRIME_ID = "Crime_Hacking"

-- Trace weight of each hack (must match Crime_patch). 0 = not a crime.
local WEIGHTS = {
    ZT_Phone_Skim = 25, ZT_Phone_WipeSelf = 30, ZT_Talk_Frame = 35, ZT_Talk_Messages = 20,
    ZT_Device_Overload = 10, ZT_Door_Bypass = 15, ZT_Door_LockDown = 20, ZT_Biz_HackRegister = 40,
    ZT_Car_Hijack = 30, ZT_Phone_RemoteDrive = 25, ZT_Talk_GetFired = 35, ZT_Talk_PayRaise = 20,
    ZT_Talk_PayCut = 20, ZT_Talk_RuinVisit = 15,
    ZT_Talk_Blackmail = 30, ZT_Talk_Cheating = 25, ZT_Phone_TipOff = 20, ZT_Phone_Grades = 25,
    ZT_Phone_Court = 40, ZT_Cam_Feed = 15, ZT_Phone_Contracts = 0,
    ZT_Talk_Smear = 25, ZT_Talk_Boost = 15, ZT_Idol_Sabotage = 35,
}

-- Talk hacks: the game logs their crime itself when the talk ends.
local TALK = {
    ZT_Talk_Frame = true, ZT_Talk_Messages = true, ZT_Talk_GetFired = true, ZT_Talk_PayRaise = true,
    ZT_Talk_PayCut = true, ZT_Talk_RuinVisit = true, ZT_Talk_Blackmail = true, ZT_Talk_Cheating = true,
    ZT_Talk_Smear = true, ZT_Talk_Boost = true,
}

-- Lowest rank that can run each hack (hacks not listed: rank 1).
local REQUIRED_RANK = {
    ZT_Door_LockDown = 2, ZT_Talk_PayRaise = 2, ZT_Talk_PayCut = 2, ZT_Talk_Cheating = 2, ZT_Phone_Grades = 2,
    ZT_Talk_Smear = 2,
    ZT_Talk_Frame = 3, ZT_Talk_GetFired = 3, ZT_Idol_Sabotage = 3,
    ZT_Talk_Blackmail = 4,
    ZT_Phone_RemoteDrive = 5, ZT_Phone_TipOff = 5,
    ZT_Phone_Court = 6,
}

-- Government hacks: only from a police station / city hall / court lot, and they can fail.
local GOVERNMENT = { ZT_Phone_WipeSelf = true, ZT_Talk_Frame = true, ZT_Phone_Court = true }
local GOV_SITE_PATTERNS = { "Police", "CityHall", "Court", "Prison", "Government" }

local ZeroTrace = {
    playerId = nil,      -- set by Main before a hack runs; toasts are addressed to this Zoi
    pending = nil,       -- toast text of the hack that just ran (afterHack adds the rest)
    lockedDoors = {},    -- [doorEntityId] = in-game hours left. Not saved: after a reload the door
                         -- stays locked until Lock Down is used on it again.
    WEIGHTS = WEIGHTS,
    TALK = TALK,
    REQUIRED_RANK = REQUIRED_RANK,
    GOVERNMENT = GOVERNMENT,
}

-- JSON string literal (the phone app only receives Lua message content that is JSON).
local function jsonString(text)
    text = string.gsub(tostring(text or ""), '[%c"\\]', function(c)
        if c == '"' or c == "\\" then
            return "\\" .. c
        end
        return " "
    end)
    return '"' .. text .. '"'
end
ZeroTrace.jsonString = jsonString

-- toast.show is a game-thread (B1) command, so hand the text to the B1 bound script.
-- The phone app gets the same text as a "zt_alert" ({"text": ...}).
local function notifyTo(entityId, text)
    if entityId then
        print("[ZeroTrace] toast: " .. tostring(text))
        inzoi.message.send_to_client(entityId, "zt_toast", text)
        inzoi.message.send_to_client(entityId, "zt_alert", '{"text":' .. jsonString(text) .. "}")
    end
end
ZeroTrace.notifyTo = notifyTo

local function notify(text)
    notifyTo(ZeroTrace.playerId, text)
end
ZeroTrace.notify = notify

---@param entityId number
---@return FB1EntityId
local function toEntityId(entityId)
    local id = inzoi.FB1EntityId()
    id.Value = entityId
    return id
end

---@param entityId number
---@return FB2Character|nil
local function findZoi(entityId)
    local manager = inzoi.getB2Manager("FB2EntityManager")
    return manager:FindCharacter(toEntityId(entityId))
end

---@param entityId number
---@return FB2CrimeComponent|nil
local function findRecord(entityId)
    local zoi = findZoi(entityId)
    if not zoi then
        return nil
    end
    return zoi:GetComponent(inzoi.EB2ComponentType.Crime)
end

-- Runs one vanilla script command (the same path the data scripts use) as `baseId`.
---@param scriptClass string e.g. "FB2Script_Currency"
---@param command string     EB1ExecuteType name, e.g. "AddCurrency"
local function runExecute(scriptClass, command, baseId, targetId, s1, f1)
    local context = inzoi.FB2ScriptContext(toEntityId(baseId), toEntityId(targetId or baseId), inzoi.EB1ScriptReason.None)
    local order = inzoi.FB1Execute()
    order.BaseObject = inzoi.EB1BaseObject.Self
    order.Command = inzoi.EB1ExecuteType[command]
    if s1 then
        order.S1 = s1
    end
    order.F1 = f1 or 0
    order.Prob = 1
    inzoi[scriptClass]["Execute_" .. command](context, order)
end

-- Pays (or, with a negative amount, charges) a Zoi's household in Mew.
---@param entityId number
---@param amount number
function ZeroTrace.pay(entityId, amount)
    local ok, err = pcall(runExecute, "FB2Script_Currency", "AddCurrency", entityId, entityId, "Mew", amount)
    if not ok then
        print("[ZeroTrace] pay failed: " .. tostring(err))
    end
    return ok
end

local function scaledPay(hackerId, base)
    return math.floor(base * Rank.payMultiplier(hackerId) / 10 + 0.5) * 10
end

-- Current trace (Crime_Hacking score) of a Zoi.
---@param entityId number
---@return number
function ZeroTrace.getTrace(entityId)
    local record = findRecord(entityId)
    if not record then
        return 0
    end
    return math.floor(record:GetCrimeScore(CRIME_ID))
end

-- Adds (or removes) trace without logging a criminal act.
function ZeroTrace.addTrace(entityId, amount)
    local record = findRecord(entityId)
    if record and amount ~= 0 then
        record:AddCrimeScore(CRIME_ID, amount)
    end
end

-- Runs a hack through the vanilla crime system as a criminal behavior of `actorId`.
-- Adds that hack's trace weight, may draw police attention, and files a report at 100.
---@param actorId number
---@param bagId string
---@param targetId number
local function commitCrime(actorId, bagId, targetId)
    local record = findRecord(actorId)
    if record then
        record:OnInteractionSequenceFinished(bagId, toEntityId(targetId or actorId), true)
    end
end
ZeroTrace.commitCrime = commitCrime

-- The hack worked: remember its text for the single toast afterHack shows.
local function reportTrace(hackerId, text)
    ZeroTrace.pending = text
end

local function displayName(entityId)
    local ok, _, data = inzoi.cli.execute("entity.get_character_info entity_id=" .. entityId)
    if not ok then
        return "they"
    end
    local first = string.match(data or "", '"first_name":"([^"]*)"')
    local last = string.match(data or "", '"last_name":"([^"]*)"')
    if first then
        return first .. (last and last ~= "" and (" " .. last) or "")
    end
    return string.match(data or "", '"name":"([^"]*)"') or "they"
end

local function getRelationship(firstId, secondId, stat)
    local ok, _, data = inzoi.cli.execute("relationships.get_value_between owner_id=" .. firstId .. " target_id=" .. secondId)
    if not ok then
        return 0
    end
    return tonumber(string.match(data or "", '"' .. stat .. '":{"value":(%-?[%d%.]+)')) or 0
end

local function lowerRelationship(firstId, secondId, stat, drop)
    local lowered = math.floor(math.max(-100, getRelationship(firstId, secondId, stat) - drop))
    inzoi.cli.execute("relationships.set_value_between owner_id=" .. firstId .. " target_id=" .. secondId
        .. " value=" .. lowered .. " relationship_id=" .. stat)
    return lowered
end

-- Damages the friendship between two Zois.
function ZeroTrace.sabotage(hackerId, firstId, secondId)
    local pair = "owner_id=" .. firstId .. " target_id=" .. secondId
    local ok, message, data = inzoi.cli.execute("relationships.get_value_between " .. pair)
    if not ok then
        return false, message
    end
    -- No existing relationship means there is no Friendship entry: start from 0.
    local current = tonumber(string.match(data or "", '"Friendship":{"value":(%-?[%d%.]+)')) or 0
    local lowered = math.floor(math.max(-100, current - SETTINGS.sabotageDrop))
    ok, message = inzoi.cli.execute("relationships.set_value_between " .. pair
        .. " value=" .. lowered .. " relationship_id=Friendship")
    if not ok then
        return false, message
    end
    -- Talk hack: the game already logged it as Crime_Hacking for the hacker.
    reportTrace(hackerId, "[ZERO TRACE] messages planted.")
    return true, lowered
end

-- Plants evidence of hacking on another Zoi: the target is booked for the same crime.
function ZeroTrace.frame(hackerId, targetId)
    if not findRecord(targetId) then
        return false, "target not found"
    end
    commitCrime(targetId, "ZT_Talk_Frame", hackerId)
    Rank.record(hackerId).lastFramed = targetId
    reportTrace(hackerId, "[ZERO TRACE] evidence planted. Tip Off Police to finish the job.")
    return true, ZeroTrace.getTrace(targetId)
end

local WIPE_TAGS = {
    "Pay_Find_Stealing", "Pay_Find_Assault", "Pay_Find_Fraud", "Pay_Find_Hacking", "Pay_Find_Disorder",
    "Pay_Find_TrafficAccident", "Crime_Stealing_CriminalBehavior", "Crime_Assault_CriminalBehavior",
    "Crime_Fraud_CriminalBehavior", "Crime_Hacking_CriminalBehavior", "Crime_Disorder_CriminalBehavior",
    "Crime_TrafficAccident_CriminalBehavior",
}

-- Clears a Zoi's crime scores and police search tags. The wipe itself leaves a fresh trace.
function ZeroTrace.wipe(hackerId, targetId)
    local record = findRecord(targetId)
    if not record then
        return false, "target not found"
    end
    record:ResetAllCrimeScores()
    for _, tag in ipairs(WIPE_TAGS) do
        pcall(runExecute, "FB2Script_Entity", "RemoveEntityTag", targetId, targetId, tag)
    end
    Rank.record(targetId).reported = false
    commitCrime(hackerId, "ZT_Phone_WipeSelf", targetId)
    reportTrace(hackerId, "[ZERO TRACE] record wiped.")
    return true, ZeroTrace.getTrace(targetId)
end

-- Skim Funds: pay grows with rank.
function ZeroTrace.skim(hackerId)
    local amount = scaledPay(hackerId, SETTINGS.skimPay)
    ZeroTrace.pay(hackerId, amount)
    commitCrime(hackerId, "ZT_Phone_Skim", hackerId)
    reportTrace(hackerId, "[ZERO TRACE] skimmed " .. Contracts.formatMoney(amount) .. " Mew.")
    return true
end

-- Hack Register: the register's day takings, scaled by rank.
function ZeroTrace.hackRegister(hackerId, registerId)
    local amount = scaledPay(hackerId, SETTINGS.registerPay)
    ZeroTrace.pay(hackerId, amount)
    commitCrime(hackerId, "ZT_Biz_HackRegister", registerId or hackerId)
    reportTrace(hackerId, "[ZERO TRACE] register skimmed: " .. Contracts.formatMoney(amount) .. " Mew.")
    return true
end

---@param doorId number
---@return FB2DoorObject|nil
local function findDoor(doorId)
    local manager = inzoi.getB2Manager("FB2EntityManager")
    local door = manager:FindGameObject(toEntityId(doorId))
    if door and door.SetAccessiblePermissionGroup then
        return door
    end
    return nil
end

-- True when the door is set to let nobody through.
-- GetAccessiblePermissionGroup returns a userdata TMap (mode -> group): it can't be indexed
-- or compared to the enum, only read with :Find(mode). IsNobodyAllowDoor() reads it directly.
---@param door FB2DoorObject
---@return boolean
local function isLockedDown(door)
    if door:IsNobodyAllowDoor() then
        return true
    end
    local ok, group = pcall(function()
        return door:GetAccessiblePermissionGroup():Find(door:GetPermissionMode())
    end)
    return ok and group == inzoi.EB1DoorPermissionGroup.Nobody
end

-- Lock Down: locks a door for everyone (a Master Key still opens it).
-- Using it on a door that is already locked by ZeroTrace unlocks it early.
function ZeroTrace.lockDoor(hackerId, doorId)
    local door = doorId and findDoor(doorId)
    if not door then
        notify("[ZERO TRACE] that is not a door you can lock.")
        return false
    end
    -- Read the door itself: the lock is saved with the game, but this table is not.
    if ZeroTrace.lockedDoors[doorId] or isLockedDown(door) then
        door:ResetAccessiblePermissionGroup()
        ZeroTrace.lockedDoors[doorId] = nil
        commitCrime(hackerId, "ZT_Door_LockDown", doorId)
        reportTrace(hackerId, "[ZERO TRACE] door unlocked.")
        return true
    end
    door:SetAccessiblePermissionGroup(inzoi.EB1DoorPermissionGroup.Nobody)
    ZeroTrace.lockedDoors[doorId] = SETTINGS.lockHours
    commitCrime(hackerId, "ZT_Door_LockDown", doorId)
    reportTrace(hackerId, "[ZERO TRACE] door locked down for " .. SETTINGS.lockHours .. " hours.")
    return true
end

-- The game resets door access on its own (e.g. when police respond), so locked
-- doors are re-locked often. Locking an already locked door is harmless.
function ZeroTrace.enforceLocks()
    for doorId in pairs(ZeroTrace.lockedDoors) do
        local door = findDoor(doorId)
        if door then
            door:SetAccessiblePermissionGroup(inzoi.EB1DoorPermissionGroup.Nobody)
        else
            ZeroTrace.lockedDoors[doorId] = nil
        end
    end
end

-- Hourly: count down locked doors, unlock the expired ones, re-lock the rest.
function ZeroTrace.tickDoors()
    for doorId, hours in pairs(ZeroTrace.lockedDoors) do
        if hours <= 1 then
            local door = findDoor(doorId)
            if door then
                door:ResetAccessiblePermissionGroup()
            end
            ZeroTrace.lockedDoors[doorId] = nil
        else
            ZeroTrace.lockedDoors[doorId] = hours - 1
        end
    end
    ZeroTrace.enforceLocks()
end

-- Business talk hacks. The game logs the crime itself (talk interaction), so only report.
function ZeroTrace.talkHack(hackerId, text)
    reportTrace(hackerId, text)
    return true
end

-- The manager of the business where a Zoi currently is, or nil.
---@param entityId number
---@return FB1EntityId|nil
local function bizManagerAt(entityId)
    local zoi = findZoi(entityId)
    if not zoi then
        return nil
    end
    local bizManager = inzoi.getB2Manager("FB2HouseholdBizManager")
    local biz = bizManager:FindHouseholdBizBySiteEntityIdPtr(zoi:GetLocatedSiteId())
    if not biz or not biz.BizManagerEntityId or biz.BizManagerEntityId.Value <= 0 then
        return nil
    end
    return biz.BizManagerEntityId
end

-- Staff hacks: the game only lets a business's manager fire staff or change pay,
-- so the hack runs the vanilla staff command as if the manager had issued it.
---@param hackerId number
---@param employeeId number
---@param command string  vanilla Execute command, e.g. "AdjustHouseholdBizSalaryLevel"
---@param option string   its S1 value, e.g. "Up"
---@param text string     toast text on success
function ZeroTrace.staffHack(hackerId, employeeId, command, option, text)
    local managerId = employeeId and bizManagerAt(employeeId)
    if not managerId or managerId.Value == employeeId then
        notify("[ZERO TRACE] they have no boss to fool here.")
        return false
    end
    local context = inzoi.FB2ScriptContext(managerId, toEntityId(employeeId), inzoi.EB1ScriptReason.None)
    local order = inzoi.FB1Execute()
    order.BaseObject = inzoi.EB1BaseObject.Target
    order.Command = inzoi.EB1ExecuteType[command]
    order.S1 = option
    order.Prob = 1
    inzoi.FB2Script_HouseholdBiz["Execute_" .. command](context, order)
    reportTrace(hackerId, text)
    return true
end

-- Device, door, car and remote hacks. Their effect is a data script on the
-- interaction (FinishScriptIds) or B1; here we only log the crime.
---@param hackerId number
---@param bagId string
---@param targetId number
---@param text string
function ZeroTrace.objectHack(hackerId, bagId, targetId, text)
    commitCrime(hackerId, bagId, targetId or hackerId)
    reportTrace(hackerId, text)
    return true
end

-- Trace cools down while the hacker lies low.
---@param entityId number
function ZeroTrace.coolDown(entityId)
    local record = findRecord(entityId)
    if record and record:GetCrimeScore(CRIME_ID) > 0 then
        record:AddCrimeScore(CRIME_ID, -SETTINGS.coolPerHour)
    end
end

local ADULT_STEPS = { Youth = true, Adult = true, Old = true, Elderly = true }

-- Menu hacks only work against grown-up Zois.
function ZeroTrace.isAdult(entityId)
    local ok, _, data = inzoi.cli.execute("entity.get_character_info entity_id=" .. entityId)
    local step = ok and string.match(data or "", '"growth_step":"(%a+)"')
    return ADULT_STEPS[step or ""] == true
end

-- Plants messages that damage the target's closest friendship (never the hacker's own).
function ZeroTrace.plantMessages(hackerId, targetId)
    local ok, message, data = inzoi.cli.execute("relationships.list owner_id=" .. targetId)
    if not ok then
        return false, message
    end
    local friendId, best
    for id, value in string.gmatch(data or "", '"target_id":(%d+).-"Friendship":{"value":(%-?[%d%.]+)') do
        local otherId, friendship = tonumber(id), tonumber(value)
        if otherId ~= hackerId and friendship > 0 and (not best or friendship > best) then
            friendId, best = otherId, friendship
        end
    end
    if not friendId then
        notify("[ZERO TRACE] no friends to message.")
        return false, "no friends"
    end
    return ZeroTrace.sabotage(hackerId, targetId, friendId)
end

-- Blackmail (talk): they pay up and never want to see you again.
function ZeroTrace.blackmail(hackerId, targetId)
    local amount = scaledPay(hackerId, SETTINGS.blackmailPay)
    ZeroTrace.pay(targetId, -amount)
    ZeroTrace.pay(hackerId, amount)
    lowerRelationship(targetId, hackerId, "Friendship", SETTINGS.blackmailDrop)
    reportTrace(hackerId, "[ZERO TRACE] " .. displayName(targetId) .. " paid "
        .. Contracts.formatMoney(amount) .. " Mew to keep their secrets quiet.")
    return true
end

-- A Zoi's spouse id from the world list (relationship stats don't say who is married).
local function spouseOf(entityId)
    local ok, _, data = inzoi.cli.execute("world.list_characters limit=500")
    if not ok then
        return nil
    end
    local entry = string.match(data or "", '{"entity_id":' .. entityId .. ',[^{}]*}')
    return entry and tonumber(string.match(entry, '"spouse_id":(%d+)')) or nil
end

-- The Zoi's closest romantic partner or spouse (not the hacker), or nil.
local function findPartner(targetId, hackerId)
    local ok, _, data = inzoi.cli.execute("relationships.list owner_id=" .. targetId)
    if not ok then
        return nil
    end
    -- One chunk per relationship: from one "target_id" to the next.
    local text, entries, start = data or "", {}, nil
    for position in string.gmatch(text, '()"target_id":') do
        if start then
            entries[#entries + 1] = string.sub(text, start, position - 1)
        end
        start = position
    end
    if start then
        entries[#entries + 1] = string.sub(text, start)
    end
    local partnerId, partnerName, best
    for _, entry in ipairs(entries) do
        local id = tonumber(string.match(entry, '"target_id":(%d+)'))
        local romance = tonumber(string.match(entry, '"Romance":{"value":(%-?[%d%.]+)')) or 0
        if id and id ~= hackerId and romance > 10 and (not best or romance > best) then
            partnerId, best = id, romance
            partnerName = (string.match(entry, '"first_name":"([^"]*)"') or "") .. " "
                .. (string.match(entry, '"last_name":"([^"]*)"') or "")
        end
    end
    if partnerId then
        return partnerId, partnerName
    end
    -- Spouses of generated households often start with zero romance: use the marriage itself.
    local spouseId = spouseOf(targetId)
    if spouseId and spouseId ~= hackerId then
        return spouseId, displayName(spouseId)
    end
    return nil
end

-- Frame for Cheating (talk): fake texts make their partner think they are cheating.
function ZeroTrace.frameCheating(hackerId, targetId)
    local partnerId, partnerName = findPartner(targetId, hackerId)
    if not partnerId then
        notify("[ZERO TRACE] " .. displayName(targetId) .. " is single. Nobody to fool.")
        return false
    end
    lowerRelationship(partnerId, targetId, "Romance", SETTINGS.cheatingRomanceDrop)
    lowerRelationship(partnerId, targetId, "Friendship", SETTINGS.cheatingFriendDrop)
    reportTrace(hackerId, "[ZERO TRACE] fake texts sent. " .. partnerName
        .. " thinks " .. displayName(targetId) .. " is cheating.")
    return true
end

-- Bubbly (the game's social app) posts our hacks can plant. Rows live in our SNSEventFeed patch.
local SMEAR_POSTS = { "ZT_Smear_Scam", "ZT_Smear_Cheating", "ZT_Smear_PastCrime" }
local BOOST_POST = "ZT_Boost_Fan"
-- FameEvent rows (vanilla): fame points plus a reputation grade and direction.
local SMEAR_FAME_EVENT = "Fame_Middle_Reputation_Negative_High"
local BOOST_FAME_EVENT = "Fame_Middle_Reputation_Positive_High"

-- A Zoi's reputation points, or nil when unknown.
---@param entityId number
---@return number|nil
local function reputationOf(entityId)
    local zoi = findZoi(entityId)
    if not zoi or not inzoi.EB2ComponentType.Fame then
        return nil
    end
    local fame = zoi:GetComponent(inzoi.EB2ComponentType.Fame)
    if not fame then
        return nil
    end
    return tonumber(fame.ReputationPoint)
end

-- A Zoi's fame points, or 0 when unknown.
---@param entityId number
---@return number
local function famePointsOf(entityId)
    local zoi = findZoi(entityId)
    if not zoi or not inzoi.EB2ComponentType.Fame then
        return 0
    end
    local fame = zoi:GetComponent(inzoi.EB2ComponentType.Fame)
    if not fame then
        return 0
    end
    return tonumber(fame.FamePoint) or 0
end

-- Posts on Bubbly about the target and shifts their reputation. Returns rep before, after.
local function bubblyCampaign(targetId, post, fameEvent)
    local before = reputationOf(targetId)
    runExecute("FB2Script_SNS", "AddEventFeed", targetId, targetId, post)
    runExecute("FB2Script_Fame", "ApplyFameEvent", targetId, targetId, fameEvent, 1)
    return before, reputationOf(targetId)
end

local function repChange(before, after)
    if before and after then
        return string.format(" (rep %d -> %d)", math.floor(before + 0.5), math.floor(after + 0.5))
    end
    return ""
end

-- Smear on Bubbly (talk): an anonymous "leak" about the target goes viral; their reputation drops.
-- Famous targets / idols also lose fans via RemoveFan.
function ZeroTrace.smear(hackerId, targetId)
    local post = SMEAR_POSTS[math.random(#SMEAR_POSTS)]
    local ok, before, after = pcall(bubblyCampaign, targetId, post, SMEAR_FAME_EVENT)
    if not ok then
        print("[ZeroTrace] smear: " .. tostring(before))
        notify("[ZERO TRACE] Bubbly's servers bounced the post. Try again later.")
        return false
    end
    local fanNote = ""
    if famePointsOf(targetId) > 0 then
        local fanOk = pcall(runExecute, "FB2Script_Fame", "RemoveFan", targetId, targetId)
        if fanOk then
            fanNote = " Fans are unfollowing!"
        end
    end
    reportTrace(hackerId, "[ZERO TRACE] leak posted on Bubbly. " .. displayName(targetId)
        .. "'s name is trending for all the wrong reasons" .. repChange(before, after) .. "." .. fanNote)
    return true
end

local IDOL_STAGE_BUFFS = {
    "Buff_Idol_StageReady_High",
    "Buff_Idol_StageReady_Mid",
    "Buff_Idol_StageReady_Low",
}
local IDOL_SCANDAL_POSTS = { "SnsFeed_Scandal_Incident", "SnsFeed_Scandal_InsiderRumor", "SnsFeed_Scandal_PastCrime" }

-- Idol Stage Sabotage (phone app -> B2 bridge): strips stage-ready buffs, triggers a
-- Bubbly scandal post, drops reputation, and drains fans via RemoveFan.
function ZeroTrace.sabotageStage(hackerId, targetId)
    local rec = Rank.record(hackerId)
    local need = REQUIRED_RANK.ZT_Idol_Sabotage or 3
    if rec.rank < need then
        notifyTo(hackerId, "[ZERO TRACE] locked: needs rank " .. need .. " (" .. Rank.title(need)
            .. "). You are rank " .. rec.rank .. ".")
        return false
    end
    if not targetId or targetId == hackerId or not ZeroTrace.isAdult(targetId) then
        notifyTo(hackerId, "[ZERO TRACE] pick a nearby adult Zoi / idol to sabotage their stage.")
        return false
    end
    ZeroTrace.playerId = hackerId
    ZeroTrace.pending = nil
    local buffsCleared = 0
    for _, buffId in ipairs(IDOL_STAGE_BUFFS) do
        local ok = inzoi.cli.execute("buff.remove entity_id=" .. targetId .. " buff_id=" .. buffId)
        if ok then
            buffsCleared = buffsCleared + 1
        end
        pcall(runExecute, "FB2Script_Buff", "RemoveBuff", targetId, targetId, buffId)
    end
    local post = IDOL_SCANDAL_POSTS[math.random(#IDOL_SCANDAL_POSTS)]
    local ok, before, after = pcall(bubblyCampaign, targetId, post, SMEAR_FAME_EVENT)
    if not ok then
        local fbOk
        fbOk, before, after = pcall(bubblyCampaign, targetId, "ZT_Smear_Scam", SMEAR_FAME_EVENT)
        if not fbOk then
            before, after = nil, nil
        end
    end
    pcall(runExecute, "FB2Script_Fame", "RemoveFan", targetId, targetId)
    commitCrime(hackerId, "ZT_Talk_Smear", targetId)
    ZeroTrace.addTrace(hackerId, 10) -- 25 (ZT_Talk_Smear) + 10 = 35 total weight
    local prepNote = buffsCleared > 0 and " Stage prep buffs wiped!" or ""
    reportTrace(hackerId, "[ZERO TRACE] stage rig sabotaged! " .. displayName(targetId)
        .. "'s show is tanking on Bubbly" .. repChange(before, after) .. "." .. prepNote .. " Fans bailing.")
    local afterOk, afterErr = pcall(ZeroTrace.afterHack, hackerId, "ZT_Idol_Sabotage", targetId)
    if not afterOk then
        print("[ZeroTrace] sabotageStage afterHack: " .. tostring(afterErr))
    end
    if ZeroTrace.getTrace(hackerId) < 100 then
        pcall(ZeroTrace.startMinigame, hackerId, "ZT_Idol_Sabotage", "STAGE SOUND BOARD")
    end
    return true
end

-- Parked Car phone-trigger fallback result (called from B2/Zoi/ZeroTraceRemote.lua after B1 probe).
-- mode = "drive" (EnterVehicle_Driver succeeded) or "ecu" (remote keyfob/ECU clone fallback).
function ZeroTrace.hijackParkedCarResult(hackerId, carId, mode, carName)
    ZeroTrace.playerId = hackerId
    ZeroTrace.pending = nil
    local label = (carName and carName ~= "") and carName or "parked car"
    if mode == "drive" then
        ZeroTrace.objectHack(hackerId, "ZT_Car_Hijack", carId,
            "[ZERO TRACE] immobilizer bypassed on " .. label .. " — heading to driver seat!")
    else
        local amount = scaledPay(hackerId, SETTINGS.carEcuPay)
        ZeroTrace.pay(hackerId, amount)
        ZeroTrace.objectHack(hackerId, "ZT_Car_Hijack", carId,
            "[ZERO TRACE] " .. label .. " ECU cloned & digital key flipped (+" .. Contracts.formatMoney(amount) .. " Mew).")
    end
    local ok, err = pcall(ZeroTrace.afterHack, hackerId, "ZT_Car_Hijack", carId)
    if not ok then
        print("[ZeroTrace] hijackParkedCar afterHack: " .. tostring(err))
    end
    if ZeroTrace.getTrace(hackerId) < 100 then
        pcall(ZeroTrace.startMinigame, hackerId, "ZT_Car_Hijack", "CAR IMMOBILIZER")
    end
    return true
end

-- Boost on Bubbly (talk): a bot army hypes the target up; their reputation rises.
function ZeroTrace.boost(hackerId, targetId)
    local ok, before, after = pcall(bubblyCampaign, targetId, BOOST_POST, BOOST_FAME_EVENT)
    if not ok then
        print("[ZeroTrace] boost: " .. tostring(before))
        notify("[ZERO TRACE] Bubbly's servers bounced the post. Try again later.")
        return false
    end
    reportTrace(hackerId, "[ZERO TRACE] bot campaign live. Bubbly loves " .. displayName(targetId)
        .. " right now" .. repChange(before, after) .. ".")
    return true
end

-- Tip Off Police (phone): the Zoi you planted evidence on gets reported and picked up.
function ZeroTrace.tipOff(hackerId)
    local rec = Rank.record(hackerId)
    local targetId = rec.lastFramed
    if not targetId or not findRecord(targetId) then
        notify("[ZERO TRACE] plant evidence on someone first, then tip off the police.")
        return false
    end
    for _ = 1, 4 do
        if ZeroTrace.getTrace(targetId) >= 100 then
            break
        end
        commitCrime(targetId, "ZT_Talk_Frame", hackerId)
    end
    inzoi.cli.execute("buff.add entity_id=" .. targetId .. " buff_id=Buff_Witness_Call_Police")
    rec.lastFramed = nil
    commitCrime(hackerId, "ZT_Phone_TipOff", targetId)
    reportTrace(hackerId, "[ZERO TRACE] anonymous tip sent. Police are on their way to "
        .. displayName(targetId) .. ".")
    return true
end

local STUDENT_STEPS = { Child = true, LowTeen = true, HighTeen = true }

local function isStudent(entityId)
    local ok, _, data = inzoi.cli.execute("entity.get_character_info entity_id=" .. entityId)
    if not ok or not data then
        return false
    end
    local step = string.match(data, '"growth_step":"(%a+)"') or string.match(data, '"age_group":"(%a+)"') or ""
    return STUDENT_STEPS[step] == true
end

local function boostStudent(studentId)
    local ok = pcall(runExecute, "FB2Script_School", "AddExamPreparation", studentId, studentId, nil, SETTINGS.gradesPrep)
    pcall(runExecute, "FB2Script_School", "AddExamStudyBonus", studentId, studentId, nil, SETTINGS.gradesBonus)
    return ok
end

-- Hack School Grades (phone or HackerManye app):
-- * If targetId is a specific student Zoi, boosts that student directly.
-- * Otherwise boosts household students first; if none, falls back to nearby lot visitors
--   or known/town students (up to 3) so the hack works for any Zoi!
function ZeroTrace.grades(hackerId, targetId)
    local names = {}
    if targetId and targetId ~= hackerId then
        if not isStudent(targetId) then
            notify("[ZERO TRACE] " .. displayName(targetId) .. " is not a school student.")
            return false
        end
        if boostStudent(targetId) then
            names[#names + 1] = displayName(targetId)
        end
    else
        local seen = {}
        local function scanList(cliCmd, maxCount)
            local ok, _, data = inzoi.cli.execute(cliCmd)
            for entry in string.gmatch(ok and data or "", "{[^{}]*}") do
                if #names >= maxCount then
                    break
                end
                local id = tonumber(string.match(entry, '"entity_id":(%d+)'))
                local age = string.match(entry, '"age_group":"(%a+)"') or string.match(entry, '"growth_step":"(%a+)"') or ""
                if id and not seen[id] and STUDENT_STEPS[age] then
                    seen[id] = true
                    if boostStudent(id) then
                        local first = string.match(entry, '"first_name":"([^"]*)"')
                        names[#names + 1] = (first and first ~= "") and first or displayName(id)
                    end
                end
            end
        end
        -- 1. Household students first
        scanList("household.get_members", 8)
        -- 2. Fallback: nearby students on the current lot
        if #names == 0 then
            scanList("site.get_visitors", 3)
        end
        -- 3. Fallback: students in the town roster
        if #names == 0 then
            scanList("world.list_characters limit=200", 3)
        end
    end
    if #names == 0 then
        notify("[ZERO TRACE] no students found in the school database.")
        return false
    end
    commitCrime(hackerId, "ZT_Phone_Grades", targetId or hackerId)
    reportTrace(hackerId, "[ZERO TRACE] school server patched: " .. table.concat(names, ", ")
        .. " got +" .. SETTINGS.gradesPrep .. " exam prep & study bonus.")
    return true
end

-- True when a Zoi carries an entity tag (vanilla HasEntityTag condition).
local function hasTag(entityId, tag)
    local ok, result = pcall(function()
        local context = inzoi.FB2ScriptContext(toEntityId(entityId), toEntityId(entityId), inzoi.EB1ScriptReason.None)
        local condition = inzoi.FB1Condition()
        condition.BaseObject = inzoi.EB1BaseObject.Self
        condition.Command = inzoi.EB1ConditionType.HasEntityTag
        condition.CompareType = inzoi.EB1CompareType.Equal
        condition.S1 = tag
        return inzoi.FB2Script_Entity.Condition_HasEntityTag(context, condition)
    end)
    return ok and result == true
end

-- Seal Court Records (phone, government): drops the hacker's open charges (the police
-- report and search tags that decide between a trial and a fine on arrest) and any
-- confirmed sentence that has not been served yet. Trace is untouched.
function ZeroTrace.court(hackerId)
    local record = findRecord(hackerId)
    if not record then
        return false
    end
    local charges = 0
    for _, tag in ipairs(WIPE_TAGS) do
        if hasTag(hackerId, tag) then
            charges = charges + 1
            pcall(runExecute, "FB2Script_Entity", "RemoveEntityTag", hackerId, hackerId, tag)
        end
    end
    local sentence = record:HasPendingImprisonment()
    if sentence then
        record:ClearPendingImprisonment()
    end
    if charges == 0 and not sentence then
        notify("[ZERO TRACE] there is no open court case against you.")
        return false
    end
    Rank.record(hackerId).reported = false
    commitCrime(hackerId, "ZT_Phone_Court", hackerId)
    reportTrace(hackerId, "[ZERO TRACE] court file sealed: " .. charges .. " charge(s) dropped"
        .. (sentence and ", sentence cancelled." or "."))
    return true
end

local function activityOf(entityId)
    local ok, _, current = inzoi.cli.execute("interaction.get_current entity_id=" .. entityId)
    return ok and string.match(current or "", '"interaction_bag_id":"([^"]*)"') or "None"
end

-- Camera Feed, second half: "id=Name;id=Name" (from the lot or a B1 scan) -> what they are doing.
-- B1 turns interaction ids into readable names and shows the feed after the hack's own toast.
function ZeroTrace.sendCameraFeed(hackerId, people)
    local lines = {}
    for id, name in string.gmatch(tostring(people or ""), "(%d+)=([^;]*)") do
        local entityId = tonumber(id)
        if entityId and entityId ~= hackerId and #lines < 5 then
            lines[#lines + 1] = name .. "=" .. activityOf(entityId)
        end
    end
    inzoi.message.send_to_client(hackerId, "zt_camfeed", table.concat(lines, ";"))
end

-- Camera Feed (CCTV): lists what nearby Zois are doing; witnesses go blind for a while.
function ZeroTrace.cameraFeed(hackerId, cameraId)
    local people = {}
    local ok, _, data = inzoi.cli.execute("site.get_visitors")
    for entry in string.gmatch(ok and data or "", "{[^{}]*}") do
        local id = string.match(entry, '"entity_id":(%d+)')
        if id then
            people[#people + 1] = id .. "=" .. (string.match(entry, '"first_name":"([^"]*)"') or "?")
        end
    end
    Rank.record(hackerId).ghostHours = SETTINGS.cameraHours
    commitCrime(hackerId, "ZT_Cam_Feed", cameraId or hackerId)
    if #people > 0 then
        ZeroTrace.sendCameraFeed(hackerId, table.concat(people, ";"))
    else
        -- Not on a lot: B1 scans the street around the hacker and sends the names back.
        inzoi.message.send_to_client(hackerId, "zt_camscan", tostring(hackerId))
    end
    reportTrace(hackerId, "[ZERO TRACE] camera feed tapped. Witnesses are blind for "
        .. SETTINGS.cameraHours .. " hours.")
    return true
end

-- Government lots. B1 sends the loaded map's list (world.get_loaded_sites is game-thread
-- only) when a big hack starts; these Dowon ids are the fallback.
ZeroTrace.govSites = {
    "Gangnam_Business_PoliceStation", "Gangnam_Public_Court", "Gangnam_Court1", "Gangnam_RabbitHole_CityHall",
}
local GOV_RANGE = 2500 -- cm around the lot that still counts as "near"

function ZeroTrace.setGovSites(list)
    local sites = {}
    for id in string.gmatch(tostring(list or ""), "[^;,]+") do
        sites[#sites + 1] = id
    end
    if #sites > 0 then
        ZeroTrace.govSites = sites
    end
end

function ZeroTrace.isGovSiteId(siteId)
    for _, pattern in ipairs(GOV_SITE_PATTERNS) do
        if string.find(siteId or "", pattern, 1, true) then
            return true
        end
    end
    return false
end

-- True when the hacker stands on, or within GOV_RANGE of, a police station / court / city hall lot.
function ZeroTrace.atGovSite(hackerId)
    local ok, _, data = inzoi.cli.execute("site.get_visitors")
    if ZeroTrace.isGovSiteId(ok and string.match(data or "", '"site_id":"([^"]*)"') or "") then
        return true
    end
    local zoi = hackerId and findZoi(hackerId)
    if not zoi then
        return false
    end
    local near = false
    pcall(function()
        local location = zoi:GetLocation()
        local siteManager = inzoi.getB2Manager("FB2SiteManager")
        for _, siteId in ipairs(ZeroTrace.govSites) do
            local site = siteManager:FindSiteBySiteId(siteId)
            if site then
                local rel = site:ToRelativeLocation(location)
                local size = site:GetSize()
                if rel.X >= -GOV_RANGE and rel.Y >= -GOV_RANGE
                    and rel.X <= size.X + GOV_RANGE and rel.Y <= size.Y + GOV_RANGE then
                    near = true
                    return
                end
            end
        end
    end)
    return near
end

-- Talk hacks are logged by the game before Lua sees them; take that trace back
-- when the hack was refused (rank too low, wrong place).
function ZeroTrace.refundTalk(hackerId, bagId)
    if TALK[bagId] then
        ZeroTrace.addTrace(hackerId, -(WEIGHTS[bagId] or 0))
    end
end

-- A government hack tripped the firewall: no effect, double trace.
function ZeroTrace.govFail(hackerId, bagId, targetId)
    commitCrime(hackerId, bagId, targetId)
    if not TALK[bagId] then
        commitCrime(hackerId, bagId, targetId)
    end
    local rec = Rank.record(hackerId)
    rec.heat = rec.heat + 1
    local trace = ZeroTrace.getTrace(hackerId)
    if trace >= 100 then
        rec.reported = true
    end
    notify("[ZERO TRACE] FIREWALL TRIPPED! The hack failed and your trace spiked to "
        .. math.min(trace, 100) .. "/100.")
end

-- Phone app state: rank/cred/contract (Rank.toJson) plus the current trace, as one JSON object.
-- Sent with send_to_client, so it reaches the B1 scripts and the HackerManye app.
function ZeroTrace.sendState(entityId)
    local ok, json = pcall(Rank.toJson, entityId)
    if not ok then
        print("[ZeroTrace] state: " .. tostring(json))
        return
    end
    local trace = 0
    pcall(function()
        trace = ZeroTrace.getTrace(entityId)
    end)
    json = '{"trace":' .. math.min(100, math.floor(trace)) .. "," .. string.sub(json, 2)
    inzoi.message.send_to_client(entityId, "zt_state", json)
end

-- Phone app mini-game (timed code match) offered after a big hack succeeds.
-- [hackerId] = { bag, payload, at = real seconds when offered }
ZeroTrace.minigames = {}

-- Difficulty 1-4: heavier hacks and lower ranks get longer codes and less time per pair.
local MINIGAME_WAIT = 60   -- real seconds a pending mini-game stays playable

-- Real-time seconds, or nil when the sandbox has no os.time.
local function nowSeconds()
    local ok, t = pcall(function() return os.time() end)
    return ok and t or nil
end

function ZeroTrace.startMinigame(hackerId, bagId, label)
    local rank = Rank.record(hackerId).rank
    local weight = WEIGHTS[bagId] or 20
    local level = 1 + math.floor(weight / 15) + (rank <= 3 and 1 or 0) - (rank >= 8 and 1 or 0)
    level = math.max(1, math.min(4, level))
    local length = 2 + level
    local seconds = math.floor((2.5 + length * 1.5 + rank * 0.25) * 10) / 10
    local payload = string.format('{"bag":%s,"length":%d,"seconds":%.1f,"label":%s}',
        jsonString(bagId), length, seconds, jsonString(label or "TARGET"))
    ZeroTrace.minigames[hackerId] = { bag = bagId, payload = payload, at = nowSeconds() }
    inzoi.message.send_to_client(hackerId, "zt_minigame", payload)
    -- The phone app only shows when its icon is tapped (and gets no messages while hidden),
    -- so the game waits here and resendMinigame offers it again when the app opens.
    ZeroTrace.notifyTo(hackerId, "[ZERO TRACE] ICE on the " .. (label or "target")
        .. ". Breach it in the HackerManye phone app within " .. MINIGAME_WAIT
        .. " s to scrub trace (or ignore it).")
end

-- The open app asked for state: offer a mini-game that is still waiting to be played.
function ZeroTrace.resendMinigame(hackerId)
    local game = ZeroTrace.minigames[hackerId]
    if not game or game.result or not game.payload then
        return
    end
    local now = nowSeconds()
    if now and game.at and now - game.at > MINIGAME_WAIT then
        ZeroTrace.minigames[hackerId] = nil   -- never played: no bonus, no penalty
        return
    end
    inzoi.message.send_to_client(hackerId, "zt_minigame", game.payload)
end

-- Win: half the hack's trace is scrubbed. Lose: half again as extra trace, +1 heat.
function ZeroTrace.applyMinigame(hackerId, game)
    local amount = math.ceil((WEIGHTS[game.bag] or 0) / 2)
    if game.result == "win" then
        ZeroTrace.addTrace(hackerId, -amount)
        return "CLEAN BREACH: -" .. amount .. " trace."
    end
    local before = ZeroTrace.getTrace(hackerId)
    ZeroTrace.addTrace(hackerId, amount)
    Rank.record(hackerId).heat = Rank.record(hackerId).heat + 1
    if before < 100 and ZeroTrace.getTrace(hackerId) >= 100 then
        commitCrime(hackerId, game.bag, hackerId)
    end
    return "ICE caught you: +" .. amount .. " trace."
end

-- Result from the app ("win"/"lose"/"skip"). The hack has already ended, so it applies now.
function ZeroTrace.minigameResult(hackerId, result, bagId)
    local game = ZeroTrace.minigames[hackerId]
    if not game or (bagId and bagId ~= "" and bagId ~= game.bag) then
        return
    end
    ZeroTrace.minigames[hackerId] = nil
    if result == "skip" then
        return   -- skipped: no bonus, no penalty
    end
    game.result = (result == "win") and "win" or "lose"
    local note = ZeroTrace.applyMinigame(hackerId, game)
    notifyTo(hackerId, "[ZERO TRACE] " .. note .. " Trace " .. math.min(100, ZeroTrace.getTrace(hackerId)) .. "/100.")
    ZeroTrace.sendState(hackerId)
end

-- After a successful hack: heat, XP, contract progress, one toast.
---@param hackerId number
---@param bagId string
---@param targetId number|nil
function ZeroTrace.afterHack(hackerId, bagId, targetId)
    local rec = Rank.record(hackerId)
    local weight = WEIGHTS[bagId] or 0
    local text = ZeroTrace.pending or "[ZERO TRACE] done."
    ZeroTrace.pending = nil
    local notes = {}
    if weight > 0 then
        local before = ZeroTrace.getTrace(hackerId)
        local disguisePct = Stealth.disguiseBonus(hackerId)
        if disguisePct > 0 then
            local saved = math.floor(weight * disguisePct / 100 + 0.5)
            if saved > 0 then
                ZeroTrace.addTrace(hackerId, -saved)
                notes[#notes + 1] = "Disguise -" .. disguisePct .. "% trace."
            end
        end
        if rec.ghostHours > 0 then
            ZeroTrace.addTrace(hackerId, -math.floor(weight / 2))
            notes[#notes + 1] = "Cams blind: half trace."
        elseif rec.heat > SETTINGS.heatFree then
            local factor = math.min(1.5, (rec.heat - SETTINGS.heatFree) * SETTINGS.heatStep)
            local extra = math.floor(weight * factor + 0.5)
            ZeroTrace.addTrace(hackerId, extra)
            notes[#notes + 1] = string.format("HEAT x%.2f.", 1 + factor)
            -- Pushed over the edge by heat: file the report like a normal hack would.
            if before < 100 and ZeroTrace.getTrace(hackerId) >= 100 then
                commitCrime(hackerId, bagId, targetId)
            end
        end
        rec.heat = rec.heat + 1
    end
    local trace = ZeroTrace.getTrace(hackerId)
    if trace >= 100 then
        rec.reported = true
        text = text .. " You were traced! The police are looking for you."
    else
        if weight > 0 then
            text = text .. " Trace " .. trace .. "/100."
            local cred = weight >= 30 and 2 or 1
            rec.hacks = rec.hacks + 1
            local newRank = Rank.reward(hackerId, weight, cred)
            notes[#notes + 1] = "+" .. weight .. " XP."
            if newRank then
                notes[#notes + 1] = "RANK UP: " .. newRank .. " " .. Rank.title(newRank) .. "!"
            end
        end
    end
    local progress = Contracts.onHack(hackerId, bagId, targetId)
    if progress == "step" then
        notes[#notes + 1] = "Job step done."
    elseif progress == "done" then
        local contract = Contracts.finish(hackerId)
        ZeroTrace.pay(hackerId, contract.pay)
        local newRank = Rank.reward(hackerId, contract.xp, contract.cred)
        notes[#notes + 1] = "JOB COMPLETE: +" .. Contracts.formatMoney(contract.pay) .. " Mew, +"
            .. contract.xp .. " XP, +" .. contract.cred .. " cred."
        if newRank then
            notes[#notes + 1] = "RANK UP: " .. newRank .. " " .. Rank.title(newRank) .. "!"
        end
    end
    if #notes > 0 then
        text = text .. " " .. table.concat(notes, " ")
    end
    notify(text)
    ZeroTrace.sendState(hackerId)
end

return ZeroTrace
