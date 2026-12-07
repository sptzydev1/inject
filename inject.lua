-- Delta / Executor GUI: Medium Square, User Profile, Draggable, Expand, Close
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Hapus GUI lama jika script dijalankan ulang
local existingGui = playerGui:FindFirstChild("MediumProfileExecutorGui")
if existingGui then
	existingGui:Destroy()
end

-- Ukuran default (persegi empat agak sedang) dan ukuran luas
local NORMAL_SIZE = UDim2.fromOffset(380, 260)
local EXPANDED_SIZE = UDim2.fromOffset(540, 360)
local isExpanded = false

-- ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MediumProfileExecutorGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Main Frame (Persegi empat agak sedang)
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

-- Top Bar (Area Drag + Kontrol Luas & Close)
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 42)
topBar.BackgroundColor3 = Color3.fromRGB(30, 33, 41)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 12)
topCorner.Parent = topBar

-- Tutup sudut bawah topBar agar menyatu
local topCover = Instance.new("Frame")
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
titleLabel.Text = "DELTA // USER PANEL"
titleLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
titleLabel.TextSize = 14
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = topBar

-- Helper untuk membuat tombol kontrol di pojok kanan atas
local function createControlButton(name, text, posX, bgColor)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromOffset(30, 26)
	btn.Position = UDim2.new(1, posX, 0.5, -13)
	btn.BackgroundColor3 = bgColor
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(240, 240, 245)
	btn.TextSize = 13
	btn.Font = Enum.Font.GothamBold
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = true
	btn.Parent = topBar

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn

	return btn
end

-- Tombol Luas (Expand / Restore)
local expandBtn = createControlButton("ExpandButton", "⤢", -72, Color3.fromRGB(48, 54, 68))

-- Tombol Close
local closeBtn = createControlButton("CloseButton", "✕", -38, Color3.fromRGB(165, 52, 62))

-- Content Area (Profil User)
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

-- Avatar Card
local avatarFrame = Instance.new("Frame")
avatarFrame.Name = "AvatarFrame"
avatarFrame.Size = UDim2.fromOffset(84, 84)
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

local avatarImage = Instance.new("ImageLabel")
avatarImage.Name = "AvatarImage"
avatarImage.Size = UDim2.new(1, -6, 1, -6)
avatarImage.Position = UDim2.new(0, 3, 0, 3)
avatarImage.BackgroundTransparency = 1
avatarImage.Parent = avatarFrame

local imgCorner = Instance.new("UICorner")
imgCorner.CornerRadius = UDim.new(0, 8)
imgCorner.Parent = avatarImage

-- Ambil foto avatar user secara aman
task.spawn(function()
	local ok, thumbUrl = pcall(function()
		return Players:GetUserThumbnailAsync(
			player.UserId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size150x150
		)
	end)
	if ok and thumbUrl and avatarImage then
		avatarImage.Image = thumbUrl
	end
end)

-- Info Profil User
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
displayNameLabel.Text = player.DisplayName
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
usernameLabel.Text = "@" .. player.Name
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
statusLabel.Text = "Status: Connected • Mode Sedang"
statusLabel.TextColor3 = Color3.fromRGB(95, 215, 145)
statusLabel.TextSize = 12
statusLabel.Font = Enum.Font.GothamMedium
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = infoContainer

-- Panel catatan / detail tambahan yang ikut terlihat lega saat mode Luas
local detailBox = Instance.new("TextLabel")
detailBox.Name = "DetailBox"
detailBox.Size = UDim2.new(1, -32, 1, -118)
detailBox.Position = UDim2.new(0, 16, 0, 110)
detailBox.BackgroundColor3 = Color3.fromRGB(22, 25, 32)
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

-- Fungsi Toggle Luas (Expand / Normal)
expandBtn.MouseButton1Click:Connect(function()
	isExpanded = not isExpanded
	local targetSize = isExpanded and EXPANDED_SIZE or NORMAL_SIZE

	local tween = TweenService:Create(
		mainFrame,
		TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = targetSize }
	)
	tween:Play()

	if isExpanded then
		expandBtn.Text = "⤡"
		statusLabel.Text = "Status: Connected • Mode Luas"
	else
		expandBtn.Text = "⤢"
		statusLabel.Text = "Status: Connected • Mode Sedang"
	end
end)

-- Fungsi Close GUI
closeBtn.MouseButton1Click:Connect(function()
	screenGui:Destroy()
end)

-- Fitur Geser (Drag) pada TopBar (support Mouse & Touch)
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
