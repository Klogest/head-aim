-- Скрипт для экзекутора. Запускать после входа в игру.
-- E (удерживать) — наведение, Insert — открыть/закрыть GUI.

local environment = getgenv and getgenv() or _G
if environment.HeadAim and environment.HeadAim.Cleanup then
	pcall(environment.HeadAim.Cleanup)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local camera = workspace.CurrentCamera
local connections = {}
local espObjects = {}

local MIN_FOV = 40
local MAX_FOV = 500
local FOV_STEP = 10

local config = {
	FovRadius = 150,
	ShowFov = true,
	WallCheck = true,
	FriendlyFire = false,
	Esp = false,
	EspNames = true,
}

local aiming = false
local cleanedUp = false
local aimKey = Enum.KeyCode.E
local waitingForKey = false
local drawingSupported = Drawing ~= nil and Drawing.new ~= nil
local previousMouseBehavior = Enum.MouseBehavior.Default
local previousMouseIconEnabled = true

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "HeadAimOverlay"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = (gethui and gethui()) or localPlayer:WaitForChild("PlayerGui")

local circle = Instance.new("Frame")
circle.Name = "FOV"
circle.AnchorPoint = Vector2.new(0.5, 0.5)
circle.BackgroundTransparency = 1
circle.BorderSizePixel = 0
circle.ZIndex = 1
circle.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = circle

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 255, 255)
stroke.Thickness = 1
stroke.Transparency = 0.25
stroke.Parent = circle

local main = Instance.new("Frame")
main.Name = "Menu"
main.AnchorPoint = Vector2.new(0.5, 0.5)
main.Position = UDim2.fromScale(0.5, 0.5)
main.Size = UDim2.fromOffset(370, 400)
main.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
main.BorderSizePixel = 0
main.Active = true
main.Draggable = true
main.Visible = false
main.ZIndex = 10
main.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 8)
mainCorner.Parent = main

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(80, 120, 255)
mainStroke.Thickness = 1
mainStroke.Parent = main

local title = Instance.new("TextLabel")
title.Size = UDim2.fromOffset(370, 42)
title.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
title.BorderSizePixel = 0
title.Text = "HEAD AIM  |  INSERT"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 17
title.ZIndex = 11
title.Parent = main

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 8)
titleCorner.Parent = title

local function createText(name, text, position, size, textSize)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.fromRGB(225, 228, 235)
	label.Font = Enum.Font.Gotham
	label.TextSize = textSize or 15
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 11
	label.Parent = main
	return label
end

local function createButton(name, text, position, size)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = position
	button.Size = size
	button.BackgroundColor3 = Color3.fromRGB(48, 52, 64)
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamMedium
	button.TextSize = 14
	button.AutoButtonColor = true
	button.ZIndex = 11
	button.Parent = main

	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 5)
	buttonCorner.Parent = button
	return button
end

createText("FovLabel", "Радиус FOV", UDim2.fromOffset(20, 55), UDim2.fromOffset(150, 32))

local minusButton = createButton("Minus", "-", UDim2.fromOffset(175, 55), UDim2.fromOffset(38, 32))
local plusButton = createButton("Plus", "+", UDim2.fromOffset(312, 55), UDim2.fromOffset(38, 32))

local fovInput = Instance.new("TextBox")
fovInput.Name = "FovInput"
fovInput.Position = UDim2.fromOffset(220, 55)
fovInput.Size = UDim2.fromOffset(85, 32)
fovInput.BackgroundColor3 = Color3.fromRGB(42, 46, 56)
fovInput.BorderSizePixel = 0
fovInput.Text = tostring(config.FovRadius)
fovInput.TextColor3 = Color3.fromRGB(255, 255, 255)
fovInput.Font = Enum.Font.GothamMedium
fovInput.TextSize = 15
fovInput.ClearTextOnFocus = false
fovInput.ZIndex = 11
fovInput.Parent = main

local fovInputCorner = Instance.new("UICorner")
fovInputCorner.CornerRadius = UDim.new(0, 5)
fovInputCorner.Parent = fovInput

local function setFovRadius(value)
	config.FovRadius = math.clamp(math.floor(tonumber(value) or config.FovRadius), MIN_FOV, MAX_FOV)
	fovInput.Text = tostring(config.FovRadius)
end

local function createToggle(name, text, y, configKey, callback)
	createText(name .. "Label", text, UDim2.fromOffset(20, y), UDim2.fromOffset(220, 30))
	local button = createButton(name, "", UDim2.fromOffset(245, y), UDim2.fromOffset(105, 30))

	local function refresh()
		local enabled = config[configKey]
		button.Text = enabled and "ON" or "OFF"
		button.BackgroundColor3 = enabled and Color3.fromRGB(42, 145, 85) or Color3.fromRGB(90, 48, 55)
	end

	table.insert(connections, button.MouseButton1Click:Connect(function()
		config[configKey] = not config[configKey]
		refresh()
		if callback then
			callback(config[configKey])
		end
	end))

	refresh()
	return button
end

createToggle("ShowFov", "Круг FOV", 100, "ShowFov")
createToggle("WallCheck", "Проверка стен", 140, "WallCheck")
createToggle("FriendlyFire", "Friendly Fire (по своим)", 180, "FriendlyFire")
createToggle("Esp", "ESP игроков", 220, "Esp")
createToggle("EspNames", "Имена и дистанция ESP", 260, "EspNames")

createText("AimKeyLabel", "Клавиша аима", UDim2.fromOffset(20, 300), UDim2.fromOffset(220, 30))
local aimKeyButton = createButton("AimKey", aimKey.Name, UDim2.fromOffset(245, 300), UDim2.fromOffset(105, 30))

local hint = createText("Hint", "", UDim2.fromOffset(20, 345), UDim2.fromOffset(330, 40), 13)
hint.TextColor3 = Color3.fromRGB(155, 160, 175)
hint.TextYAlignment = Enum.TextYAlignment.Top

local function refreshAimKey()
	aimKeyButton.Text = waitingForKey and "..." or aimKey.Name
	hint.Text = aimKey.Name .. " — удерживать для наведения\n[ / ] — изменить FOV"
end

refreshAimKey()

local function updateOverlay()
	if not camera then
		return
	end

	local viewport = camera.ViewportSize
	circle.Position = UDim2.fromOffset(viewport.X / 2, viewport.Y / 2)
	circle.Size = UDim2.fromOffset(config.FovRadius * 2, config.FovRadius * 2)
	circle.Visible = config.ShowFov and not main.Visible
end

local function isSameTeam(otherPlayer)
	return localPlayer.Team ~= nil and otherPlayer.Team == localPlayer.Team
end

local function isVisible(character, head)
	if not config.WallCheck then
		return true
	end

	local origin = camera.CFrame.Position
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { localPlayer.Character }
	raycastParams.IgnoreWater = true

	local result = workspace:Raycast(origin, head.Position - origin, raycastParams)
	return result == nil or result.Instance:IsDescendantOf(character)
end

local function getClosestHead()
	local closestHead = nil
	local shortestDistance = config.FovRadius
	local center = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)

	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer ~= localPlayer and (config.FriendlyFire or not isSameTeam(otherPlayer)) then
			local character = otherPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local head = character and character:FindFirstChild("Head")

			if humanoid and humanoid.Health > 0 and head and head:IsA("BasePart") then
				local screenPosition, onScreen = camera:WorldToViewportPoint(head.Position)
				local point = Vector2.new(screenPosition.X, screenPosition.Y)
				local distance = (point - center).Magnitude

				if onScreen and screenPosition.Z > 0 and distance <= shortestDistance and isVisible(character, head) then
					closestHead = head
					shortestDistance = distance
				end
			end
		end
	end

	return closestHead
end

local function clearEsp(otherPlayer)
	local objects = espObjects[otherPlayer]
	if not objects then
		return
	end

	for _, drawing in pairs(objects) do
		pcall(function()
			drawing:Remove()
		end)
	end
	espObjects[otherPlayer] = nil
end

local function updateEsp()
	if not drawingSupported then
		return
	end

	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		local character = otherPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local head = character and character:FindFirstChild("Head")
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local shouldShow = config.Esp
			and otherPlayer ~= localPlayer
			and (config.FriendlyFire or not isSameTeam(otherPlayer))
			and humanoid
			and humanoid.Health > 0
			and head
			and rootPart

		if shouldShow then
			local objects = espObjects[otherPlayer]
			if not objects then
				local box = Drawing.new("Square")
				box.Thickness = 1
				box.Filled = false
				box.Transparency = 1
				box.Color = Color3.fromRGB(255, 65, 65)
				box.Visible = false
				box.ZIndex = 2

				local nameText = Drawing.new("Text")
				nameText.Size = 15
				nameText.Center = true
				nameText.Outline = true
				nameText.Font = 2
				nameText.Color = Color3.fromRGB(255, 255, 255)
				nameText.Visible = false
				nameText.ZIndex = 3

				objects = {
					Box = box,
					Name = nameText,
				}
				espObjects[otherPlayer] = objects
			end

			local topPosition, topOnScreen = camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.7, 0))
			local bottomPosition = camera:WorldToViewportPoint(rootPart.Position - Vector3.new(0, 3, 0))
			local height = math.abs(bottomPosition.Y - topPosition.Y)
			local width = height * 0.55
			local onScreen = topOnScreen and topPosition.Z > 0 and height > 5

			objects.Box.Size = Vector2.new(width, height)
			objects.Box.Position = Vector2.new(topPosition.X - width / 2, topPosition.Y)
			objects.Box.Color = isSameTeam(otherPlayer) and Color3.fromRGB(255, 190, 60) or Color3.fromRGB(255, 65, 65)
			objects.Box.Visible = onScreen

			local localRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
			local distance = localRoot and (rootPart.Position - localRoot.Position).Magnitude or 0
			objects.Name.Text = string.format("%s [%d]", otherPlayer.DisplayName, math.floor(distance))
			objects.Name.Position = Vector2.new(topPosition.X, topPosition.Y - 19)
			objects.Name.Visible = onScreen and config.EspNames
		else
			clearEsp(otherPlayer)
		end
	end

	for otherPlayer in pairs(espObjects) do
		if otherPlayer.Parent ~= Players then
			clearEsp(otherPlayer)
		end
	end
end

local function toggleMenu()
	main.Visible = not main.Visible
	aiming = false

	if main.Visible then
		previousMouseBehavior = UserInputService.MouseBehavior
		previousMouseIconEnabled = UserInputService.MouseIconEnabled
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	else
		UserInputService.MouseBehavior = previousMouseBehavior
		UserInputService.MouseIconEnabled = previousMouseIconEnabled
	end
end

local function cleanup()
	if cleanedUp then
		return
	end
	cleanedUp = true

	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	for otherPlayer in pairs(espObjects) do
		clearEsp(otherPlayer)
	end
	screenGui:Destroy()

	if environment.HeadAim and environment.HeadAim.Gui == screenGui then
		environment.HeadAim = nil
	end
end

table.insert(connections, minusButton.MouseButton1Click:Connect(function()
	setFovRadius(config.FovRadius - FOV_STEP)
end))

table.insert(connections, plusButton.MouseButton1Click:Connect(function()
	setFovRadius(config.FovRadius + FOV_STEP)
end))

table.insert(connections, fovInput.FocusLost:Connect(function()
	setFovRadius(fovInput.Text)
end))

table.insert(connections, aimKeyButton.MouseButton1Click:Connect(function()
	waitingForKey = true
	aiming = false
	refreshAimKey()
end))

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if waitingForKey then
		if input.UserInputType == Enum.UserInputType.Keyboard then
			if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Insert then
				aimKey = input.KeyCode
			end
			waitingForKey = false
			refreshAimKey()
		end
		return
	end

	if input.KeyCode == Enum.KeyCode.Insert and not gameProcessed then
		toggleMenu()
		return
	end

	if gameProcessed then
		return
	end

	if input.KeyCode == aimKey and not main.Visible then
		aiming = true
	elseif input.KeyCode == Enum.KeyCode.LeftBracket then
		setFovRadius(config.FovRadius - FOV_STEP)
	elseif input.KeyCode == Enum.KeyCode.RightBracket then
		setFovRadius(config.FovRadius + FOV_STEP)
	end
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == aimKey then
		aiming = false
	end
end))

table.insert(connections, Players.PlayerRemoving:Connect(clearEsp))

table.insert(connections, RunService.RenderStepped:Connect(function()
	camera = workspace.CurrentCamera
	if not camera then
		return
	end

	if main.Visible then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end

	updateOverlay()

	if aiming and not main.Visible then
		local head = getClosestHead()
		if head then
			camera.CFrame = CFrame.lookAt(camera.CFrame.Position, head.Position)
		end
	end

	updateEsp()
end))

environment.HeadAim = {
	Config = config,
	Gui = screenGui,
	Cleanup = cleanup,
}

updateOverlay()
