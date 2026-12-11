-- Loop FullBright
-- Run once to apply continuously, run again to restore the previous lighting settings.

local env = (getgenv and getgenv()) or _G
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local state = env.__DexterFullBrightState
if not state then
	state = {
		original = nil,
		mode = nil,
		loopConnection = nil,
	}
	env.__DexterFullBrightState = state
end

local function captureLighting()
	return {
		Brightness = Lighting.Brightness,
		ClockTime = Lighting.ClockTime,
		FogEnd = Lighting.FogEnd,
		FogStart = Lighting.FogStart,
		GlobalShadows = Lighting.GlobalShadows,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
	}
end

local function restoreLighting()
	if not state.original then
		return
	end

	for property, value in pairs(state.original) do
		pcall(function()
			Lighting[property] = value
		end)
	end

	state.original = nil
	state.mode = nil
end

local function stopLoop()
	if state.loopConnection then
		state.loopConnection:Disconnect()
		state.loopConnection = nil
	end
end

if state.mode == "loop" then
	stopLoop()
	restoreLighting()
	return
end

stopLoop()
if not state.original then
	state.original = captureLighting()
end

Lighting.Brightness = 2
Lighting.ClockTime = 14
Lighting.FogEnd = 100000
Lighting.GlobalShadows = false
pcall(function() Lighting.Ambient = Color3.new(1, 1, 1) end)
pcall(function() Lighting.OutdoorAmbient = Color3.new(1, 1, 1) end)

-- Only these two properties are reapplied every frame.
-- Fog and shadow settings are applied once above and left untouched.
state.loopConnection = RunService.RenderStepped:Connect(function()
	Lighting.Brightness = 2
	Lighting.ClockTime = 14
end)

state.mode = "loop"
