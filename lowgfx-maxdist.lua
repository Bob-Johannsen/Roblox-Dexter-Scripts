-- lowgfx-maxdist.lua
-- Emulates the old DFIntDebugFRMQualityLevelOverride = 1 trick:
-- keep Roblox's native quality slider at MAX (max draw distance / LoD / streaming),
-- while manually stripping the expensive visuals (what quality level 1 used to give).
-- Re-run to refresh; set getgenv().LowGfx = false and re-run to restore.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local env = (getgenv and getgenv()) or _G

-- tear down any previous instance
if env.__LowGfx then
	for _, c in ipairs(env.__LowGfx.conns) do pcall(function() c:Disconnect() end) end
	env.__LowGfx.restore()
	env.__LowGfx = nil
end
if env.LowGfx == false then return end

local CFG = {
	NativeQualityMax = true,   -- try to push the engine slider to 10 (max distance)
	TryFlags = true,           -- attempt setfflag (usually ignored/blocked now)
	Shadows = true,            -- disable shadows
	PostFX = true,             -- disable Bloom/Blur/SunRays/DoF/ColorCorrection
	Particles = true,          -- disable particles/trails/beams/fire/smoke
	Terrain = true,            -- no grass/decoration, flat water
	Materials = true,          -- SmoothPlastic + no reflectance
	TextureStrip = false,      -- also hide Decals/Textures (aggressive)
	Atmosphere = true,         -- remove Atmosphere haze (helps seeing far)
	FogEnd = 1e6,
}

local saved, conns = {}, {}
local function remember(obj, prop)
	saved[#saved + 1] = { obj, prop, obj[prop] }
end
local function set(obj, prop, val)
	local ok, cur = pcall(function() return obj[prop] end)
	if ok and cur ~= val then
		remember(obj, prop)
		pcall(function() obj[prop] = val end)
	end
end

-- 1) Native quality: keep distance maxed -------------------------------
if CFG.NativeQualityMax then
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level21 end)
	pcall(function()
		UserSettings():GetService("UserGameSettings").SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel10
	end)
end

-- 2) Old flags, best effort -------------------------------------------
if CFG.TryFlags and setfflag then
	pcall(setfflag, "DFIntDebugFRMQualityLevelOverride", "1")
end

-- 3) Per-instance stripping --------------------------------------------
local function strip(o)
	if CFG.PostFX and o:IsA("PostEffect") then
		set(o, "Enabled", false)
	elseif CFG.Atmosphere and o:IsA("Atmosphere") then
		set(o, "Density", 0); set(o, "Haze", 0)
	elseif CFG.Particles and (o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam")
		or o:IsA("Fire") or o:IsA("Smoke") or o:IsA("Sparkles")) then
		set(o, "Enabled", false)
	elseif CFG.Materials and o:IsA("BasePart") and not o:IsA("Terrain") then
		set(o, "Reflectance", 0)
	elseif CFG.TextureStrip and (o:IsA("Decal") or o:IsA("Texture")) then
		set(o, "Transparency", 1)
	end
end

if CFG.Shadows then set(Lighting, "GlobalShadows", false) end
set(Lighting, "FogEnd", CFG.FogEnd)
set(Lighting, "FogStart", 0)
set(Lighting, "EnvironmentSpecularScale", 0)
set(Lighting, "EnvironmentDiffuseScale", 0)

if CFG.Terrain then
	local t = Workspace:FindFirstChildOfClass("Terrain")
	if t then
		set(t, "Decoration", false)
		set(t, "WaterReflectance", 0)
		set(t, "WaterWaveSize", 0)
		set(t, "WaterWaveSpeed", 0)
	end
end

-- process existing, in batches so we don't freeze the client
task.spawn(function()
	local n = 0
	for _, root in ipairs({ Lighting, Workspace }) do
		for _, o in ipairs(root:GetDescendants()) do
			strip(o)
			n += 1
			if n % 500 == 0 then RunService.Heartbeat:Wait() end
		end
	end
end)

-- and anything streamed in later
for _, root in ipairs({ Lighting, Workspace }) do
	conns[#conns + 1] = root.DescendantAdded:Connect(function(o)
		task.defer(strip, o)
	end)
end

-- keep the engine slider pinned if the game/user lowers it
if CFG.NativeQualityMax then
	conns[#conns + 1] = RunService.Heartbeat:Connect(function()
		pcall(function()
			local r = settings().Rendering
			if r.QualityLevel ~= Enum.QualityLevel.Level21 then
				r.QualityLevel = Enum.QualityLevel.Level21
			end
		end)
	end)
end

env.__LowGfx = {
	conns = conns,
	restore = function()
		for i = #saved, 1, -1 do
			local s = saved[i]
			pcall(function() s[1][s[2]] = s[3] end)
		end
	end,
}

print("[LowGfx] active - native quality max, visuals stripped. Set getgenv().LowGfx=false and re-run to undo.")
