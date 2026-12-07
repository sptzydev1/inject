local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
if not player then
	warn("Script harus dijalankan sebagai LocalScript atau melalui Executor!")
	return
end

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

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 42)
topBar.BackgroundColor3 = Color3.fromRGB(30, 33, 41)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 12)
topCorner.Parent = topBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -120, 1, 0)
titleLabel.Position = UDim2.new(0, 14, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = "USER PROFILE"
titleLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
titleLabel.TextSize = 14
titleLabel.Font = Enum.Font.SourceSansBold
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = topBar

local expandBtn = Instance.new("TextButton")
expandBtn.Size = UDim2.new(0, 46, 0, 26)
expandBtn.Position = UDim2.new(1, -90, 0.5, -13)
expandBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
expandBtn.Text = "LUAS"
expandBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
expandBtn.TextSize = 12
expandBtn.Font = Enum.Font.SourceSansBold
expandBtn.BorderSizePixel = 0
expandBtn.Parent = topBar

local expandCorner = Instance.new("UICorner")
expandCorner.CornerRadius = UDim.new(0, 6)
expandCorner.Parent = expandBtn

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 30, 0, 26)
closeBtn.Position = UDim2.new(1, -38, 0.5, -13)
closeBtn.BackgroundColor3 = Color3.fromRGB(165, 52, 62)
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
closeBtn.TextSize = 12
closeBtn.Font = Enum.Font.SourceSansBold
closeBtn.BorderSizePixel = 0
closeBtn.Parent = topBar

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn

local contentFrame = Instance.new("Frame")
contentFrame.Size = UDim2.new(1, -24, 1, -56)
contentFrame.Position = UDim2.new(0, 12, 0, 48)
contentFrame.BackgroundColor3 = Color3.fromRGB(28, 31, 39)
contentFrame.BorderSizePixel = 0
contentFrame.Parent = mainFrame

local contentCorner = Instance.new("UICorner")
contentCorner.CornerRadius = UDim.new(0, 10)
contentCorner.Parent = contentFrame

local avatarFrame = Instance.new("Frame")
avatarFrame.Size = UDim2.new(0, 80, 0, 80)
avatarFrame.Position = UDim2.new(0, 16, 0, 16)
avatarFrame.BackgroundColor3 = Color3.fromRGB(38, 42, 53)
avatarFrame.BorderSizePixel = 0
avatarFrame.Parent = contentFrame

local avatarCorner = Instance.new("UICorner")
avatarCorner.CornerRadius = UDim.new(0, 10)
avatarCorner.Parent = avatarFrame

local avatarBadge = Instance.new("TextLabel")
avatarBadge.Size = UDim2.new(1, 0, 1, 0)
avatarBadge.BackgroundTransparency = 1
avatarBadge.Text = string.sub(tostring(player.Name), 1, 2):upper()
avatarBadge.TextColor3 = Color3.fromRGB(130, 180, 255)
avatarBadge.TextSize = 24
avatarBadge.Font = Enum.Font.SourceSansBold
avatarBadge.Parent = avatarFrame

local displayNameLabel = Instance.new("TextLabel")
displayNameLabel.Size = UDim2.new(1, -116, 0, 24)
displayNameLabel.Position = UDim2.new(0, 108, 0, 16)
displayNameLabel.BackgroundTransparency = 1
displayNameLabel.Text = tostring(player.DisplayName)
displayNameLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
displayNameLabel.TextSize = 18
displayNameLabel.Font = Enum.Font.SourceSansBold
displayNameLabel.TextXAlignment = Enum.TextXAlignment.Left
displayNameLabel.Parent = contentFrame

local usernameLabel = Instance.new("TextLabel")
usernameLabel.Size = UDim2.new(1, -116, 0, 20)
usernameLabel.Position = UDim2.new(0, 108, 0, 40)
usernameLabel.BackgroundTransparency = 1
usernameLabel.Text = "@" .. tostring(player.Name)
usernameLabel.TextColor3 = Color3.fromRGB(155, 165, 185)
usernameLabel.TextSize = 14
usernameLabel.Font = Enum.Font.SourceSans
usernameLabel.TextXAlignment = Enum.TextXAlignment.Left
usernameLabel.Parent = contentFrame

local userIdLabel = Instance.new("TextLabel")
userIdLabel.Size = UDim2.new(1, -116, 0, 20)
userIdLabel.Position = UDim2.new(0, 108, 0, 62)
userIdLabel.BackgroundTransparency = 1
userIdLabel.Text = "User ID: " .. tostring(player.UserId)
userIdLabel.TextColor3 = Color3.fromRGB(125, 175, 255)
userIdLabel.TextSize = 14
userIdLabel.Font = Enum.Font.SourceSans
userIdLabel.TextXAlignment = Enum.TextXAlignment.Left
userIdLabel.Parent = contentFrame

local detailBox = Instance.new("TextLabel")
detailBox.Size = UDim2.new(1, -32, 1, -114)
detailBox.Position = UDim2.new(0, 16, 0, 106)
detailBox.BackgroundColor3 = Color3.fromRGB(22, 25, 32)
detailBox.BorderSizePixel = 0
detailBox.Text = "  Account Age: " .. tostring(player.AccountAge) .. " hari  |  Locale: " .. tostring(player.LocaleId)
detailBox.TextColor3 = Color3.fromRGB(185, 192, 208)
detailBox.TextSize = 13
detailBox.Font = Enum.Font.SourceSans
detailBox.TextXAlignment = Enum.TextXAlignment.Left
detailBox.Parent = contentFrame

local detailCorner = Instance.new("UICorner")
detailCorner.CornerRadius = UDim.new(0, 8)
detailCorner.Parent = detailBox

expandBtn.MouseButton1Click:Connect(function()
	isExpanded = not isExpanded
	mainFrame.Size = isExpanded and EXPANDED_SIZE or NORMAL_SIZE
	expandBtn.Text = isExpanded and "KECIL" or "LUAS"
end)

closeBtn.MouseButton1Click:Connect(function()
	screenGui:Destroy()
end)

local dragging = false
local dragStart = Vector2.new()
local startPos = UDim2.new()

topBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position
	end
end)

topBar.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end
end)
