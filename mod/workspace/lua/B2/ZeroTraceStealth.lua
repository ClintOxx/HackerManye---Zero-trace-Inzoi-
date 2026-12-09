-- HackerManye: Zero Trace — Disguise, Device Distraction & Police Search/Evade (B2 simulation).
local Stealth = {
    distractionUntil = {}, -- [hackerId] = os.time() when nearby distraction ends
    evadeCooldown = {},    -- [hackerId] = os.time() to prevent double-rolling on the same arrest
}

local STEALTH_KEYWORDS = {
    "ZT_Outfit", "ZT_GearE", "ZT_Acc_", "CPEdge_",
    "Hoodie", "Trench", "Gaiter", "Visor", "Shades", "Mask", "Cap",
}

local function safeCli(cmd, params)
    if not inzoi or not inzoi.cli or not inzoi.cli.execute then
        return nil
    end
    local ok, res = pcall(inzoi.cli.execute, cmd, params or {})
    if ok then
        return res
    end
    return nil
end

--- Returns disguise trace-reduction percent (0..35) based on equipped stealth/hacker gear.
---@param hackerId number
---@return number
function Stealth.disguiseBonus(hackerId)
    local res = safeCli("entity.get_character_info", { entity_id = tostring(hackerId) })
    local blob = type(res) == "string" and res or ""
    if type(res) == "table" then
        blob = tostring(res.data or res.message or "")
    end
    local hits = 0
    for i = 1, #STEALTH_KEYWORDS do
        if string.find(blob, STEALTH_KEYWORDS[i], 1, true) then
            hits = hits + 1
        end
    end
    if hits >= 3 then
        return 35
    elseif hits == 2 then
        return 25
    elseif hits == 1 then
        return 15
    end
    return 0
end

--- Activates a 120-second real-time distraction window when a device is overloaded/sabotaged.
---@param hackerId number
function Stealth.triggerDistraction(hackerId)
    Stealth.distractionUntil[hackerId] = os.time() + 120
end

--- True if a hacked device is currently distracting nearby Zois / police.
---@param hackerId number
---@return boolean
function Stealth.isDistracted(hackerId)
    local untilT = Stealth.distractionUntil[hackerId]
    return untilT ~= nil and os.time() < untilT
end

--- Computes total evade chance (0..92) based on hacker rank, disguise, and active distraction.
---@param hackerId number
---@param rank number
---@return number
function Stealth.evadeChance(hackerId, rank)
    local chance = 20 + (rank or 1) * 6
    if Stealth.disguiseBonus(hackerId) > 0 then
        chance = chance + 15
    end
    if Stealth.isDistracted(hackerId) then
        chance = chance + 20
    end
    if chance > 92 then
        chance = 92
    end
    return chance
end

--- Attempts to evade a police search/arrest before the bust lands.
--- Returns true if the hacker slipped away, false if caught.
---@param hackerId number
---@param rank number
---@return boolean, number
function Stealth.tryEvadePolice(hackerId, rank)
    local now = os.time()
    local cd = Stealth.evadeCooldown[hackerId]
    if cd and now < cd then
        return false, 0
    end
    Stealth.evadeCooldown[hackerId] = now + 30

    local chance = Stealth.evadeChance(hackerId, rank)
    local roll = math.random(1, 100)
    if roll <= chance then
        safeCli("interaction.cancel", { entity_id = tostring(hackerId) })
        safeCli("buff.remove", { entity_id = tostring(hackerId), buff_id = "Buff_Witness_Call_Police" })
        return true, chance
    end
    return false, chance
end

return Stealth
