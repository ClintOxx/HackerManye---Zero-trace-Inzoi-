-- ZeroTrace B1 Main (game thread). Toasts are shown by B1/Zoi/ZeroTraceToast.lua;
-- this module only runs the countdown for a delayed toast (returns at once when idle).

local Delayed = require("ZeroTraceDelayed")

local M = {}

function M.on_begin(self)
    print("[ZeroTrace] B1 ready")
end

function M.on_tick(self, dt)
    Delayed.tick(dt)
end

return M
