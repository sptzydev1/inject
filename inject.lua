local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local guiParent = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui")

local oldGui = guiParent:FindFirstChild("MediumProfilePanel")
if oldGui then
	oldGui:Destroy()
end

local NORMAL_SIZE = UDim2.new(0, 380, 0, 260)
local EXPANDED_SIZE = UDim2.new(0, 540, 0, 360)
local isExpanded = false

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MediumProfilePanel"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = guiParent

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = NORMAL_SIZE
mainFrame.Position = UDim2.new(0.5, -190, 0.5, -130)
mainFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(55, 60, 75)
mainStroke.Thickness = 1.2
mainStroke.Parent = mainFrame

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 42)
topBar.BackgroundColor3 = Color3.fromRGB(30, 33, 41)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 12)
topCorner.Parent = topBar

local topCover = Instance.new("Frame")
topCover.Name = "TopCover"
topCover.Size = UDim2.new(1, 0, 0, 12)
topCover.Position = UDim2.new(0, 0, 1, -12)
topCover.BackgroundColor3 = Color3.fromRGB(30, 33, 41)
topCover.BorderSizePixel = 0
topCover.Parent = topBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "TitleLabel"
titleLabel.Size = UDim2.new(1, -110, 1, 0)
titleLabel.Position = UDim2.new(0, 14, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = "USER PROFILE PANEL"
titleLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
titleLabel.TextSize = 14
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = topBar

local function createControlButton(name, text, posX, bgColor)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.new(0, 32, 0, 26)
	btn.Position = UDim2.new(1, posX, 0.5, -13)
	btn.BackgroundColor3 = bgColor
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(240, 240, 245)
	btn.TextSize = 13
	btn.Font = Enum.Font.GothamBold
	btn.BorderSizePixel = 0
	btn.Parent = topBar

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn

	return btn
end

local expandBtn = createControlButton("ExpandButton", "LUAS", -78, Color3.fromRGB(48, 54, 68))
local closeBtn = createControlButton("CloseButton", "X", -40, Color3.fromRGB(165, 52, 62))

local contentFrame = Instance.new("Frame")
contentFrame.Name = "ContentFrame"
contentFrame.Size = UDim2.new(1, -24, 1, -56)
contentFrame.Position = UDim2.new(0, 12, 0, 48)
contentFrame.BackgroundColor3 = Color3.fromRGB(28, 31, 39)
contentFrame.BorderSizePixel = 0
contentFrame.Parent = mainFrame

local contentCorner = Instance.new("UICorner")
contentCorner.CornerRadius = UDim.new(0, 10)
contentCorner.Parent = contentFrame

local contentStroke = Instance.new("UIStroke")
contentStroke.Color = Color3.fromRGB(45, 50, 62)
contentStroke.Thickness = 1
contentStroke.Parent = contentFrame

local avatarFrame = Instance.new("Frame")
avatarFrame.Name = "AvatarFrame"
avatarFrame.Size = UDim2.new(0, 84, 0, 84)
avatarFrame.Position = UDim2.new(0, 16, 0, 16)
avatarFrame.BackgroundColor3 = Color3.fromRGB(38, 42, 53)
avatarFrame.BorderSizePixel = 0
avatarFrame.Parent = contentFrame

local avatarCorner = Instance.new("UICorner")
avatarCorner.CornerRadius = UDim.new(0, 10)
avatarCorner.Parent = avatarFrame

local avatarStroke = Instance.new("UIStroke")
avatarStroke.Color = Color3.fromRGB(85, 130, 255)
avatarStroke.Thickness = 1.5
avatarStroke.Parent = avatarFrame

local avatarBadge = Instance.new("TextLabel")
avatarBadge.Name = "AvatarBadge"
avatarBadge.Size = UDim2.new(1, 0, 1, 0)
avatarBadge.BackgroundTransparency = 1
avatarBadge.Text = string.sub(tostring(player.Name), 1, 2):upper()
avatarBadge.TextColor3 = Color3.fromRGB(130, 180, 255)
avatarBadge.TextSize = 24
avatarBadge.Font = Enum.Font.GothamBold
avatarBadge.Parent = avatarFrame

local infoContainer = Instance.new("Frame")
infoContainer.Name = "InfoContainer"
infoContainer.Size = UDim2.new(1, -120, 0, 96)
infoContainer.Position = UDim2.new(0, 112, 0, 14)
infoContainer.BackgroundTransparency = 1
infoContainer.Parent = contentFrame

local displayNameLabel = Instance.new("TextLabel")
displayNameLabel.Name = "DisplayNameLabel"
displayNameLabel.Size = UDim2.new(1, 0, 0, 24)
displayNameLabel.Position = UDim2.new(0, 0, 0, 0)
displayNameLabel.BackgroundTransparency = 1
displayNameLabel.Text = tostring(player.DisplayName)
displayNameLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
displayNameLabel.TextSize = 17
displayNameLabel.Font = Enum.Font.GothamBold
displayNameLabel.TextXAlignment = Enum.TextXAlignment.Left
displayNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
displayNameLabel.Parent = infoContainer

local usernameLabel = Instance.new("TextLabel")
usernameLabel.Name = "UsernameLabel"
usernameLabel.Size = UDim2.new(1, 0, 0, 20)
usernameLabel.Position = UDim2.new(0, 0, 0, 24)
usernameLabel.BackgroundTransparency = 1
usernameLabel.Text = "@" .. tostring(player.Name)
usernameLabel.TextColor3 = Color3.fromRGB(155, 165, 185)
usernameLabel.TextSize = 13
usernameLabel.Font = Enum.Font.GothamMedium
usernameLabel.TextXAlignment = Enum.TextXAlignment.Left
usernameLabel.TextTruncate = Enum.TextTruncate.AtEnd
usernameLabel.Parent = infoContainer

local userIdLabel = Instance.new("TextLabel")
userIdLabel.Name = "UserIdLabel"
userIdLabel.Size = UDim2.new(1, 0, 0, 20)
userIdLabel.Position = UDim2.new(0, 0, 0, 46)
userIdLabel.BackgroundTransparency = 1
userIdLabel.Text = "User ID: " .. tostring(player.UserId)
userIdLabel.TextColor3 = Color3.fromRGB(125, 175, 255)
userIdLabel.TextSize = 13
userIdLabel.Font = Enum.Font.Gotham
userIdLabel.TextXAlignment = Enum.TextXAlignment.Left
userIdLabel.Parent = infoContainer

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.Size = UDim2.new(1, 0, 0, 20)
statusLabel.Position = UDim2.new(0, 0, 0, 68)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "Status: Aktif • Mode Sedang"
statusLabel.TextColor3 = Color3.fromRGB(95, 215, 145)
statusLabel.TextSize = 12
statusLabel.Font = Enum.Font.GothamMedium
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = infoContainer

local detailBox = Instance.new("TextLabel")
detailBox.Name = "DetailBox"
detailBox.Size = UDim2.new(1, -32, 1, -118)
detailBox.Position = UDim2.new(0, 16, 0, 110)
detailBox.BackgroundColor3 = Color3.fromRGB(22, 25, 32)
detailBox.BorderSizePixel = 0
detailBox.Text = "  Account Age: " .. tostring(player.AccountAge) .. " hari  |  Locale: " .. tostring(player.LocaleId)
detailBox.TextColor3 = Color3.fromRGB(185, 192, 208)
detailBox.TextSize = 12
detailBox.Font = Enum.Font.Gotham
detailBox.TextXAlignment = Enum.TextXAlignment.Left
detailBox.TextWrapped = true
detailBox.Parent = contentFrame

local detailCorner = Instance.new("UICorner")
detailCorner.CornerRadius = UDim.new(0, 8)
detailCorner.Parent = detailBox

expandBtn.MouseButton1Click:Connect(function()
	isExpanded = not isExpanded
	local targetSize = isExpanded and EXPANDED_SIZE or NORMAL_SIZE

	pcall(function()
		TweenService:Create(
			mainFrame,
			TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = targetSize }
		):Play()
	end)

	if not isExpanded then
		mainFrame.Size = NORMAL_SIZE
	end

	expandBtn.Text = isExpanded and "KECIL" or "LUAS"
	statusLabel.Text = isExpanded and "Status: Aktif • Mode Luas" or "Status: Aktif • Mode Sedang"
end)

closeBtn.MouseButton1Click:Connect(function()
	screenGui:Destroy()
end)

local dragging = false
local dragInput = nil
local dragStart = Vector2.zero
local startPos = UDim2.new()

local function updateDrag(input)
	local delta = input.Position - dragStart
	mainFrame.Position = UDim2.new(
		startPos.X.Scale,
		startPos.X.Offset + delta.X,
		startPos.Y.Scale,
		startPos.Y.Offset + delta.Y
	)
end

topBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position

		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

topBar.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and input == dragInput then
		updateDrag(input)
	end
end)
