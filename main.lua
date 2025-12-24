--!strict

-- Configuration
local CONFIG = {
	TOGGLE_KEY = Enum.KeyCode.X,
	DEFAULT_SPEED = 16,
	BOOSTED_SPEED = 48,
	INVISIBILITY_POSITION = Vector3.new(-25.95, 84, 3537.55),
	-- Premium Colors
	BACKGROUND_COLOR = Color3.fromRGB(11, 11, 13),
	ACCENT_COLOR = Color3.fromRGB(24, 24, 28),
	PRIMARY_COLOR = Color3.fromRGB(0, 160, 255),
	SUCCESS_COLOR = Color3.fromRGB(0, 255, 140),
	DANGER_COLOR = Color3.fromRGB(255, 55, 55),
	TEXT_COLOR = Color3.fromRGB(245, 245, 245),
	-- Encrypted Keys (utilisateur entre la version décryptée)
	ENCRYPTED_KEYS = {
		-- Format: [clé cryptée] = true
		-- Clé décryptée: "ASTRYX-VIP-2024"
		["CXRUOACWSWYEHKN"] = true,
		-- Clé décryptée: "PREMIUM-ACCESS-KEY"
		["TWAVYXUFKPOLWDUJWX"] = true,
		-- Clé décryptée: "FE-SCRIPT-ULTRA"
		["FBAVEUQUZZSSVCQ"] = true,
	}
}

-- Fonction de cryptage (simple XOR + Base64-like)
local function encryptKey(key: string): string
	local encrypted = {}
	local seed = 42 -- Seed de cryptage
	
	for i = 1, #key do
		local char = string.byte(key, i)
		local xorValue = bit32.bxor(char, seed + i) -- XOR avec seed + position
		-- Conversion en caractère imprimable
		local encChar = string.char(65 + (xorValue % 26))
		table.insert(encrypted, encChar)
	end
	
	return table.concat(encrypted)
end

-- Services
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

-- Variables
local player = Players.LocalPlayer
local playerState = {
	isInvisible = false,
	isSpeedBoosted = false,
	originalSpeed = CONFIG.DEFAULT_SPEED,
	keyVerified = false,
	savedServerPos = nil, -- Position sauvegardée
}

-- GUI Elements
local screenGui: ScreenGui
local keyFrame: Frame
local mainFrame: Frame
local toggleButton: TextButton
local speedButton: TextButton
local closeButton: TextButton
local statusLabel: TextLabel 
local statusCircle: Frame

-- Utility Functions
local function setCharacterTransparency(character: Model, transparency: number): ()
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") or descendant:IsA("Decal") then
			descendant.Transparency = transparency
		end
	end
end

local function getHumanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChild("Humanoid") :: Humanoid?
end

-- Notification System
local function showNotification(title: string, message: string, duration: number?)
	duration = duration or 3
	
	local notifGui = Instance.new("ScreenGui")
	notifGui.Name = "NotificationGui"
	notifGui.ResetOnSpawn = false
	notifGui.Parent = player:WaitForChild("PlayerGui")
	
	local notifFrame = Instance.new("Frame")
	notifFrame.Size = UDim2.new(0, 300, 0, 80)
	notifFrame.Position = UDim2.new(1, 10, 0, 20) -- Commence hors écran
	notifFrame.BackgroundColor3 = CONFIG.BACKGROUND_COLOR
	notifFrame.BorderSizePixel = 0
	notifFrame.Parent = notifGui
	
	Instance.new("UICorner", notifFrame).CornerRadius = UDim.new(0, 10)
	local notifStroke = Instance.new("UIStroke", notifFrame)
	notifStroke.Color = CONFIG.PRIMARY_COLOR
	notifStroke.Transparency = 0.5
	notifStroke.Thickness = 2
	
	-- Title
	local notifTitle = Instance.new("TextLabel")
	notifTitle.Size = UDim2.new(1, -20, 0, 25)
	notifTitle.Position = UDim2.new(0, 10, 0, 8)
	notifTitle.Text = title
	notifTitle.BackgroundTransparency = 1
	notifTitle.TextColor3 = CONFIG.PRIMARY_COLOR
	notifTitle.Font = Enum.Font.GothamBold
	notifTitle.TextSize = 11
	notifTitle.TextXAlignment = Enum.TextXAlignment.Left
	notifTitle.Parent = notifFrame
	
	-- Message
	local notifMessage = Instance.new("TextLabel")
	notifMessage.Size = UDim2.new(1, -20, 0, 40)
	notifMessage.Position = UDim2.new(0, 10, 0, 33)
	notifMessage.Text = message
	notifMessage.BackgroundTransparency = 1
	notifMessage.TextColor3 = CONFIG.TEXT_COLOR
	notifMessage.Font = Enum.Font.Gotham
	notifMessage.TextSize = 9
	notifMessage.TextXAlignment = Enum.TextXAlignment.Left
	notifMessage.TextYAlignment = Enum.TextYAlignment.Top
	notifMessage.TextWrapped = true
	notifMessage.Parent = notifFrame
	
	-- Animation d'entrée
	TweenService:Create(notifFrame, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), 
		{Position = UDim2.new(1, -310, 0, 20)}):Play()
	
	-- Animation de sortie
	task.delay(duration, function()
		TweenService:Create(notifFrame, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), 
			{Position = UDim2.new(1, 10, 0, 20)}):Play()
		task.wait(0.5)
		notifGui:Destroy()
	end)
end

local function updateStatusUI()
	if not statusLabel or not statusCircle then return end
	if playerState.isInvisible then
		statusLabel.Text = "SYSTEM: ACTIVE"
		TweenService:Create(statusCircle, TweenInfo.new(0.3), {BackgroundColor3 = CONFIG.SUCCESS_COLOR}):Play()
		TweenService:Create(statusCircle:FindFirstChild("UIStroke"), TweenInfo.new(0.3), {Color = CONFIG.SUCCESS_COLOR, Transparency = 0.4}):Play()
	else
		statusLabel.Text = "SYSTEM: INACTIVE"
		TweenService:Create(statusCircle, TweenInfo.new(0.3), {BackgroundColor3 = CONFIG.DANGER_COLOR}):Play()
		TweenService:Create(statusCircle:FindFirstChild("UIStroke"), TweenInfo.new(0.3), {Color = CONFIG.DANGER_COLOR, Transparency = 0.4}):Play()
	end
end

-- Core FE Logic
local function toggleInvisibility(): ()
	if not playerState.keyVerified then return end
	if not player.Character then return end
	playerState.isInvisible = not playerState.isInvisible
	if playerState.isInvisible then
		local hrp = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return end
		local savedPosition = hrp.CFrame
		
		-- Sauvegarder la position serveur
		playerState.savedServerPos = hrp.Position
		showNotification("POSITION SAVED", string.format("X: %.2f, Y: %.2f, Z: %.2f", 
			playerState.savedServerPos.X, 
			playerState.savedServerPos.Y, 
			playerState.savedServerPos.Z), 3)
		
		player.Character:MoveTo(CONFIG.INVISIBILITY_POSITION)
		task.wait(0.15)
		local seat = Instance.new("Seat")
		seat.Name = "invischair"
		seat.Anchored = false; seat.CanCollide = false; seat.Transparency = 1
		seat.Position = CONFIG.INVISIBILITY_POSITION
		seat.Parent = workspace
		local weld = Instance.new("Weld")
		weld.Part0 = seat
		weld.Part1 = player.Character:FindFirstChild("Torso") or player.Character:FindFirstChild("UpperTorso")
		weld.Parent = seat
		
		task.wait()
		seat.CFrame = savedPosition
		setCharacterTransparency(player.Character, 0.5)
		toggleButton.Text = "BECOME VISIBLE"
		showNotification("INVISIBILITY", "You are now invisible!", 2)
	else
		local invisChair = workspace:FindFirstChild("invischair")
		if invisChair then invisChair:Destroy() end
		if player.Character then setCharacterTransparency(player.Character, 0) end
		toggleButton.Text = "BECOME INVISIBLE"
		showNotification("INVISIBILITY", "You are now visible!", 2)
	end
	updateStatusUI()
end

-- Beta Instant Invisibility (même méthode mais plus rapide)
local function toggleInstantInvisibility(): ()
	if not playerState.keyVerified then return end
	if not player.Character then return end
	playerState.isInvisible = not playerState.isInvisible
	if playerState.isInvisible then
		local hrp = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return end
		local savedPosition = hrp.CFrame
		
		-- Sauvegarder la position serveur
		playerState.savedServerPos = hrp.Position
		showNotification("POSITION SAVED (BETA)", string.format("X: %.2f, Y: %.2f, Z: %.2f", 
			playerState.savedServerPos.X, 
			playerState.savedServerPos.Y, 
			playerState.savedServerPos.Z), 3)
		
		-- Même méthode que l'autre mais plus rapide
		player.Character:MoveTo(CONFIG.INVISIBILITY_POSITION)
		task.wait(0.08) -- Plus rapide (0.08 au lieu de 0.15)
		local seat = Instance.new("Seat")
		seat.Name = "instantinvischair"
		seat.Anchored = false
		seat.CanCollide = false
		seat.Transparency = 1
		seat.Position = CONFIG.INVISIBILITY_POSITION
		seat.Parent = workspace
		local weld = Instance.new("Weld")
		weld.Part0 = seat
		weld.Part1 = player.Character:FindFirstChild("Torso") or player.Character:FindFirstChild("UpperTorso")
		weld.Parent = seat
		
		task.wait()
		seat.CFrame = savedPosition
		setCharacterTransparency(player.Character, 0.5)
		
		betaButton.Text = "VISIBLE (Beta)"
		betaButton.BackgroundColor3 = CONFIG.SUCCESS_COLOR
		showNotification("INSTANT INVISIBILITY", "Beta mode activated!", 2)
	else
		local invisChair = workspace:FindFirstChild("instantinvischair")
		if invisChair then invisChair:Destroy() end
		if player.Character then setCharacterTransparency(player.Character, 0) end
		betaButton.Text = "INSTANT INVIS (Beta)"
		betaButton.BackgroundColor3 = CONFIG.ACCENT_COLOR
		showNotification("INSTANT INVISIBILITY", "Beta mode deactivated!", 2)
	end
	updateStatusUI()
end

local function toggleSpeedBoost(): ()
	if not playerState.keyVerified then return end
	local humanoid = getHumanoid()
	if not humanoid then return end
	playerState.isSpeedBoosted = not playerState.isSpeedBoosted
	if playerState.isSpeedBoosted then
		humanoid.WalkSpeed = CONFIG.BOOSTED_SPEED
		speedButton.Text = "SPEED: ON"
		TweenService:Create(speedButton, TweenInfo.new(0.3), {TextColor3 = CONFIG.SUCCESS_COLOR}):Play()
	else
		humanoid.WalkSpeed = playerState.originalSpeed
		speedButton.Text = "SPEED BOOST"
		TweenService:Create(speedButton, TweenInfo.new(0.3), {TextColor3 = CONFIG.TEXT_COLOR}):Play()
	end
end

-- Main GUI
local function createMainGUI()
	mainFrame = Instance.new("Frame")
	mainFrame.Size = UDim2.new(0, 175, 0, 256) 
	mainFrame.Position = UDim2.new(0.5, -87, 0.5, -128)
	mainFrame.BackgroundColor3 = CONFIG.BACKGROUND_COLOR
	mainFrame.BorderSizePixel = 0
	mainFrame.Active = true
	mainFrame.Draggable = true
	mainFrame.Parent = screenGui

	Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 12)
	local mStroke = Instance.new("UIStroke", mainFrame)
	mStroke.Color = Color3.fromRGB(255, 255, 255)
	mStroke.Transparency = 0.94
	mStroke.Thickness = 1

	-- Title
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, 0, 0, 40)
	titleLabel.Position = UDim2.new(0, 0, 0, 8)
	titleLabel.Text = "FE INVISIBILITY"
	titleLabel.BackgroundTransparency = 1
	titleLabel.TextColor3 = CONFIG.TEXT_COLOR
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextSize = 11
	titleLabel.Parent = mainFrame

	-- Button Style
	local function style(btn: TextButton)
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
		local s = Instance.new("UIStroke", btn)
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Color = Color3.fromRGB(255, 255, 255)
		s.Transparency = 0.9
		
		btn.MouseButton1Down:Connect(function()
			TweenService:Create(btn, TweenInfo.new(0.1, Enum.EasingStyle.Quad), {Size = UDim2.new(1, -28, 0, 34), BackgroundColor3 = Color3.fromRGB(40, 40, 45)}):Play()
			TweenService:Create(s, TweenInfo.new(0.1), {Transparency = 0.6, Color = CONFIG.PRIMARY_COLOR}):Play()
		end)
		btn.MouseButton1Up:Connect(function()
			TweenService:Create(btn, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = UDim2.new(1, -24, 0, 38), BackgroundColor3 = CONFIG.ACCENT_COLOR}):Play()
			TweenService:Create(s, TweenInfo.new(0.3), {Transparency = 0.9, Color = Color3.fromRGB(255, 255, 255)}):Play()
		end)
	end

	toggleButton = Instance.new("TextButton")
	toggleButton.Size = UDim2.new(1, -24, 0, 38)
	toggleButton.Position = UDim2.new(0, 12, 0, 60)
	toggleButton.Text = "BECOME INVISIBLE"
	toggleButton.BackgroundColor3 = CONFIG.ACCENT_COLOR
	toggleButton.TextColor3 = CONFIG.TEXT_COLOR
	toggleButton.Font = Enum.Font.GothamBold
	toggleButton.TextSize = 9
	toggleButton.AutoButtonColor = false
	toggleButton.Parent = mainFrame
	style(toggleButton)

	-- Beta Invisibility Button
	local betaButton = Instance.new("TextButton")
	betaButton.Size = UDim2.new(1, -24, 0, 38)
	betaButton.Position = UDim2.new(0, 12, 0, 108)
	betaButton.Text = "INSTANT INVIS (Beta)"
	betaButton.BackgroundColor3 = CONFIG.ACCENT_COLOR
	betaButton.TextColor3 = CONFIG.TEXT_COLOR
	betaButton.Font = Enum.Font.GothamBold
	betaButton.TextSize = 9
	betaButton.AutoButtonColor = false
	betaButton.Parent = mainFrame
	style(betaButton)

	-- Server Position Checkbox
	local serverPosCheckbox = Instance.new("TextButton")
	serverPosCheckbox.Size = UDim2.new(0, 15, 0, 15)
	serverPosCheckbox.Position = UDim2.new(0, 12, 0, 156)
	serverPosCheckbox.BackgroundColor3 = CONFIG.ACCENT_COLOR
	serverPosCheckbox.Text = ""
	serverPosCheckbox.Parent = mainFrame
	Instance.new("UICorner", serverPosCheckbox).CornerRadius = UDim.new(0, 3)
	
	local serverPosLabel = Instance.new("TextLabel")
	serverPosLabel.Size = UDim2.new(0, 100, 0, 15)
	serverPosLabel.Position = UDim2.new(0, 32, 0, 156)
	serverPosLabel.Text = "Server Pos"
	serverPosLabel.BackgroundTransparency = 1
	serverPosLabel.TextColor3 = CONFIG.TEXT_COLOR
	serverPosLabel.Font = Enum.Font.Gotham
	serverPosLabel.TextSize = 8
	serverPosLabel.TextXAlignment = Enum.TextXAlignment.Left
	serverPosLabel.Parent = mainFrame

	-- Client Position Checkbox
	local clientPosCheckbox = Instance.new("TextButton")
	clientPosCheckbox.Size = UDim2.new(0, 15, 0, 15)
	clientPosCheckbox.Position = UDim2.new(0, 12, 0, 176)
	clientPosCheckbox.BackgroundColor3 = CONFIG.ACCENT_COLOR
	clientPosCheckbox.Text = ""
	clientPosCheckbox.Parent = mainFrame
	Instance.new("UICorner", clientPosCheckbox).CornerRadius = UDim.new(0, 3)
	
	local clientPosLabel = Instance.new("TextLabel")
	clientPosLabel.Size = UDim2.new(0, 100, 0, 15)
	clientPosLabel.Position = UDim2.new(0, 32, 0, 176)
	clientPosLabel.Text = "Client Pos"
	clientPosLabel.BackgroundTransparency = 1
	clientPosLabel.TextColor3 = CONFIG.TEXT_COLOR
	clientPosLabel.Font = Enum.Font.Gotham
	clientPosLabel.TextSize = 8
	clientPosLabel.TextXAlignment = Enum.TextXAlignment.Left
	clientPosLabel.Parent = mainFrame

	-- Server Position Frame
	local serverPosFrame = Instance.new("Frame")
	serverPosFrame.Size = UDim2.new(0, 200, 0, 100)
	serverPosFrame.Position = UDim2.new(0, 20, 0, 250)
	serverPosFrame.BackgroundColor3 = CONFIG.BACKGROUND_COLOR
	serverPosFrame.BorderSizePixel = 0
	serverPosFrame.Active = true
	serverPosFrame.Draggable = true
	serverPosFrame.Visible = false
	serverPosFrame.Parent = screenGui
	Instance.new("UICorner", serverPosFrame).CornerRadius = UDim.new(0, 8)
	
	local serverPosTitle = Instance.new("TextLabel")
	serverPosTitle.Size = UDim2.new(1, 0, 0, 25)
	serverPosTitle.Position = UDim2.new(0, 0, 0, 0)
	serverPosTitle.Text = "SERVER POSITION"
	serverPosTitle.BackgroundTransparency = 1
	serverPosTitle.TextColor3 = CONFIG.TEXT_COLOR
	serverPosTitle.Font = Enum.Font.GothamBold
	serverPosTitle.TextSize = 9
	serverPosTitle.Parent = serverPosFrame
	
	local serverPosText = Instance.new("TextLabel")
	serverPosText.Size = UDim2.new(1, -10, 1, -30)
	serverPosText.Position = UDim2.new(0, 5, 0, 25)
	serverPosText.Text = "X: 0\nY: 0\nZ: 0"
	serverPosText.BackgroundTransparency = 1
	serverPosText.TextColor3 = CONFIG.SUCCESS_COLOR
	serverPosText.Font = Enum.Font.Code
	serverPosText.TextSize = 10
	serverPosText.TextXAlignment = Enum.TextXAlignment.Left
	serverPosText.TextYAlignment = Enum.TextYAlignment.Top
	serverPosText.Parent = serverPosFrame

	-- Client Position Frame
	local clientPosFrame = Instance.new("Frame")
	clientPosFrame.Size = UDim2.new(0, 200, 0, 100)
	clientPosFrame.Position = UDim2.new(0, 240, 0, 250)
	clientPosFrame.BackgroundColor3 = CONFIG.BACKGROUND_COLOR
	clientPosFrame.BorderSizePixel = 0
	clientPosFrame.Active = true
	clientPosFrame.Draggable = true
	clientPosFrame.Visible = false
	clientPosFrame.Parent = screenGui
	Instance.new("UICorner", clientPosFrame).CornerRadius = UDim.new(0, 8)
	
	local clientPosTitle = Instance.new("TextLabel")
	clientPosTitle.Size = UDim2.new(1, 0, 0, 25)
	clientPosTitle.Position = UDim2.new(0, 0, 0, 0)
	clientPosTitle.Text = "CLIENT POSITION"
	clientPosTitle.BackgroundTransparency = 1
	clientPosTitle.TextColor3 = CONFIG.TEXT_COLOR
	clientPosTitle.Font = Enum.Font.GothamBold
	clientPosTitle.TextSize = 9
	clientPosTitle.Parent = clientPosFrame
	
	local clientPosText = Instance.new("TextLabel")
	clientPosText.Size = UDim2.new(1, -10, 1, -30)
	clientPosText.Position = UDim2.new(0, 5, 0, 25)
	clientPosText.Text = "X: 0\nY: 0\nZ: 0"
	clientPosText.BackgroundTransparency = 1
	clientPosText.TextColor3 = CONFIG.PRIMARY_COLOR
	clientPosText.Font = Enum.Font.Code
	clientPosText.TextSize = 10
	clientPosText.TextXAlignment = Enum.TextXAlignment.Left
	clientPosText.TextYAlignment = Enum.TextYAlignment.Top
	clientPosText.Parent = clientPosFrame

	-- Checkbox Logic
	local serverPosEnabled = false
	local clientPosEnabled = false
	
	serverPosCheckbox.MouseButton1Click:Connect(function()
		serverPosEnabled = not serverPosEnabled
		serverPosFrame.Visible = serverPosEnabled
		serverPosCheckbox.BackgroundColor3 = serverPosEnabled and CONFIG.SUCCESS_COLOR or CONFIG.ACCENT_COLOR
	end)
	
	clientPosCheckbox.MouseButton1Click:Connect(function()
		clientPosEnabled = not clientPosEnabled
		clientPosFrame.Visible = clientPosEnabled
		clientPosCheckbox.BackgroundColor3 = clientPosEnabled and CONFIG.PRIMARY_COLOR or CONFIG.ACCENT_COLOR
	end)

	-- Update Positions Loop
	task.spawn(function()
		while task.wait(0.1) do
			if player.Character then
				local hrp = player.Character:FindFirstChild("HumanoidRootPart")
				if hrp then
					-- Server Position (affiche la position sauvegardée si elle existe)
					if playerState.savedServerPos then
						serverPosText.Text = string.format("SAVED POSITION:\nX: %.2f\nY: %.2f\nZ: %.2f", 
							playerState.savedServerPos.X, 
							playerState.savedServerPos.Y, 
							playerState.savedServerPos.Z)
					else
						local serverPos = hrp.Position
						serverPosText.Text = string.format("CURRENT:\nX: %.2f\nY: %.2f\nZ: %.2f", 
							serverPos.X, serverPos.Y, serverPos.Z)
					end
					
					-- Client Position (position de la caméra qui suit le joueur)
					local camera = workspace.CurrentCamera
					if camera and camera.CFrame then
						local clientPos = camera.CFrame.Position
						clientPosText.Text = string.format("X: %.2f\nY: %.2f\nZ: %.2f", clientPos.X, clientPos.Y, clientPos.Z)
					end
				end
			end
		end
	end)

	-- Status Indicator
	statusCircle = Instance.new("Frame")
	statusCircle.Size = UDim2.new(0, 7, 0, 7)
	statusCircle.Position = UDim2.new(0.5, -3.5, 0, 201)
	statusCircle.BackgroundColor3 = CONFIG.DANGER_COLOR
	statusCircle.Parent = mainFrame
	Instance.new("UICorner", statusCircle).CornerRadius = UDim.new(1, 0)
	
	local glowCircle = Instance.new("UIStroke", statusCircle)
	glowCircle.Thickness = 2
	glowCircle.Color = CONFIG.DANGER_COLOR
	glowCircle.Transparency = 0.5

	statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, 0, 0, 15)
	statusLabel.Position = UDim2.new(0, 0, 0, 213)
	statusLabel.Text = "SYSTEM: INACTIVE"
	statusLabel.BackgroundTransparency = 1
	statusLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.TextSize = 7
	statusLabel.Parent = mainFrame

	-- Footer
	local footer = Instance.new("TextLabel")
	footer.Size = UDim2.new(1, 0, 0, 15)
	footer.Position = UDim2.new(0, 0, 1, -20)
	footer.Text = "by Astryx"
	footer.BackgroundTransparency = 1
	footer.TextColor3 = Color3.fromRGB(255, 255, 255)
	footer.TextTransparency = 0.5
	footer.Font = Enum.Font.GothamBold
	footer.TextSize = 6
	footer.Parent = mainFrame
	
	local footGlow = Instance.new("UIStroke", footer)
	footGlow.Color = Color3.fromRGB(255, 255, 255)
	footGlow.Transparency = 0.85
	footGlow.Thickness = 0.4

	-- Close Button
	closeButton = Instance.new("TextButton")
	closeButton.Size = UDim2.new(0, 22, 0, 22)
	closeButton.Position = UDim2.new(1, -28, 0, 8)
	closeButton.Text = "×"
	closeButton.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	closeButton.TextColor3 = CONFIG.TEXT_COLOR
	closeButton.Font = Enum.Font.GothamBold
	closeButton.TextSize = 16
	closeButton.Parent = mainFrame
	Instance.new("UICorner", closeButton).CornerRadius = UDim.new(1, 0)

	-- Astryx Hub Button
	local hubButton = Instance.new("TextButton")
	hubButton.Size = UDim2.new(0, 80, 0, 20)
	hubButton.Position = UDim2.new(1, -110, 0, 10)
	hubButton.Text = "Astryx Hub"
	hubButton.BackgroundColor3 = CONFIG.PRIMARY_COLOR
	hubButton.TextColor3 = CONFIG.TEXT_COLOR
	hubButton.Font = Enum.Font.GothamBold
	hubButton.TextSize = 8
	hubButton.Parent = mainFrame
	Instance.new("UICorner", hubButton).CornerRadius = UDim.new(0, 5)

	-- Connections
	toggleButton.MouseButton1Click:Connect(toggleInvisibility)
	betaButton.MouseButton1Click:Connect(toggleInstantInvisibility)
	closeButton.MouseButton1Click:Connect(function() screenGui:Destroy() end)
	hubButton.MouseButton1Click:Connect(function() createHubGUI() end)
end

-
-- Key System GUI
local function createKeyGUI()
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "ASTRYX_KEY"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = player:WaitForChild("PlayerGui")

	keyFrame = Instance.new("Frame")
	keyFrame.Size = UDim2.new(0, 280, 0, 200)
	keyFrame.Position = UDim2.new(0.5, -140, 0.5, -100)
	keyFrame.BackgroundColor3 = CONFIG.BACKGROUND_COLOR
	keyFrame.BorderSizePixel = 0
	keyFrame.Active = true
	keyFrame.Draggable = true
	keyFrame.Parent = screenGui

	Instance.new("UICorner", keyFrame).CornerRadius = UDim.new(0, 12)
	local keyStroke = Instance.new("UIStroke", keyFrame)
	keyStroke.Color = Color3.fromRGB(255, 255, 255)
	keyStroke.Transparency = 0.94
	keyStroke.Thickness = 1

	-- Title
	local keyTitle = Instance.new("TextLabel")
	keyTitle.Size = UDim2.new(1, 0, 0, 40)
	keyTitle.Position = UDim2.new(0, 0, 0, 8)
	keyTitle.Text = "KEY VERIFICATION"
	keyTitle.BackgroundTransparency = 1
	keyTitle.TextColor3 = CONFIG.TEXT_COLOR
	keyTitle.Font = Enum.Font.GothamBold
	keyTitle.TextSize = 11
	keyTitle.Parent = keyFrame

	-- Status Icon
	local lockIcon = Instance.new("Frame")
	lockIcon.Size = UDim2.new(0, 10, 0, 10)
	lockIcon.Position = UDim2.new(0.5, -5, 0, 60)
	lockIcon.BackgroundColor3 = CONFIG.DANGER_COLOR
	lockIcon.Parent = keyFrame
	Instance.new("UICorner", lockIcon).CornerRadius = UDim.new(1, 0)
	
	local lockStroke = Instance.new("UIStroke", lockIcon)
	lockStroke.Thickness = 3
	lockStroke.Color = CONFIG.DANGER_COLOR
	lockStroke.Transparency = 0.5

	-- Status Text
	local statusText = Instance.new("TextLabel")
	statusText.Size = UDim2.new(1, 0, 0, 20)
	statusText.Position = UDim2.new(0, 0, 0, 75)
	statusText.Text = "LOCKED"
	statusText.BackgroundTransparency = 1
	statusText.TextColor3 = Color3.fromRGB(150, 150, 150)
	statusText.Font = Enum.Font.GothamBold
	statusText.TextSize = 8
	statusText.Parent = keyFrame

	-- Key Input
	local keyInput = Instance.new("TextBox")
	keyInput.Size = UDim2.new(1, -24, 0, 38)
	keyInput.Position = UDim2.new(0, 12, 0, 105)
	keyInput.BackgroundColor3 = CONFIG.ACCENT_COLOR
	keyInput.Text = ""
	keyInput.PlaceholderText = "Enter Key..."
	keyInput.TextColor3 = CONFIG.TEXT_COLOR
	keyInput.PlaceholderColor3 = Color3.fromRGB(100, 100, 100)
	keyInput.Font = Enum.Font.Gotham
	keyInput.TextSize = 10
	keyInput.ClearTextOnFocus = false
	keyInput.Parent = keyFrame
	
	Instance.new("UICorner", keyInput).CornerRadius = UDim.new(0, 8)
	local inputStroke = Instance.new("UIStroke", keyInput)
	inputStroke.Color = Color3.fromRGB(255, 255, 255)
	inputStroke.Transparency = 0.9
	inputStroke.Thickness = 1

	-- Verify Button
	local verifyButton = Instance.new("TextButton")
	verifyButton.Size = UDim2.new(1, -24, 0, 38)
	verifyButton.Position = UDim2.new(0, 12, 0, 153)
	verifyButton.BackgroundColor3 = CONFIG.ACCENT_COLOR
	verifyButton.Text = "VERIFY KEY"
	verifyButton.TextColor3 = CONFIG.TEXT_COLOR
	verifyButton.Font = Enum.Font.GothamBold
	verifyButton.TextSize = 9
	verifyButton.AutoButtonColor = false
	verifyButton.Parent = keyFrame
	
	Instance.new("UICorner", verifyButton).CornerRadius = UDim.new(0, 8)
	local verifyStroke = Instance.new("UIStroke", verifyButton)
	verifyStroke.Color = Color3.fromRGB(255, 255, 255)
	verifyStroke.Transparency = 0.9

	-- Button Animation
	verifyButton.MouseButton1Down:Connect(function()
		TweenService:Create(verifyButton, TweenInfo.new(0.1), {BackgroundColor3 = Color3.fromRGB(40, 40, 45)}):Play()
		TweenService:Create(verifyStroke, TweenInfo.new(0.1), {Transparency = 0.6, Color = CONFIG.PRIMARY_COLOR}):Play()
	end)
	
	verifyButton.MouseButton1Up:Connect(function()
		TweenService:Create(verifyButton, TweenInfo.new(0.2, Enum.EasingStyle.Back), {BackgroundColor3 = CONFIG.ACCENT_COLOR}):Play()
		TweenService:Create(verifyStroke, TweenInfo.new(0.3), {Transparency = 0.9, Color = Color3.fromRGB(255, 255, 255)}):Play()
	end)

	-- Verify Logic
	verifyButton.MouseButton1Click:Connect(function()
		local userKey = keyInput.Text
		local encryptedUserKey = encryptKey(userKey)
		
		-- Vérifie si la clé cryptée correspond
		if CONFIG.ENCRYPTED_KEYS[encryptedUserKey] then
			-- Success
			playerState.keyVerified = true
			statusText.Text = "VERIFIED ✓"
			TweenService:Create(statusText, TweenInfo.new(0.3), {TextColor3 = CONFIG.SUCCESS_COLOR}):Play()
			TweenService:Create(lockIcon, TweenInfo.new(0.3), {BackgroundColor3 = CONFIG.SUCCESS_COLOR}):Play()
			TweenService:Create(lockStroke, TweenInfo.new(0.3), {Color = CONFIG.SUCCESS_COLOR}):Play()
			TweenService:Create(verifyButton, TweenInfo.new(0.3), {BackgroundColor3 = CONFIG.SUCCESS_COLOR}):Play()
			verifyButton.Text = "ACCESS GRANTED"
			
			task.wait(1)
			TweenService:Create(keyFrame, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Size = UDim2.new(0, 0, 0, 0)}):Play()
			task.wait(0.4)
			keyFrame:Destroy()
			createMainGUI()
		else
			-- Failed
			statusText.Text = "INVALID KEY"
			TweenService:Create(statusText, TweenInfo.new(0.2), {TextColor3 = CONFIG.DANGER_COLOR}):Play()
			TweenService:Create(keyInput, TweenInfo.new(0.1), {Position = UDim2.new(0, 8, 0, 105)}):Play()
			task.wait(0.05)
			TweenService:Create(keyInput, TweenInfo.new(0.1), {Position = UDim2.new(0, 16, 0, 105)}):Play()
			task.wait(0.05)
			TweenService:Create(keyInput, TweenInfo.new(0.1), {Position = UDim2.new(0, 12, 0, 105)}):Play()
			task.wait(1)
			statusText.Text = "LOCKED"
			TweenService:Create(statusText, TweenInfo.new(0.3), {TextColor3 = Color3.fromRGB(150, 150, 150)}):Play()
		end
	end)

	-- Footer
	local keyFooter = Instance.new("TextLabel")
	keyFooter.Size = UDim2.new(1, 0, 0, 15)
	keyFooter.Position = UDim2.new(0, 0, 1, -20)
	keyFooter.Text = "by Astryx"
	keyFooter.BackgroundTransparency = 1
	keyFooter.TextColor3 = Color3.fromRGB(255, 255, 255)
	keyFooter.TextTransparency = 0.5
	keyFooter.Font = Enum.Font.GothamBold
	keyFooter.TextSize = 6
	keyFooter.Parent = keyFrame
	
	local keyFootGlow = Instance.new("UIStroke", keyFooter)
	keyFootGlow.Color = Color3.fromRGB(255, 255, 255)
	keyFootGlow.Transparency = 0.85
	keyFootGlow.Thickness = 0.4
end

-- Keyboard Controls
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == CONFIG.TOGGLE_KEY and playerState.keyVerified then
		toggleInvisibility()
	end
end)

-- Initialize
createKeyGUI()

--[[
═══════════════════════════════════════════════════
CLÉS VALIDES (Version décryptée à entrer):
═══════════════════════════════════════════════════
1. ASTRYX-VIP-2024
2. PREMIUM-ACCESS-KEY
3. FE-SCRIPT-ULTRA
═══════════════════════════════════════════════════
COMMENT AJOUTER DE NOUVELLES CLÉS:
═══════════════════════════════════════════════════
Pour ajouter une nouvelle clé:
1. Décide de ta clé décryptée (ex: "MA-NOUVELLE-CLE")
2. Crypte-la avec la fonction encryptKey()
3. Ajoute le résultat crypté dans CONFIG.ENCRYPTED_KEYS

Exemple pour générer une clé cryptée:
print(encryptKey("MA-NOUVELLE-CLE"))
→ Copie le résultat et ajoute-le dans ENCRYPTED_KEYS
═══════════════════════════════════════════════════
]]
