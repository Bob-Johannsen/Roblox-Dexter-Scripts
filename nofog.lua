local Lighting = game:GetService("Lighting")

Lighting.FogEnd = 100000
Lighting.GlobalShadows = false

for _, v in pairs(Lighting:GetDescendants()) do
    if v:IsA("Atmosphere") then
        v.Parent = nil
    end
end