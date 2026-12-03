-- Target Sizing Module
-- Handles adjustment of NPC target bounds for visibility/testing

local TargetSizing = {}

TargetSizing.originalSizes = {} -- Storage for original sizes to restore them later

function TargetSizing:isZombieModel(model)
    if not model or not model:IsA("Model") or not model.Parent then
        return false
    end

    local name = string.lower(model.Name)
    if name:find("zombie") or name:find("infected") then
        return true
    end

    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if not humanoid then
        return false
    end

    if model:FindFirstChild("Zombie") or model:FindFirstChild("Infected") then
        return true
    end

    return model.Name == "NPCS" or model.Name == "Male"
end

-- Adjusts the NPC target bounds
function TargetSizing:applyTargetSizing(model, root, config)
    if not self.originalSizes[model] then 
        self.originalSizes[model] = root.Size 
    end
    
    if root.Size ~= config.TARGET_BOX_SIZE then
        root.Size = config.TARGET_BOX_SIZE
    end
    local targetTransparency = config.showTargetBox and 0.85 or 1
    if root.Transparency ~= targetTransparency then
        root.Transparency = targetTransparency -- If showTargetBox is true, you'll see a faint target box
    end
    if not root.CanCollide then
        root.CanCollide = true
    end
end

-- Restores target bounds to their normal size
function TargetSizing:restoreOriginalSize(model, npcManager)
    local data = npcManager:getActiveNPCs()[model]
    local root = data and data.root
    if not root then
        local character = data and data.character
        root = character and npcManager.getRootPart(character) or npcManager.getRootPart(model)
    end
    if root and self.originalSizes[model] then
        root.Size = self.originalSizes[model]
        root.Transparency = 1
        root.CanCollide = false
    end
    self.originalSizes[model] = nil
end

function TargetSizing:restoreRootSize(model, npcManager)
    local data = npcManager:getActiveNPCs()[model]
    local root = data and data.root
    if root and self.originalSizes[model] then
        root.Size = self.originalSizes[model]
        root.Transparency = 1
        root.CanCollide = false
    end
    self.originalSizes[model] = nil
end

function TargetSizing:applyZombieSilentAim(model, root, config)
    if self:isZombieModel(model) and root then
        self:applyTargetSizing(model, root, config)
    end
end

-- Updates target bounds for all NPCs based on config
function TargetSizing:updateAllTargets(npcManager, config)
    if not config.sizingEnabled and not config.silentAimEnabled then
        if next(self.originalSizes) then
            self:cleanup(npcManager)
        end
        return
    end

    for model, data in pairs(npcManager:getActiveNPCs()) do
        if config.sizingEnabled and data.root then
            self:applyTargetSizing(model, data.root, config)
        elseif not config.sizingEnabled and self.originalSizes[model] then
            self:restoreRootSize(model, npcManager)
        end

        if config.silentAimEnabled and not config.sizingEnabled then
            self:applyZombieSilentAim(model, data.root, config)
        end
    end
end

-- Cleanup all adjusted target bounds
function TargetSizing:cleanup(npcManager)
    local models = {}
    for model, _ in pairs(self.originalSizes) do
        models[model] = true
    end
    for model, _ in pairs(models) do
        self:restoreOriginalSize(model, npcManager)
    end
end

return TargetSizing
