local Walls = {
    trackedHeads = {},
    -- Every model in the workspace that has a Head. It is kept up to date by
    -- events so periodic work never has to walk the whole map.
    candidates = {},
    connections = {}
}

local function isTargetModel(instance, config)
    return instance and instance:IsA("Model") and instance.Name == config.TARGET_NAME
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

    -- The game only shows nametags on teammates, so a nametag means ally. This
    -- is re-checked on every refresh, so switching teams updates by itself.
    if model:FindFirstChildWhichIsA("BillboardGui", true) then
        self:untrackHead(head)
        return
    end

    self.trackedHeads[head] = true
    self:createBoxForHead(head, config)
end

function Walls:addCandidate(part, config)
    if part.Name ~= config.TARGET_PART or not part:IsA("BasePart") then
        return
    end

    local model = part.Parent
    if not model or not model:IsA("Model") then
        return
    end

    self.candidates[model] = true
    self:registerModel(model, config)
end

-- Names are checked here rather than when a model is added, so a model that is
-- renamed to the target name later is still picked up.
function Walls:refreshTrackedTargets(workspace, config)
    for model in pairs(self.candidates) do
        if not model:IsDescendantOf(workspace) then
            self.candidates[model] = nil
        else
            self:registerModel(model, config)
        end
    end
end

function Walls:setupListener(workspace, config)
    -- Watching for the Head covers new spawns as well as heads that stream in
    -- after their model.
    table.insert(self.connections, workspace.DescendantAdded:Connect(function(instance)
        self:addCandidate(instance, config)
    end))

    -- The only full scan: it picks up models that existed before the script ran.
    for _, instance in ipairs(workspace:GetDescendants()) do
        self:addCandidate(instance, config)
    end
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
    for head in pairs(self.trackedHeads) do
        if not head or not head.Parent or not head:IsDescendantOf(workspace) then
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
    self.candidates = {}
    self:destroyAllBoxes()
end

return Walls
