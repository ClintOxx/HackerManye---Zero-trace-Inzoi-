-- ZeroTrace B1: one delayed toast, shared by the bound toast script (which sets it)
-- and B1 Main (whose on_tick counts it down and shows it).

local Delayed = {
    seconds = nil,
    text = nil,
}

function Delayed.show(text)
    text = string.gsub(tostring(text or ""), '"', "'")
    print("[ZeroTrace] toast: " .. text)
    -- Long texts (contracts, camera feed) stay up longer.
    local lifetime = math.min(14, 6 + math.floor(#text / 30))
    inzoi.cli.execute('toast.show message="' .. text .. '" lifetime=' .. lifetime .. ' immediate=true')
end

function Delayed.later(text, seconds)
    Delayed.text, Delayed.seconds = text, seconds
end

function Delayed.tick(dt)
    if not Delayed.seconds then
        return
    end
    Delayed.seconds = Delayed.seconds - (tonumber(dt) or 0)
    if Delayed.seconds <= 0 then
        local text = Delayed.text
        Delayed.seconds, Delayed.text = nil, nil
        Delayed.show(text)
    end
end

return Delayed
