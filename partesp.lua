-- Standalone Part ESP commands: partesp, partesprange, esptransparency, unpartesp

if _G.PartESPStandalone then
	if type(_G.PartESPStandalone.destroy) == "function" then
		_G.PartESPStandalone.destroy()
	end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local workspace = game:GetService("Workspace")

local executorEnv = {}
pcall(function()
	executorEnv = getgenv()
end)

local cloneref = executorEnv.cloneref
cloneref = type(cloneref) == "function" and cloneref or function(value) return value end

local gethui = executorEnv.gethui
gethui = type(gethui) == "function" and gethui or function() return LocalPlayer:WaitForChild("PlayerGui") end

local function findTable(values, value)
	for index, item in ipairs(values) do
		if item == value then return index end
	end
	return nil
end

local espParts = {}
local adornments = {}
local partConnections = {}
local espTransparency = 0.3
local partEspRange = 0
local originPlayer = LocalPlayer
local descendantConnection
local loopConnection
local originConnection
local characterConnection

local gui
local destroyed = false

local function getRoot(character)
	if not character then return nil end
	return character:FindFirstChild("HumanoidRootPart")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("UpperTorso")
		or character:FindFirstChildWhichIsA("BasePart")
end

local function getOriginPosition()
	if originPlayer and originPlayer.Character then
		local root = getRoot(originPlayer.Character)
		if root then return root.Position end
		local success, pivot = pcall(function()
			return originPlayer.Character:GetPivot()
		end)
		if success then return pivot.Position end
	end
	if LocalPlayer and LocalPlayer.Character then
		local root = getRoot(LocalPlayer.Character)
		if root then return root.Position end
	end
	if workspace.CurrentCamera then
		return workspace.CurrentCamera.CFrame.Position
	end
	return nil
end

local function isWithinRange(part)
	if partEspRange <= 0 then return true end
	local origin = getOriginPosition()
	if not origin then return false end
	return (part.Position - origin).Magnitude <= partEspRange
end

local function removeAdornment(part)
	if adornments[part] then
		adornments[part]:Destroy()
		adornments[part] = nil
	end
	if partConnections[part] then
		partConnections[part]:Disconnect()
		partConnections[part] = nil
	end
end

local function addAdornment(part)
	if not part:IsA("BasePart") or adornments[part] then return end
	if not findTable(espParts, part.Name:lower()) then return end

	local adornment = Instance.new("BoxHandleAdornment")
	adornment.Name = part.Name:lower() .. "_PESP"
	adornment.Parent = part
	adornment.Adornee = part
	adornment.AlwaysOnTop = true
	adornment.ZIndex = 0
	adornment.Size = part.Size
	adornment.Transparency = espTransparency
	adornment.Color = BrickColor.new("Lime green")
	adornment.Visible = isWithinRange(part)
	adornments[part] = adornment
	partConnections[part] = part:GetPropertyChangedSignal("CFrame"):Connect(function()
		if part.Parent and adornments[part] then
			adornment.Visible = isWithinRange(part)
		else
			removeAdornment(part)
		end
	end)
end

local function refresh()
	for part, adornment in pairs(adornments) do
		if not part.Parent then
			removeAdornment(part)
		else
			adornment.Transparency = espTransparency
			adornment.Visible = isWithinRange(part)
		end
	end
end

local function cacheMatches()
	for _, descendant in ipairs(workspace:GetDescendants()) do
		addAdornment(descendant)
	end
end

local function stopLoop()
	if loopConnection then loopConnection:Disconnect() loopConnection = nil end
	if originConnection then originConnection:Disconnect() originConnection = nil end
	if characterConnection then characterConnection:Disconnect() characterConnection = nil end
end

local function updateLoop()
	stopLoop()
	if partEspRange <= 0 then return end

	if originPlayer then
		characterConnection = originPlayer.CharacterAdded:Connect(function()
			task.defer(updateLoop)
		end)
		if originPlayer.Character then
			local root = getRoot(originPlayer.Character)
			if root then
				originConnection = root:GetPropertyChangedSignal("CFrame"):Connect(refresh)
			end
		end
	end

	local nextUpdate = 0
	loopConnection = RunService.Heartbeat:Connect(function()
		local now = tick()
		if now >= nextUpdate then
			nextUpdate = now + 0.1
			refresh()
		end
	end)
end

local function stopEverything()
	if descendantConnection then descendantConnection:Disconnect() descendantConnection = nil end
	stopLoop()
	for part in pairs(adornments) do
		removeAdornment(part)
	end
	espParts = {}
end

local function removeName(name)
	name = tostring(name or ""):lower()
	if name == "" then
		stopEverything()
		return
	end

	local index = findTable(espParts, name)
	if index then table.remove(espParts, index) end
	for part, adornment in pairs(adornments) do
		if adornment.Name == name .. "_PESP" then
			removeAdornment(part)
		end
	end
	if #espParts == 0 then
		stopEverything()
	end
end

local function addName(name)
	name = tostring(name or ""):lower()
	if name == "" then return false, "Usage: partesp [part name]" end
	originPlayer = LocalPlayer
	if not findTable(espParts, name) then
		table.insert(espParts, name)
		cacheMatches()
	end
	refresh()
	updateLoop()
	if not descendantConnection then
		descendantConnection = workspace.DescendantAdded:Connect(function(part)
			if #espParts > 0 then
				addAdornment(part)
			else
				descendantConnection:Disconnect()
				descendantConnection = nil
			end
		end)
	end
	return true, "Tracking part: " .. name
end

local function setTransparency(value)
	local number = tonumber(value)
	if number == nil then
		return false, "Current transparency: " .. tostring(espTransparency)
	end
	number = math.clamp(number, 0, 1)
	espTransparency = number
	refresh()
	return true, "ESP transparency: " .. tostring(number)
end

local function setRange(value)
	local number = tonumber(value)
	if number == nil then
		return false, "Current range: " .. tostring(partEspRange) .. " (0 is unlimited)"
	end
	number = math.max(0, number)
	partEspRange = number
	originPlayer = LocalPlayer
	cacheMatches()
	refresh()
	updateLoop()
	return true, "Part ESP range: " .. tostring(number) .. " (0 is unlimited)"
end

local function notify(title, message)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = message,
			Duration = 3,
		})
	end)
	if gui and gui:FindFirstChild("Status") then
		gui.Status.Text = message
	end
end

local commandNames = {
	{ "esptransparency [number]", "Changes ESP transparency" },
	{ "partesprange [number]", "Changes part ESP range; 0 is unlimited" },
	{ "partesp [part name]", "Highlights matching parts" },
	{ "unpartesp [part name]", "Stops one part name; no name clears all" },
}

local function splitArguments(text)
	local arguments = {}
	for argument in tostring(text):gmatch("%S+") do
		table.insert(arguments, argument)
	end
	return arguments
end

local function execute(rawText)
	if destroyed then return false, "Module destroyed" end
	local text = tostring(rawText or ""):match("^%s*(.-)%s*$")
	text = text:gsub("^;", "", 1)
	local arguments = splitArguments(text)
	local command = table.remove(arguments, 1)
	command = command and command:lower() or ""

	local success, message
	if command == "esptransparency" then
		return setTransparency(arguments[1])
	elseif command == "partesprange" then
		return setRange(arguments[1])
	elseif command == "partesp" then
		return addName(table.concat(arguments, " "))
	elseif command == "unpartesp" or command == "nopartesp" then
		removeName(table.concat(arguments, " "))
		return true, "Part ESP cleared"
	elseif command == "help" then
		return true, "Commands: esptransparency, partesprange, partesp, unpartesp"
	elseif command == "" then
		return false, ""
	end
	return false, "Unknown command: " .. command
end

local prefix = ";"
local keybinds = {}
local KEYBINDS_FILE = "partesp-keybinds.json"

local function saveKeybinds()
	if type(writefile) ~= "function" then return false end
	local saved = {}
	for keyCode, command in pairs(keybinds) do
		saved[keyCode.Name] = command
	end
	local success, encoded = pcall(HttpService.JSONEncode, HttpService, saved)
	if not success then return false end
	local wrote = pcall(writefile, KEYBINDS_FILE, encoded)
	return wrote
end

local function loadKeybinds()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return false end
	local existsSuccess, exists = pcall(isfile, KEYBINDS_FILE)
	if not existsSuccess or not exists then return false end
	local readSuccess, encoded = pcall(readfile, KEYBINDS_FILE)
	if not readSuccess or type(encoded) ~= "string" or encoded == "" then return false end
	local decodeSuccess, saved = pcall(HttpService.JSONDecode, HttpService, encoded)
	if not decodeSuccess or type(saved) ~= "table" then return false end
	for keyName, command in pairs(saved) do
		local keyCode = Enum.KeyCode[keyName]
		if keyCode and type(command) == "string" and command ~= "" then
			keybinds[keyCode] = command
		end
	end
	return true
end

loadKeybinds()

local function createGui()
	local old = gethui():FindFirstChild("StandalonePartESP")
	if old then old:Destroy() end

	local screen = Instance.new("ScreenGui")
	screen.Name = "StandalonePartESP"
	screen.ResetOnSpawn = false
	screen.Parent = cloneref(gethui())
	pcall(function() if syn_protect_gui then syn_protect_gui(screen) end end)

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.Size = UDim2.fromOffset(250, 345)
	holder.Position = UDim2.new(0, 20, 0, 100)
	holder.BackgroundColor3 = Color3.fromRGB(46, 46, 47)
	holder.BorderSizePixel = 0
	holder.Active = true
	holder.Draggable = true
	holder.Parent = screen

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0, 20)
	title.BackgroundColor3 = Color3.fromRGB(36, 36, 37)
	title.BorderSizePixel = 0
	title.Font = Enum.Font.SourceSans
	title.TextSize = 16
	title.Text = "Part ESP"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Parent = holder

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Size = UDim2.fromOffset(20, 20)
	close.Position = UDim2.new(1, -20, 0, 0)
	close.BackgroundColor3 = Color3.fromRGB(36, 36, 37)
	close.BorderSizePixel = 0
	close.Font = Enum.Font.SourceSansBold
	close.TextSize = 16
	close.Text = "X"
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Parent = holder

	local commandBar = Instance.new("TextBox")
	commandBar.Name = "CommandBar"
	commandBar.Size = UDim2.new(1, -10, 0, 25)
	commandBar.Position = UDim2.fromOffset(5, 20)
	commandBar.BackgroundTransparency = 1
	commandBar.BorderSizePixel = 0
	commandBar.Font = Enum.Font.SourceSans
	commandBar.TextSize = 18
	commandBar.TextXAlignment = Enum.TextXAlignment.Left
	commandBar.TextColor3 = Color3.new(1, 1, 1)
	commandBar.PlaceholderText = "Command Bar (" .. prefix .. ")"
	commandBar.ClearTextOnFocus = false
	commandBar.Parent = holder

	local commandList = Instance.new("ScrollingFrame")
	commandList.Name = "Commands"
	commandList.Size = UDim2.new(1, -10, 0, 175)
	commandList.Position = UDim2.fromOffset(5, 45)
	commandList.BackgroundColor3 = Color3.fromRGB(36, 36, 37)
	commandList.BorderSizePixel = 0
	commandList.ScrollBarImageColor3 = Color3.fromRGB(78, 78, 79)
	commandList.ScrollBarThickness = 8
	commandList.CanvasSize = UDim2.new()
	commandList.Parent = holder

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = commandList

	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		commandList.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y)
	end)

	for index, command in ipairs(commandNames) do
		local item = Instance.new("TextButton")
		item.Name = "Command"
		item.LayoutOrder = index
		item.Size = UDim2.new(1, -8, 0, 36)
		item.BackgroundTransparency = 1
		item.BorderSizePixel = 0
		item.Font = Enum.Font.SourceSans
		item.TextSize = 14
		item.TextXAlignment = Enum.TextXAlignment.Left
		item.Text = command[1] .. "\n  " .. command[2]
		item.TextColor3 = Color3.new(1, 1, 1)
		item.AutoButtonColor = false
		item.Parent = commandList
		item.MouseButton1Click:Connect(function()
			commandBar.Text = prefix .. command[1]:gsub(" %[.*%]", "")
			commandBar:CaptureFocus()
		end)
	end

	local keybindFrame = Instance.new("Frame")
	keybindFrame.Name = "KeybindEditor"
	keybindFrame.Size = UDim2.new(1, -10, 0, 100)
	keybindFrame.Position = UDim2.fromOffset(5, 220)
	keybindFrame.BackgroundColor3 = Color3.fromRGB(36, 36, 37)
	keybindFrame.BorderSizePixel = 0
	keybindFrame.Parent = holder

	local keybindTitle = Instance.new("TextLabel")
	keybindTitle.Size = UDim2.new(1, 0, 0, 20)
	keybindTitle.BackgroundTransparency = 1
	keybindTitle.Font = Enum.Font.SourceSansBold
	keybindTitle.TextSize = 14
	keybindTitle.Text = "Keybinds"
	keybindTitle.TextXAlignment = Enum.TextXAlignment.Left
	keybindTitle.TextColor3 = Color3.new(1, 1, 1)
	keybindTitle.Parent = keybindFrame

	local clearKeybindsButton = Instance.new("TextButton")
	clearKeybindsButton.Name = "ClearKeybinds"
	clearKeybindsButton.Size = UDim2.fromOffset(55, 20)
	clearKeybindsButton.Position = UDim2.new(1, -55, 0, 0)
	clearKeybindsButton.BackgroundColor3 = Color3.fromRGB(46, 46, 47)
	clearKeybindsButton.BorderSizePixel = 0
	clearKeybindsButton.Font = Enum.Font.SourceSans
	clearKeybindsButton.TextSize = 12
	clearKeybindsButton.Text = "Clear All"
	clearKeybindsButton.TextColor3 = Color3.new(1, 1, 1)
	clearKeybindsButton.Parent = keybindFrame

	local keyButton = Instance.new("TextButton")
	keyButton.Name = "KeyButton"
	keyButton.Size = UDim2.fromOffset(55, 20)
	keyButton.Position = UDim2.fromOffset(0, 20)
	keyButton.BackgroundColor3 = Color3.fromRGB(46, 46, 47)
	keyButton.BorderSizePixel = 0
	keyButton.Font = Enum.Font.SourceSans
	keyButton.TextSize = 13
	keyButton.Text = "Choose"
	keyButton.TextColor3 = Color3.new(1, 1, 1)
	keyButton.Parent = keybindFrame

	local commandBox = Instance.new("TextBox")
	commandBox.Name = "CommandBox"
	commandBox.Size = UDim2.new(1, -60, 0, 20)
	commandBox.Position = UDim2.fromOffset(60, 20)
	commandBox.BackgroundColor3 = Color3.fromRGB(46, 46, 47)
	commandBox.BorderSizePixel = 0
	commandBox.Font = Enum.Font.SourceSans
	commandBox.TextSize = 13
	commandBox.TextXAlignment = Enum.TextXAlignment.Left
	commandBox.TextColor3 = Color3.new(1, 1, 1)
	commandBox.PlaceholderText = "partesp Head"
	commandBox.Parent = keybindFrame

	local keybindList = Instance.new("ScrollingFrame")
	keybindList.Name = "KeybindList"
	keybindList.Size = UDim2.new(1, 0, 0, 55)
	keybindList.Position = UDim2.fromOffset(0, 45)
	keybindList.BackgroundTransparency = 1
	keybindList.BorderSizePixel = 0
	keybindList.ScrollBarImageColor3 = Color3.fromRGB(78, 78, 79)
	keybindList.ScrollBarThickness = 6
	keybindList.CanvasSize = UDim2.new()
	keybindList.Parent = keybindFrame

	local keybindLayout = Instance.new("UIListLayout")
	keybindLayout.SortOrder = Enum.SortOrder.LayoutOrder
	keybindLayout.Padding = UDim.new(0, 2)
	keybindLayout.Parent = keybindList

	local capturedKeyCode = nil
	local captureConnection

	local function refreshKeybindList()
		for _, child in ipairs(keybindList:GetChildren()) do
			if child:IsA("TextButton") then child:Destroy() end
		end
		local index = 0
		for keyCode, command in pairs(keybinds) do
			index = index + 1
			local item = Instance.new("TextButton")
			item.LayoutOrder = index
			item.Size = UDim2.new(1, -4, 0, 18)
			item.BackgroundTransparency = 1
			item.BorderSizePixel = 0
			item.Font = Enum.Font.SourceSans
			item.TextSize = 12
			item.TextXAlignment = Enum.TextXAlignment.Left
			item.Text = keyCode.Name .. "  " .. command .. "  [remove]"
			item.TextColor3 = Color3.new(1, 1, 1)
			item.Parent = keybindList
			item.MouseButton1Click:Connect(function()
				keybinds[keyCode] = nil
				saveKeybinds()
				refreshKeybindList()
			end)
		end
		keybindList.CanvasSize = UDim2.fromOffset(0, index * 20)
	end

	clearKeybindsButton.MouseButton1Click:Connect(function()
		keybinds = {}
		saveKeybinds()
		refreshKeybindList()
		notify("Keybind", "All keybinds cleared")
	end)

	refreshKeybindList()

	keyButton.MouseButton1Click:Connect(function()
		if captureConnection then captureConnection:Disconnect() end
		keyButton.Text = "Press key"
		captureConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
			capturedKeyCode = input.KeyCode
			keyButton.Text = capturedKeyCode.Name
			captureConnection:Disconnect()
			captureConnection = nil
		end)
	end)

	commandBox.FocusLost:Connect(function(enterPressed)
		if capturedKeyCode and commandBox.Text ~= "" then
			keybinds[capturedKeyCode] = commandBox.Text
			saveKeybinds()
			refreshKeybindList()
			capturedKeyCode = nil
			keyButton.Text = "Choose"
			commandBox.Text = ""
		elseif enterPressed then
			notify("Keybind", "Choose a key, then enter a command")
		end
	end)

	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.Size = UDim2.new(1, -10, 0, 20)
	status.Position = UDim2.fromOffset(5, 320)
	status.BackgroundTransparency = 1
	status.BorderSizePixel = 0
	status.Font = Enum.Font.SourceSans
	status.TextSize = 13
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Text = "Ready"
	status.TextColor3 = Color3.fromRGB(180, 180, 180)
	status.Parent = holder

	commandBar.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			local success, message = execute(commandBar.Text)
			if message ~= "" then notify(success and "Part ESP" or "Part ESP Error", message) end
		end
		commandBar.Text = ""
	end)

	close.MouseButton1Click:Connect(function()
		holder.Visible = false
	end)

	local rightShiftConnection
	rightShiftConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		if UserInputService:GetFocusedTextBox() then return end

		for keyCode, command in pairs(keybinds) do
			if input.KeyCode == keyCode then
				execute(command)
				return
			end
		end

		if input.KeyCode == Enum.KeyCode.Semicolon then
			holder.Visible = true
			commandBar.Text = ""
			commandBar:CaptureFocus()
		elseif input.KeyCode == Enum.KeyCode.RightShift then
			holder.Visible = not holder.Visible
			if holder.Visible then
				commandBar.Text = ""
				commandBar:CaptureFocus()
			end
		end
	end)

	gui = screen
	gui.Destroying:Connect(function()
		if rightShiftConnection then rightShiftConnection:Disconnect() end
	end)
	return screen
end

local playerConnection
local chatConnection
if LocalPlayer then
	playerConnection = LocalPlayer.Chatted:Connect(function(message)
		if message:sub(1, 1) == prefix then
			local success, result = execute(message)
			if result ~= "" then notify(success and "Part ESP" or "Part ESP Error", result) end
		end
	end)
end

createGui()

local API = {}
API.execute = execute
API.add = addName
API.remove = removeName
API.stop = stopEverything
API.setTransparency = setTransparency
API.setRange = setRange
API.refresh = refresh
API.bind = function(keyName, command)
	local keyCode = Enum.KeyCode[keyName]
	if not keyCode then return false, "Unknown key: " .. tostring(keyName) end
	keybinds[keyCode] = tostring(command or "")
	saveKeybinds()
	return true, keyName .. " bound to " .. tostring(command or "")
end
API.unbind = function(keyName)
	local keyCode = Enum.KeyCode[keyName]
	if not keyCode then return false, "Unknown key: " .. tostring(keyName) end
	keybinds[keyCode] = nil
	saveKeybinds()
	return true, keyName .. " unbound"
end
API.clearKeybinds = function()
	keybinds = {}
	saveKeybinds()
	return true, "Keybinds cleared"
end
API.getKeybinds = function()
	local bindings = {}
	for keyCode, command in pairs(keybinds) do
		bindings[keyCode.Name] = command
	end
	return bindings
end
API.getParts = function() return table.clone(espParts) end
API.getTransparency = function() return espTransparency end
API.getRange = function() return partEspRange end
API.destroy = function()
	if destroyed then return end
	destroyed = true
	stopEverything()
	if playerConnection then playerConnection:Disconnect() playerConnection = nil end
	if chatConnection then chatConnection:Disconnect() chatConnection = nil end
	if gui then gui:Destroy() gui = nil end
	if _G.PartESPStandalone == API then _G.PartESPStandalone = nil end
end

_G.PartESPStandalone = API

notify("Part ESP", "RightShift toggles UI; use ;partesp [name]")

return API
