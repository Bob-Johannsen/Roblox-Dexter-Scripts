-- removefx.lua
-- Disables ColorCorrection effects.

local function strip(o)
	if o:IsA("ColorCorrectionEffect") then
		o.Enabled = false
	end
end

for _, root in ipairs({ game:GetService("Lighting"), game:GetService("Workspace") }) do
	-- catch anything added later
	root.DescendantAdded:Connect(strip)
	-- process existing
	for _, o in ipairs(root:GetDescendants()) do
		strip(o)
	end
end
