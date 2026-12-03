local Players = game:GetService("Players")

local Walls = {
    trackedHeads = {},
    connections = {}
}

local function isEnemyPlayerModel(model)
    local player = Players:GetPlayerFromCharacter(model)
    local localPlayer = Players.LocalPlayer
    if not player or player == localPlayer or not localPlayer then
        return false
    end

    if not localPlayer.Team or not player.Team then
        return true
    end
    return player.Team ~= localPlayer.Team
end

local function isTargetModel(instance, config)
    return instance and instance:IsA("Model") and isEnemyPlayerModel(instance)
end

local function getPlayerRoot(model)
    return model and (model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head"))
end

-- Heads are the canonical tracked parts for both ESP coloring and aim target
-- selection, so every public function in this module maintains that set.
function Walls:destroyAllBoxes()
    for head in pairs(self.trackedHeads) do
        if head and head.Parent then
            local box = head:FindFirstChild("Wall_Box")
            if box then
                box:Destroy()
            end
        end
    end
    self.trackedHeads = {}
end

function Walls:untrackHead(head)
    if not head then
        return
    end

    self.trackedHeads[head] = nil
    local box = head:FindFirstChild("Wall_Box")
    if box then
        box:Destroy()
    end
end

function Walls:createBoxForHead(head, config)
    if not head or not head:IsA("BasePart") or head.Parent == nil then
        return
    end

    -- Reuse existing adornments so toggling Walls does not constantly rebuild
    -- instances for already tracked targets.
    local existing = head:FindFirstChild("Wall_Box")
    if existing and existing:IsA("BoxHandleAdornment") then
        existing.Transparency = config.wallEnabled and config.BOX_TRANSPARENCY or 1
        self.trackedHeads[head] = true
        return
    end

    local box = Instance.new("BoxHandleAdornment")
    box.Name = "Wall_Box"
    box.Size = head.Size + Vector3.new(0.1, 0.1, 0.1)
    box.Adornee = head
    box.AlwaysOnTop = true
    box.ZIndex = 5
    box.Color3 = config.hiddenColor
    box.Transparency = config.wallEnabled and config.BOX_TRANSPARENCY or 1
    box.Visible = true
    box.Parent = head

    self.trackedHeads[head] = true
end

function Walls:registerModel(model, config)
    if not isTargetModel(model, config) then
        return
    end

    local head = model:FindFirstChild(config.TARGET_PART)
    if not head or not head:IsA("BasePart") then
        return
    end

    self.trackedHeads[head] = true
    self:createBoxForHead(head, config)
end

function Walls:refreshTrackedTargets(workspace, config)
    local originCharacter = Players.LocalPlayer and Players.LocalPlayer.Character
    local originRoot = originCharacter and getPlayerRoot(originCharacter)
    local origin = originRoot and originRoot.Position
        or (workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position)

    for head in pairs(self.trackedHeads) do
        if not head or not head.Parent or not isEnemyPlayerModel(head.Parent) then
            if head then
                local box = head:FindFirstChild("Wall_Box")
                if box then
                    box:Destroy()
                end
            end
            self.trackedHeads[head] = nil
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= Players.LocalPlayer and player.Character and isEnemyPlayerModel(player.Character) then
            local root = getPlayerRoot(player.Character)
            local inRange = true
            if origin and root then
                inRange = (root.Position - origin).Magnitude <= (config.MAX_PLAYER_DISTANCE or 3000)
            end
            if inRange then
                self:registerModel(player.Character, config)
            end
        end
    end
end

function Walls:setupListener(workspace, config)
    local function watchPlayer(player)
        table.insert(self.connections, player.CharacterAdded:Connect(function(character)
            task.delay(0.25, function()
                if not config.isUnloaded and isEnemyPlayerModel(character) then
                    self:registerModel(character, config)
                end
            end)
        end))

        if player.Character then
            self:registerModel(player.Character, config)
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        watchPlayer(player)
    end

    table.insert(self.connections, Players.PlayerAdded:Connect(watchPlayer))
end

function Walls:setWallEnabled(enabled, config)
    config.wallEnabled = enabled

    for head in pairs(self.trackedHeads) do
        if head and head.Parent then
            local box = head:FindFirstChild("Wall_Box")
            if box then
                box.Transparency = enabled and config.BOX_TRANSPARENCY or 1
            end
        else
            self.trackedHeads[head] = nil
        end
    end
end

function Walls:updateColors(camera, workspace, localPlayer, config)
    if not camera then
        return
    end

    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
    raycastParams.FilterDescendantsInstances = {}
    if localPlayer and localPlayer.Character then
        table.insert(raycastParams.FilterDescendantsInstances, localPlayer.Character)
    end

    -- Colors are refreshed by raycasting from the camera to each tracked head.
    -- The box stays hidden for ragdolled/dead models that expose constraints.
    local cameraPosition = camera.CFrame.Position
    local processed = 0
    local maxPerStep = config.MAX_COLOR_TARGETS_PER_STEP or 12
    for head in pairs(self.trackedHeads) do
        if processed >= maxPerStep then
            break
        end
        if not head or not head.Parent or not head:IsDescendantOf(workspace) or not isEnemyPlayerModel(head.Parent) then
            self.trackedHeads[head] = nil
        else
            local model = head.Parent
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            if model:FindFirstChildWhichIsA("BallSocketConstraint", true)
                or not humanoid or humanoid.Health <= 0 or humanoid:GetState() == Enum.HumanoidStateType.Dead then
                local hiddenBox = head:FindFirstChild("Wall_Box")
                if hiddenBox then
                    hiddenBox.Visible = false
                end
                self.trackedHeads[head] = nil
            else
                local box = head:FindFirstChild("Wall_Box")
                if not box then
                    self:createBoxForHead(head, config)
                    box = head:FindFirstChild("Wall_Box")
                end

                if box then
                    local result = workspace:Raycast(cameraPosition, head.Position - cameraPosition, raycastParams)
                    local isVisible = not result or result.Instance:IsDescendantOf(model)
                    box.Visible = true
                    box.Color3 = isVisible and config.visibleColor or config.hiddenColor
                    box.Transparency = config.wallEnabled and config.BOX_TRANSPARENCY or 1
                    processed = processed + 1
                end
            end
        end
    end
end

function Walls:cleanup()
    for _, connection in ipairs(self.connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    self.connections = {}
    self:destroyAllBoxes()
end

return Walls
