--!strict
-- Phones and tablets stay sideways (brother A 2026-12-09: "lock rotates to horizontals"). Turning the phone over
-- still flips between the two sideways ways; it never goes tall.
local Players = game:GetService("Players")

local gui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
gui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
