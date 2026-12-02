-- ZeroTrace B1 Main (game thread). Toasts are shown by B1/Zoi/ZeroTraceToast.lua;
-- this module runs the countdown for a delayed toast and polls the phone app's command queue.

local Delayed = require("ZeroTraceDelayed")
local App = require("ZeroTraceApp")

local M = {}

function M.on_begin(self)
    print("[ZeroTrace] B1 ready")
end

function M.on_tick(self, dt)
    Delayed.tick(dt)
    App.tick(dt)
end

return M
