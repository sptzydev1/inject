local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPack = game:GetService("StarterPack")
local SoundService = game:GetService("SoundService")
local Teams = game:GetService("Teams")
local AssetService = game:GetService("AssetService")
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local existingGui = PlayerGui:FindFirstChild("SLBridgeExecutorGui")
if existingGui then
	existingGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SLBridgeExecutorGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(476, 360)
MainFrame.Position = UDim2.new(0.5, -238, 0.5, -180)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 23, 31)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(66, 76, 98)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

local OpenFloatingBtn = Instance.new("TextButton")
OpenFloatingBtn.Name = "OpenFloatingBtn"
OpenFloatingBtn.Size = UDim2.fromOffset(112, 30)
OpenFloatingBtn.Position = UDim2.new(0, 14, 0.5, -15)
OpenFloatingBtn.BackgroundColor3 = Color3.fromRGB(32, 40, 56)
OpenFloatingBtn.Text = "Open SL Bridge"
OpenFloatingBtn.TextColor3 = Color3.fromRGB(238, 244, 255)
OpenFloatingBtn.TextSize = 11
OpenFloatingBtn.Font = Enum.Font.GothamBold
OpenFloatingBtn.Visible = false
OpenFloatingBtn.ZIndex = 20
OpenFloatingBtn.Parent = ScreenGui
Instance.new("UICorner", OpenFloatingBtn).CornerRadius = UDim.new(0, 7)
local OpenStroke = Instance.new("UIStroke")
OpenStroke.Color = Color3.fromRGB(88, 138, 224)
OpenStroke.Thickness = 1
OpenStroke.Parent = OpenFloatingBtn

local function setGuiOpen(isOpen)
	MainFrame.Visible = isOpen
	OpenFloatingBtn.Visible = not isOpen
end

local function makeDraggable(dragHandle, targetFrame)
	local dragging = false
	local dragInput, dragStart, startPos
	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			startPos = targetFrame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	dragHandle.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
end

local HeaderBar = Instance.new("Frame")
HeaderBar.Size = UDim2.new(1, 0, 0, 28)
HeaderBar.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
HeaderBar.BorderSizePixel = 0
HeaderBar.Active = true
HeaderBar.Parent = MainFrame
Instance.new("UICorner", HeaderBar).CornerRadius = UDim.new(0, 8)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -64, 1, 0)
TitleLabel.Position = UDim2.fromOffset(10, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "SL Bridge v9.0 // Omnitype & Publish-Lock"
TitleLabel.TextColor3 = Color3.fromRGB(240, 244, 252)
TitleLabel.TextSize = 12
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = HeaderBar

local MinimizeBtn = Instance.new("TextButton")
MinimizeBtn.Size = UDim2.fromOffset(22, 20)
MinimizeBtn.Position = UDim2.new(1, -52, 0.5, -10)
MinimizeBtn.BackgroundColor3 = Color3.fromRGB(48, 56, 74)
MinimizeBtn.Text = "—"
MinimizeBtn.TextColor3 = Color3.fromRGB(225, 232, 245)
MinimizeBtn.TextSize = 11
MinimizeBtn.Font = Enum.Font.GothamBold
MinimizeBtn.Parent = HeaderBar
Instance.new("UICorner", MinimizeBtn).CornerRadius = UDim.new(0, 5)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.fromOffset(22, 20)
CloseBtn.Position = UDim2.new(1, -26, 0.5, -10)
CloseBtn.BackgroundColor3 = Color3.fromRGB(155, 52, 58)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.TextSize = 10
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = HeaderBar
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 5)

makeDraggable(HeaderBar, MainFrame)
makeDraggable(OpenFloatingBtn, OpenFloatingBtn)

local function bindButton(btn, callback)
	local lastTrigger = 0
	local function trigger()
		local now = os.clock()
		if now - lastTrigger < 0.2 then
			return
		end
		lastTrigger = now
		callback()
	end
	btn.Activated:Connect(trigger)
	btn.TouchTap:Connect(trigger)
end

bindButton(MinimizeBtn, function() setGuiOpen(false) end)
bindButton(CloseBtn, function() setGuiOpen(false) end)
bindButton(OpenFloatingBtn, function() setGuiOpen(true) end)

local function getDefaultMapFileName()
	local placeName = "Place_" .. tostring(game.PlaceId)
	pcall(function()
		local info = MarketplaceService:GetProductInfoAsync(game.PlaceId)
		if info and type(info.Name) == "string" and info.Name ~= "" then
			placeName = info.Name
		end
	end)
	local cleaned = placeName:gsub('[\\/:*?"<>|]', "_"):gsub("^%s+", ""):gsub("%s+$", "")
	if cleaned == "" then
		cleaned = "Place_" .. tostring(game.PlaceId)
	end
	return cleaned .. ".rbxl"
end

local function sanitizeMapFileName(rawName, fallbackName)
	local n = (rawName or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if n == "" then
		n = fallbackName
	end
	n = n:gsub('[\\/:*?"<>|]', "_")
	if not n:match("%.rbxl$") and not n:match("%.json$") then
		n = n .. ".rbxl"
	end
	return n
end

local autoMapFile = getDefaultMapFileName()
local isBusy = false
local cancelRequested = false

local TabRow = Instance.new("Frame")
TabRow.Size = UDim2.new(1, -20, 0, 26)
TabRow.Position = UDim2.fromOffset(10, 34)
TabRow.BackgroundTransparency = 1
TabRow.Parent = MainFrame

local CopyTabBtn = Instance.new("TextButton")
CopyTabBtn.Size = UDim2.new(0.5, -4, 1, 0)
CopyTabBtn.Position = UDim2.fromOffset(0, 0)
CopyTabBtn.BackgroundColor3 = Color3.fromRGB(52, 98, 180)
CopyTabBtn.Text = "1. Copy Map"
CopyTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CopyTabBtn.TextSize = 11
CopyTabBtn.Font = Enum.Font.GothamBold
CopyTabBtn.Parent = TabRow
Instance.new("UICorner", CopyTabBtn).CornerRadius = UDim.new(0, 6)

local ImportTabBtn = Instance.new("TextButton")
ImportTabBtn.Size = UDim2.new(0.5, -4, 1, 0)
ImportTabBtn.Position = UDim2.new(0.5, 4, 0, 0)
ImportTabBtn.BackgroundColor3 = Color3.fromRGB(38, 43, 55)
ImportTabBtn.Text = "2. Import Map"
ImportTabBtn.TextColor3 = Color3.fromRGB(190, 198, 215)
ImportTabBtn.TextSize = 11
ImportTabBtn.Font = Enum.Font.GothamBold
ImportTabBtn.Parent = TabRow
Instance.new("UICorner", ImportTabBtn).CornerRadius = UDim.new(0, 6)

local ConfigRow = Instance.new("Frame")
ConfigRow.Size = UDim2.new(1, -20, 0, 22)
ConfigRow.Position = UDim2.fromOffset(10, 65)
ConfigRow.BackgroundTransparency = 1
ConfigRow.Parent = MainFrame

local fastMeshMode = true
local MeshModeBtn = Instance.new("TextButton")
MeshModeBtn.Size = UDim2.fromOffset(88, 22)
MeshModeBtn.Position = UDim2.fromOffset(0, 0)
MeshModeBtn.BackgroundColor3 = Color3.fromRGB(44, 52, 68)
MeshModeBtn.Text = "Mesh: Fast"
MeshModeBtn.TextColor3 = Color3.fromRGB(165, 215, 255)
MeshModeBtn.TextSize = 10
MeshModeBtn.Font = Enum.Font.GothamBold
MeshModeBtn.Parent = ConfigRow
Instance.new("UICorner", MeshModeBtn).CornerRadius = UDim.new(0, 5)

bindButton(MeshModeBtn, function()
	fastMeshMode = not fastMeshMode
	MeshModeBtn.Text = fastMeshMode and "Mesh: Fast" or "Mesh: Full"
end)

local FileNameBox = Instance.new("TextBox")
FileNameBox.Size = UDim2.new(1, -168, 1, 0)
FileNameBox.Position = UDim2.fromOffset(93, 0)
FileNameBox.BackgroundColor3 = Color3.fromRGB(17, 20, 26)
FileNameBox.Text = autoMapFile
FileNameBox.PlaceholderText = "Nama file .rbxl / .json"
FileNameBox.TextColor3 = Color3.fromRGB(225, 230, 240)
FileNameBox.TextSize = 10
FileNameBox.Font = Enum.Font.Code
FileNameBox.ClearTextOnFocus = false
FileNameBox.Parent = ConfigRow
Instance.new("UICorner", FileNameBox).CornerRadius = UDim.new(0, 5)

local RenameBtn = Instance.new("TextButton")
RenameBtn.Size = UDim2.fromOffset(70, 22)
RenameBtn.Position = UDim2.new(1, -70, 0, 0)
RenameBtn.BackgroundColor3 = Color3.fromRGB(54, 62, 82)
RenameBtn.Text = "Namai Map"
RenameBtn.TextColor3 = Color3.fromRGB(235, 240, 250)
RenameBtn.TextSize = 10
RenameBtn.Font = Enum.Font.GothamBold
RenameBtn.Parent = ConfigRow
Instance.new("UICorner", RenameBtn).CornerRadius = UDim.new(0, 5)

bindButton(RenameBtn, function()
	FileNameBox:ReleaseFocus()
	FileNameBox.Text = sanitizeMapFileName(FileNameBox.Text, autoMapFile)
end)

-- ==================== TAB 1: COPY MAP ====================
local CopyPanel = Instance.new("Frame")
CopyPanel.Size = UDim2.new(1, -20, 0, 128)
CopyPanel.Position = UDim2.fromOffset(10, 92)
CopyPanel.BackgroundTransparency = 1
CopyPanel.Parent = MainFrame

local ServiceScroll = Instance.new("ScrollingFrame")
ServiceScroll.Size = UDim2.new(0.54, -4, 1, 0)
ServiceScroll.Position = UDim2.fromOffset(0, 0)
ServiceScroll.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
ServiceScroll.BorderSizePixel = 0
ServiceScroll.ScrollBarThickness = 3
ServiceScroll.CanvasSize = UDim2.fromOffset(0, 0)
ServiceScroll.Parent = CopyPanel
Instance.new("UICorner", ServiceScroll).CornerRadius = UDim.new(0, 6)
local ServiceStroke = Instance.new("UIStroke")
ServiceStroke.Color = Color3.fromRGB(48, 54, 68)
ServiceStroke.Thickness = 1
ServiceStroke.Parent = ServiceScroll

local ServiceLayout = Instance.new("UIListLayout")
ServiceLayout.Padding = UDim.new(0, 4)
ServiceLayout.SortOrder = Enum.SortOrder.LayoutOrder
ServiceLayout.Parent = ServiceScroll

local InspectScroll = Instance.new("ScrollingFrame")
InspectScroll.Size = UDim2.new(0.46, -4, 1, 0)
InspectScroll.Position = UDim2.new(0.54, 4, 0, 0)
InspectScroll.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
InspectScroll.BorderSizePixel = 0
InspectScroll.ScrollBarThickness = 3
InspectScroll.CanvasSize = UDim2.fromOffset(0, 0)
InspectScroll.Parent = CopyPanel
Instance.new("UICorner", InspectScroll).CornerRadius = UDim.new(0, 6)
local InspectStroke = Instance.new("UIStroke")
InspectStroke.Color = Color3.fromRGB(48, 54, 68)
InspectStroke.Thickness = 1
InspectStroke.Parent = InspectScroll

local InspectLayout = Instance.new("UIListLayout")
InspectLayout.Padding = UDim.new(0, 3)
InspectLayout.SortOrder = Enum.SortOrder.LayoutOrder
InspectLayout.Parent = InspectScroll

local TARGET_SERVICES = {
	{ name = "Workspace", ref = Workspace, selected = true },
	{ name = "Lighting", ref = Lighting, selected = false },
	{ name = "ReplicatedStorage", ref = ReplicatedStorage, selected = false },
	{ name = "StarterGui", ref = StarterGui, selected = false },
	{ name = "StarterPack", ref = StarterPack, selected = false },
	{ name = "SoundService", ref = SoundService, selected = false },
	{ name = "Teams", ref = Teams, selected = false },
}

local function showServicePreview(svcEntry)
	for _, c in ipairs(InspectScroll:GetChildren()) do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end

	local headerLbl = Instance.new("TextLabel")
	headerLbl.Size = UDim2.new(1, -8, 0, 18)
	headerLbl.BackgroundTransparency = 1
	headerLbl.Text = "Isi " .. svcEntry.name .. ":"
	headerLbl.TextColor3 = Color3.fromRGB(155, 195, 255)
	headerLbl.TextSize = 10
	headerLbl.Font = Enum.Font.GothamBold
	headerLbl.TextXAlignment = Enum.TextXAlignment.Left
	headerLbl.LayoutOrder = 0
	headerLbl.Parent = InspectScroll

	local children = svcEntry.ref:GetChildren()
	local maxShow = math.min(#children, 30)
	for i = 1, maxShow do
		local item = children[i]
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -8, 0, 15)
		lbl.BackgroundTransparency = 1
		lbl.Text = "• " .. item.Name .. " [" .. item.ClassName .. "]"
		lbl.TextColor3 = Color3.fromRGB(205, 212, 226)
		lbl.TextSize = 9
		lbl.Font = Enum.Font.Code
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.LayoutOrder = i
		lbl.Parent = InspectScroll
	end

	InspectScroll.CanvasSize = UDim2.fromOffset(0, (maxShow + 1) * 18 + 6)
end

for idx, entry in ipairs(TARGET_SERVICES) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 22)
	row.BackgroundColor3 = Color3.fromRGB(26, 30, 40)
	row.BorderSizePixel = 0
	row.LayoutOrder = idx
	row.Parent = ServiceScroll
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Size = UDim2.new(1, -46, 1, 0)
	toggleBtn.Position = UDim2.fromOffset(4, 0)
	toggleBtn.BackgroundTransparency = 1
	toggleBtn.Text = (entry.selected and "[✓] " or "[ ] ") .. entry.name
	toggleBtn.TextColor3 = entry.selected and Color3.fromRGB(130, 235, 175) or Color3.fromRGB(185, 192, 208)
	toggleBtn.TextSize = 10
	toggleBtn.Font = Enum.Font.GothamBold
	toggleBtn.TextXAlignment = Enum.TextXAlignment.Left
	toggleBtn.Parent = row

	local lihatBtn = Instance.new("TextButton")
	lihatBtn.Size = UDim2.fromOffset(40, 18)
	lihatBtn.Position = UDim2.new(1, -42, 0.5, -9)
	lihatBtn.BackgroundColor3 = Color3.fromRGB(52, 96, 175)
	lihatBtn.Text = "Lihat"
	lihatBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	lihatBtn.TextSize = 9
	lihatBtn.Font = Enum.Font.GothamBold
	lihatBtn.Parent = row
	Instance.new("UICorner", lihatBtn).CornerRadius = UDim.new(0, 4)

	bindButton(toggleBtn, function()
		entry.selected = not entry.selected
		toggleBtn.Text = (entry.selected and "[✓] " or "[ ] ") .. entry.name
		toggleBtn.TextColor3 = entry.selected and Color3.fromRGB(130, 235, 175) or Color3.fromRGB(185, 192, 208)
	end)

	bindButton(lihatBtn, function()
		showServicePreview(entry)
	end)
end
ServiceScroll.CanvasSize = UDim2.fromOffset(0, #TARGET_SERVICES * 26 + 6)
showServicePreview(TARGET_SERVICES[1])

-- ==================== TAB 2: IMPORT MAP ====================
local ImportPanel = Instance.new("Frame")
ImportPanel.Size = UDim2.new(1, -20, 0, 128)
ImportPanel.Position = UDim2.fromOffset(10, 92)
ImportPanel.BackgroundTransparency = 1
ImportPanel.Visible = false
ImportPanel.Parent = MainFrame

local FileBrowserFrame = Instance.new("ScrollingFrame")
FileBrowserFrame.Size = UDim2.new(0.62, -4, 1, 0)
FileBrowserFrame.Position = UDim2.fromOffset(0, 0)
FileBrowserFrame.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
FileBrowserFrame.BorderSizePixel = 0
FileBrowserFrame.ScrollBarThickness = 3
FileBrowserFrame.CanvasSize = UDim2.fromOffset(0, 0)
FileBrowserFrame.Parent = ImportPanel
Instance.new("UICorner", FileBrowserFrame).CornerRadius = UDim.new(0, 6)
local FileBrowserStroke = Instance.new("UIStroke")
FileBrowserStroke.Color = Color3.fromRGB(48, 54, 68)
FileBrowserStroke.Thickness = 1
FileBrowserStroke.Parent = FileBrowserFrame

local FileBrowserLayout = Instance.new("UIListLayout")
FileBrowserLayout.Padding = UDim.new(0, 3)
FileBrowserLayout.SortOrder = Enum.SortOrder.LayoutOrder
FileBrowserLayout.Parent = FileBrowserFrame

local FilterCol = Instance.new("Frame")
FilterCol.Size = UDim2.new(0.38, -4, 1, 0)
FilterCol.Position = UDim2.new(0.62, 4, 0, 0)
FilterCol.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
FilterCol.BorderSizePixel = 0
FilterCol.Parent = ImportPanel
Instance.new("UICorner", FilterCol).CornerRadius = UDim.new(0, 6)
local FilterColStroke = Instance.new("UIStroke")
FilterColStroke.Color = Color3.fromRGB(48, 54, 68)
FilterColStroke.Thickness = 1
FilterColStroke.Parent = FilterCol

local includeMeshFilter = true
local includeUiFilter = true
local includeOtherFilter = true

local function makeFilterToggle(labelText, yPos, initialVal, onToggle)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -10, 0, 24)
	btn.Position = UDim2.fromOffset(5, yPos)
	btn.BackgroundColor3 = initialVal and Color3.fromRGB(36, 62, 52) or Color3.fromRGB(44, 34, 38)
	btn.Text = (initialVal and "[✓] " or "[ ] ") .. labelText
	btn.TextColor3 = initialVal and Color3.fromRGB(165, 245, 195) or Color3.fromRGB(215, 155, 160)
	btn.TextSize = 9
	btn.Font = Enum.Font.GothamBold
	btn.Parent = FilterCol
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)

	bindButton(btn, function()
		local nextVal = onToggle()
		btn.BackgroundColor3 = nextVal and Color3.fromRGB(36, 62, 52) or Color3.fromRGB(44, 34, 38)
		btn.Text = (nextVal and "[✓] " or "[ ] ") .. labelText
		btn.TextColor3 = nextVal and Color3.fromRGB(165, 245, 195) or Color3.fromRGB(215, 155, 160)
	end)
end

makeFilterToggle("Mesh / Part", 8, includeMeshFilter, function()
	includeMeshFilter = not includeMeshFilter
	return includeMeshFilter
end)
makeFilterToggle("UI / Decal", 38, includeUiFilter, function()
	includeUiFilter = not includeUiFilter
	return includeUiFilter
end)
makeFilterToggle("Model / Lainnya", 68, includeOtherFilter, function()
	includeOtherFilter = not includeOtherFilter
	return includeOtherFilter
end)

local RefreshFilesBtn = Instance.new("TextButton")
RefreshFilesBtn.Size = UDim2.new(1, -10, 0, 20)
RefreshFilesBtn.Position = UDim2.fromOffset(5, 99)
RefreshFilesBtn.BackgroundColor3 = Color3.fromRGB(46, 56, 78)
RefreshFilesBtn.Text = "Refresh File"
RefreshFilesBtn.TextColor3 = Color3.fromRGB(220, 232, 255)
RefreshFilesBtn.TextSize = 9
RefreshFilesBtn.Font = Enum.Font.GothamBold
RefreshFilesBtn.Parent = FilterCol
Instance.new("UICorner", RefreshFilesBtn).CornerRadius = UDim.new(0, 4)

-- ==================== PROGRESS BAR + LOG CONSOLE ====================
local ProgressBg = Instance.new("Frame")
ProgressBg.Size = UDim2.new(1, -20, 0, 14)
ProgressBg.Position = UDim2.fromOffset(10, 226)
ProgressBg.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
ProgressBg.BorderSizePixel = 0
ProgressBg.Parent = MainFrame
Instance.new("UICorner", ProgressBg).CornerRadius = UDim.new(0, 4)

local ProgressFill = Instance.new("Frame")
ProgressFill.Size = UDim2.new(0, 0, 1, 0)
ProgressFill.BackgroundColor3 = Color3.fromRGB(52, 145, 225)
ProgressFill.BorderSizePixel = 0
ProgressFill.Parent = ProgressBg
Instance.new("UICorner", ProgressFill).CornerRadius = UDim.new(0, 4)

local ProgressLabel = Instance.new("TextLabel")
ProgressLabel.Size = UDim2.new(1, -8, 1, 0)
ProgressLabel.Position = UDim2.fromOffset(4, 0)
ProgressLabel.BackgroundTransparency = 1
ProgressLabel.Text = "0% | Siap"
ProgressLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
ProgressLabel.TextSize = 9
ProgressLabel.Font = Enum.Font.GothamBold
ProgressLabel.TextXAlignment = Enum.TextXAlignment.Left
ProgressLabel.ZIndex = 2
ProgressLabel.Parent = ProgressBg

local function setProgress(current, total, statusText)
	local ratio = 0
	if total and total > 0 then
		ratio = math.clamp(current / total, 0, 1)
	end
	ProgressFill.Size = UDim2.new(ratio, 0, 1, 0)
	local pct = math.floor(ratio * 100)
	ProgressLabel.Text = string.format("%d%% (%d/%d) - %s", pct, current or 0, total or 0, statusText or "")
end

local LogBox = Instance.new("Frame")
LogBox.Size = UDim2.new(1, -20, 0, 76)
LogBox.Position = UDim2.fromOffset(10, 244)
LogBox.BackgroundColor3 = Color3.fromRGB(14, 16, 21)
LogBox.BorderSizePixel = 0
LogBox.Parent = MainFrame
Instance.new("UICorner", LogBox).CornerRadius = UDim.new(0, 6)
local LogStroke = Instance.new("UIStroke")
LogStroke.Color = Color3.fromRGB(45, 50, 62)
LogStroke.Thickness = 1
LogStroke.Parent = LogBox

local LogScroll = Instance.new("ScrollingFrame")
LogScroll.Size = UDim2.new(1, -8, 1, -6)
LogScroll.Position = UDim2.fromOffset(4, 3)
LogScroll.BackgroundTransparency = 1
LogScroll.ScrollBarThickness = 3
LogScroll.CanvasSize = UDim2.fromOffset(0, 0)
LogScroll.Parent = LogBox

local LogText = Instance.new("TextLabel")
LogText.Size = UDim2.new(1, -4, 0, 0)
LogText.AutomaticSize = Enum.AutomaticSize.Y
LogText.BackgroundTransparency = 1
LogText.Text = "Siap..."
LogText.TextColor3 = Color3.fromRGB(205, 214, 230)
LogText.TextSize = 10
LogText.Font = Enum.Font.Code
LogText.TextWrapped = true
LogText.TextXAlignment = Enum.TextXAlignment.Left
LogText.TextYAlignment = Enum.TextYAlignment.Top
LogText.Parent = LogScroll

local pendingLogs = {}
local flushQueued = false

local function appendLog(msg)
	table.insert(pendingLogs, tostring(msg))
	if not flushQueued then
		flushQueued = true
		task.defer(function()
			flushQueued = false
			if #pendingLogs == 0 then return end
			local chunk = table.concat(pendingLogs, "\n")
			table.clear(pendingLogs)
			LogText.Text = (LogText.Text == "" and chunk) or (LogText.Text .. "\n" .. chunk)
			LogScroll.CanvasSize = UDim2.fromOffset(0, LogText.AbsoluteSize.Y + 6)
			LogScroll.CanvasPosition = Vector2.new(0, math.max(0, LogText.AbsoluteSize.Y - LogScroll.AbsoluteSize.Y))
		end)
	end
end

local function clearLog()
	table.clear(pendingLogs)
	LogText.Text = ""
	LogScroll.CanvasSize = UDim2.fromOffset(0, 0)
end

local ActionButton = Instance.new("TextButton")
ActionButton.Size = UDim2.fromOffset(150, 28)
ActionButton.Position = UDim2.new(0.5, -155, 1, -34)
ActionButton.BackgroundColor3 = Color3.fromRGB(46, 134, 92)
ActionButton.Text = "Copy Map"
ActionButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ActionButton.TextSize = 11
ActionButton.Font = Enum.Font.GothamBold
ActionButton.Parent = MainFrame
Instance.new("UICorner", ActionButton).CornerRadius = UDim.new(0, 6)

local CancelButton = Instance.new("TextButton")
CancelButton.Size = UDim2.fromOffset(90, 28)
CancelButton.Position = UDim2.new(0.5, 5, 1, -34)
CancelButton.BackgroundColor3 = Color3.fromRGB(155, 52, 58)
CancelButton.Text = "Batal"
CancelButton.TextColor3 = Color3.fromRGB(255, 255, 255)
CancelButton.TextSize = 11
CancelButton.Font = Enum.Font.GothamBold
CancelButton.Parent = MainFrame
Instance.new("UICorner", CancelButton).CornerRadius = UDim.new(0, 6)

bindButton(CancelButton, function()
	if isBusy then
		cancelRequested = true
		appendLog("[BATAL] Menghentikan proses...")
	end
end)

local function refreshFileList()
	for _, c in ipairs(FileBrowserFrame:GetChildren()) do
		if c:IsA("TextButton") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end

	if type(listfiles) ~= "function" then
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -8, 0, 20)
		lbl.BackgroundTransparency = 1
		lbl.Text = "listfiles() tidak tersedia."
		lbl.TextColor3 = Color3.fromRGB(220, 140, 140)
		lbl.TextSize = 9
		lbl.Font = Enum.Font.Code
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = FileBrowserFrame
		return
	end

	local matches = {}
	local ok, entries = pcall(function() return listfiles("") end)
	if not ok or type(entries) ~= "table" then
		ok, entries = pcall(function() return listfiles(".") end)
	end

	if ok and type(entries) == "table" then
		for _, fullPath in ipairs(entries) do
			local s = tostring(fullPath)
			if s:match("%.rbxl$") or s:match("%.json$") then
				local shortName = s:match("([^/\\]+)$") or s
				table.insert(matches, shortName)
			end
		end
	end

	if #matches == 0 then
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -8, 0, 20)
		lbl.BackgroundTransparency = 1
		lbl.Text = "Belum ada file .rbxl / .json."
		lbl.TextColor3 = Color3.fromRGB(180, 188, 205)
		lbl.TextSize = 9
		lbl.Font = Enum.Font.Code
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = FileBrowserFrame
		FileBrowserFrame.CanvasSize = UDim2.fromOffset(0, 24)
		return
	end

	for i, fname in ipairs(matches) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -6, 0, 20)
		btn.BackgroundColor3 = Color3.fromRGB(28, 34, 46)
		btn.Text = "  " .. fname
		btn.TextColor3 = Color3.fromRGB(180, 218, 255)
		btn.TextSize = 9
		btn.Font = Enum.Font.Code
		btn.TextTruncate = Enum.TextTruncate.AtEnd
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.LayoutOrder = i
		btn.Parent = FileBrowserFrame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)

		bindButton(btn, function()
			FileNameBox.Text = fname
			appendLog("[FILE] Dipilih: " .. fname)
		end)
	end

	FileBrowserFrame.CanvasSize = UDim2.fromOffset(0, #matches * 23 + 4)
end

bindButton(RefreshFilesBtn, refreshFileList)

local activeTab = "Copy"
local function switchTab(tabName)
	activeTab = tabName
	if tabName == "Copy" then
		CopyTabBtn.BackgroundColor3 = Color3.fromRGB(52, 98, 180)
		CopyTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		ImportTabBtn.BackgroundColor3 = Color3.fromRGB(38, 43, 55)
		ImportTabBtn.TextColor3 = Color3.fromRGB(190, 198, 215)
		ActionButton.Text = "Copy Map"
		ActionButton.BackgroundColor3 = Color3.fromRGB(46, 134, 92)
		CopyPanel.Visible = true
		ImportPanel.Visible = false
	else
		ImportTabBtn.BackgroundColor3 = Color3.fromRGB(52, 98, 180)
		ImportTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		CopyTabBtn.BackgroundColor3 = Color3.fromRGB(38, 43, 55)
		CopyTabBtn.TextColor3 = Color3.fromRGB(190, 198, 215)
		ActionButton.Text = "Import Map"
		ActionButton.BackgroundColor3 = Color3.fromRGB(172, 108, 34)
		CopyPanel.Visible = false
		ImportPanel.Visible = true
		refreshFileList()
	end
end

bindButton(CopyTabBtn, function() switchTab("Copy") end)
bindButton(ImportTabBtn, function() switchTab("Import") end)

-- ==================== OMNITYPE SERIALIZER & PUBLISH-SAFE BUILDER (v9.0) ====================
local function vec3ToTable(v) return { v.X, v.Y, v.Z } end
local function tableToVec3(t, fb)
	if type(t) == "table" and #t >= 3 then
		return Vector3.new(tonumber(t[1]) or 0, tonumber(t[2]) or 0, tonumber(t[3]) or 0)
	end
	return fb or Vector3.new(4, 1, 2)
end

local function cframeToComponents(cf) return { cf:GetComponents() } end
local function componentsToCFrame(t)
	if type(t) == "table" and #t >= 12 then
		local ok, cf = pcall(function()
			return CFrame.new(
				tonumber(t[1]) or 0, tonumber(t[2]) or 0, tonumber(t[3]) or 0,
				tonumber(t[4]) or 1, tonumber(t[5]) or 0, tonumber(t[6]) or 0,
				tonumber(t[7]) or 0, tonumber(t[8]) or 1, tonumber(t[9]) or 0,
				tonumber(t[10]) or 0, tonumber(t[11]) or 0, tonumber(t[12]) or 1
			)
		end)
		if ok and cf then return cf end
	end
	return CFrame.identity
end

local function color3ToTable(c) return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) } end
local function tableToColor3(t, fb)
	if type(t) == "table" and #t >= 3 then
		return Color3.fromRGB(
			math.clamp(tonumber(t[1]) or 200, 0, 255),
			math.clamp(tonumber(t[2]) or 200, 0, 255),
			math.clamp(tonumber(t[3]) or 200, 0, 255)
		)
	end
	return fb or Color3.fromRGB(163, 162, 165)
end

local function udim2ToTable(u) return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset } end
local function tableToUdim2(t, fb)
	if type(t) == "table" and #t >= 4 then
		return UDim2.new(tonumber(t[1]) or 0, tonumber(t[2]) or 0, tonumber(t[3]) or 0, tonumber(t[4]) or 0)
	end
	return fb or UDim2.fromOffset(100, 40)
end

local function encodeAttributeValue(val)
	local t = typeof(val)
	if t == "string" or t == "number" or t == "boolean" then
		return { kind = t, value = val }
	elseif t == "Vector3" then
		return { kind = "Vector3", value = vec3ToTable(val) }
	elseif t == "Color3" then
		return { kind = "Color3", value = color3ToTable(val) }
	elseif t == "UDim2" then
		return { kind = "UDim2", value = udim2ToTable(val) }
	elseif t == "CFrame" then
		return { kind = "CFrame", value = cframeToComponents(val) }
	end
	return nil
end

local function decodeAttributeValue(entry)
	if type(entry) ~= "table" then return nil end
	if entry.kind == "string" or entry.kind == "number" or entry.kind == "boolean" then
		return entry.value
	elseif entry.kind == "Vector3" then
		return tableToVec3(entry.value)
	elseif entry.kind == "Color3" then
		return tableToColor3(entry.value)
	elseif entry.kind == "UDim2" then
		return tableToUdim2(entry.value)
	elseif entry.kind == "CFrame" then
		return componentsToCFrame(entry.value)
	end
	return nil
end

local BLOCKED_CLASSES = {
	Terrain = true,
	Camera = true,
	Script = true,
	LocalScript = true,
	ModuleScript = true,
}

local function safeGet(inst, propName)
	local ok, val = pcall(function() return inst[propName] end)
	if ok then return val end
	return nil
end

local function safeSet(inst, propName, val)
	if val == nil then return false end
	local ok = pcall(function() inst[propName] = val end)
	return ok
end

local function isIgnoredRoot(inst)
	if not inst or inst == Workspace or inst == Workspace.CurrentCamera then
		return true
	end
	if inst.Name == "SL_AttachmentAdornee" then
		return true
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)) then
			return true
		end
	end
	return false
end

local function canCreateClass(className, inst)
	if type(className) ~= "string" or className == "" then return false end
	local okNew = pcall(function()
		local probe = Instance.new(className)
		probe:Destroy()
	end)
	return okNew or (inst ~= nil and inst:IsA("BasePart"))
end

local function serializeNode(inst, isTopLevel)
	if not inst or BLOCKED_CLASSES[inst.ClassName] then
		return nil
	end
	if isTopLevel and isIgnoredRoot(inst) then
		return nil
	end
	if not canCreateClass(inst.ClassName, inst) then
		return nil
	end

	local attrs = {}
	for k, v in pairs(inst:GetAttributes()) do
		local enc = encodeAttributeValue(v)
		if enc then attrs[k] = enc end
	end

	local tags = {}
	pcall(function()
		for _, tagName in ipairs(CollectionService:GetTags(inst)) do
			table.insert(tags, tagName)
		end
	end)

	local node = {
		Name = inst.Name,
		ClassName = inst.ClassName,
		Archivable = safeGet(inst, "Archivable") ~= false,
		Attributes = attrs,
		Tags = tags,
		Props = {},
		Children = {},
	}
	local p = node.Props

	if inst:IsA("BasePart") then
		p.Size = vec3ToTable(inst.Size)
		p.CFrame = cframeToComponents(inst.CFrame)
		p.Color = color3ToTable(inst.Color)
		p.Transparency = inst.Transparency
		p.Reflectance = inst.Reflectance
		p.Material = inst.Material.Name
		p.MaterialVariant = tostring(safeGet(inst, "MaterialVariant") or "")
		p.Anchored = inst.Anchored
		p.CanCollide = inst.CanCollide
		p.CanTouch = safeGet(inst, "CanTouch")
		p.CanQuery = safeGet(inst, "CanQuery")
		p.CastShadow = safeGet(inst, "CastShadow")
		p.TopSurface = inst.TopSurface.Name
		p.BottomSurface = inst.BottomSurface.Name
		p.FrontSurface = inst.FrontSurface.Name
		p.BackSurface = inst.BackSurface.Name
		p.LeftSurface = inst.LeftSurface.Name
		p.RightSurface = inst.RightSurface.Name
		if inst:IsA("Part") then
			p.Shape = inst.Shape.Name
		elseif inst:IsA("MeshPart") then
			p.MeshId = tostring(inst.MeshId)
			p.TextureID = tostring(inst.TextureID)
			p.DoubleSided = safeGet(inst, "DoubleSided")
		end
	elseif inst:IsA("Model") then
		local pp = safeGet(inst, "PrimaryPart")
		if pp then p.PrimaryPartName = pp.Name end
		local msm = safeGet(inst, "ModelStreamingMode")
		if msm then p.ModelStreamingMode = msm.Name end
	elseif inst:IsA("Decal") or inst:IsA("Texture") then
		p.Texture = tostring(inst.Texture)
		p.Face = inst.Face.Name
		p.Color3 = color3ToTable(inst.Color3)
		p.Transparency = inst.Transparency
		p.ZIndex = safeGet(inst, "ZIndex")
		if inst:IsA("Texture") then
			p.StudsPerTileU = inst.StudsPerTileU
			p.StudsPerTileV = inst.StudsPerTileV
			p.OffsetStudsU = inst.OffsetStudsU
			p.OffsetStudsV = inst.OffsetStudsV
		end
	elseif inst:IsA("SpecialMesh") then
		p.MeshType = inst.MeshType.Name
		p.MeshId = tostring(inst.MeshId)
		p.TextureId = tostring(inst.TextureId)
		p.Scale = vec3ToTable(inst.Scale)
		p.Offset = vec3ToTable(inst.Offset)
		p.VertexColor = vec3ToTable(inst.VertexColor)
	elseif inst:IsA("SurfaceAppearance") then
		p.ColorMap = tostring(safeGet(inst, "ColorMap") or "")
		p.NormalMap = tostring(safeGet(inst, "NormalMap") or "")
		p.RoughnessMap = tostring(safeGet(inst, "RoughnessMap") or "")
		p.MetalnessMap = tostring(safeGet(inst, "MetalnessMap") or "")
		p.Color = color3ToTable(safeGet(inst, "Color") or Color3.fromRGB(255, 255, 255))
		local am = safeGet(inst, "AlphaMode")
		if am then p.AlphaMode = am.Name end
	elseif inst:IsA("Attachment") then
		p.CFrame = cframeToComponents(inst.CFrame)
		p.Visible = safeGet(inst, "Visible")
	elseif inst:IsA("Light") then
		p.Color = color3ToTable(inst.Color)
		p.Brightness = inst.Brightness
		p.Range = safeGet(inst, "Range")
		p.Shadows = inst.Shadows
		p.Enabled = inst.Enabled
		if inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
			p.Angle = inst.Angle
			p.Face = inst.Face.Name
		end
	elseif inst:IsA("Atmosphere") then
		p.Density = safeGet(inst, "Density")
		p.Offset = safeGet(inst, "Offset")
		p.Color = color3ToTable(safeGet(inst, "Color") or Color3.fromRGB(199, 170, 107))
		p.Decay = color3ToTable(safeGet(inst, "Decay") or Color3.fromRGB(92, 67, 45))
		p.Glare = safeGet(inst, "Glare")
		p.Haze = safeGet(inst, "Haze")
	elseif inst:IsA("BloomEffect") then
		p.Enabled = inst.Enabled
		p.Intensity = inst.Intensity
		p.Size = inst.Size
		p.Threshold = inst.Threshold
	elseif inst:IsA("BlurEffect") then
		p.Enabled = inst.Enabled
		p.Size = inst.Size
	elseif inst:IsA("ColorCorrectionEffect") then
		p.Enabled = inst.Enabled
		p.Brightness = inst.Brightness
		p.Contrast = inst.Contrast
		p.Saturation = inst.Saturation
		p.TintColor = color3ToTable(inst.TintColor)
	elseif inst:IsA("SunRaysEffect") then
		p.Enabled = inst.Enabled
		p.Intensity = inst.Intensity
		p.Spread = inst.Spread
	elseif inst:IsA("Sound") then
		p.SoundId = tostring(inst.SoundId)
		p.Volume = inst.Volume
		p.PlaybackSpeed = inst.PlaybackSpeed
		p.Looped = inst.Looped
		p.RollOffMaxDistance = inst.RollOffMaxDistance
		p.RollOffMinDistance = inst.RollOffMinDistance
	elseif inst:IsA("ParticleEmitter") then
		p.Texture = tostring(inst.Texture)
		p.Rate = inst.Rate
		p.Enabled = inst.Enabled
		p.LightEmission = inst.LightEmission
		p.LightInfluence = inst.LightInfluence
	elseif inst:IsA("Beam") then
		p.Texture = tostring(inst.Texture)
		p.Width0 = inst.Width0
		p.Width1 = inst.Width1
		p.LightEmission = inst.LightEmission
		p.FaceCamera = inst.FaceCamera
	elseif inst:IsA("Trail") then
		p.Texture = tostring(inst.Texture)
		p.Lifetime = inst.Lifetime
		p.MinLength = inst.MinLength
		p.LightEmission = inst.LightEmission
	elseif inst:IsA("GuiObject") then
		p.Position = udim2ToTable(inst.Position)
		p.Size = udim2ToTable(inst.Size)
		p.AnchorPoint = vec3ToTable(Vector3.new(inst.AnchorPoint.X, inst.AnchorPoint.Y, 0))
		p.BackgroundColor3 = color3ToTable(inst.BackgroundColor3)
		p.BackgroundTransparency = inst.BackgroundTransparency
		p.BorderSizePixel = inst.BorderSizePixel
		p.Visible = inst.Visible
		p.ZIndex = inst.ZIndex
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			p.Text = inst.Text
			p.TextColor3 = color3ToTable(inst.TextColor3)
			p.TextSize = inst.TextSize
			p.TextScaled = inst.TextScaled
			p.Font = inst.Font.Name
		elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			p.Image = tostring(inst.Image)
			p.ImageColor3 = color3ToTable(inst.ImageColor3)
			p.ImageTransparency = inst.ImageTransparency
		end
	elseif inst:IsA("LayerCollector") then
		p.Enabled = inst.Enabled
		p.ResetOnSpawn = safeGet(inst, "ResetOnSpawn")
	elseif inst:IsA("UICorner") then
		local cr = inst.CornerRadius
		p.CornerRadius = { cr.Scale, cr.Offset }
	elseif inst:IsA("UIStroke") then
		p.Color = color3ToTable(inst.Color)
		p.Thickness = inst.Thickness
		p.Transparency = inst.Transparency
	elseif inst:IsA("UIPadding") then
		p.PaddingTop = { inst.PaddingTop.Scale, inst.PaddingTop.Offset }
		p.PaddingBottom = { inst.PaddingBottom.Scale, inst.PaddingBottom.Offset }
		p.PaddingLeft = { inst.PaddingLeft.Scale, inst.PaddingLeft.Offset }
		p.PaddingRight = { inst.PaddingRight.Scale, inst.PaddingRight.Offset }
	elseif inst:IsA("UIScale") then
		p.Scale = inst.Scale
	elseif inst:IsA("UIListLayout") or inst:IsA("UIGridLayout") then
		p.Padding = { inst.Padding.Scale, inst.Padding.Offset }
		p.SortOrder = inst.SortOrder.Name
	elseif inst:IsA("ValueBase") then
		local val = inst.Value
		local tVal = typeof(val)
		if tVal == "Color3" then
			p.Value = color3ToTable(val)
		elseif tVal == "Vector3" then
			p.Value = vec3ToTable(val)
		elseif tVal == "CFrame" then
			p.Value = cframeToComponents(val)
		else
			p.Value = val
		end
	end

	for _, child in ipairs(inst:GetChildren()) do
		local cNode = serializeNode(child, false)
		if cNode then
			table.insert(node.Children, cNode)
		end
	end
	return node
end

local function passesFilter(className)
	local isMesh = (className == "MeshPart" or className == "SpecialMesh")
	local isUi = (
		className == "Decal" or className == "Texture" or
		className == "TextLabel" or className == "TextButton" or className == "TextBox" or
		className == "ImageLabel" or className == "ImageButton" or
		className == "Frame" or className == "ScrollingFrame" or
		className == "ScreenGui" or className == "BillboardGui" or className == "SurfaceGui" or
		className == "UICorner" or className == "UIStroke" or className == "UIPadding" or
		className == "UIScale" or className == "UIListLayout" or className == "UIGridLayout"
	)
	if isMesh then return includeMeshFilter end
	if isUi then return includeUiFilter end
	return includeOtherFilter
end

local studioFolderCached = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local getMeshFnCached = studioFolderCached and studioFolderCached:FindFirstChild("GetMeshInfoServerFunction")
local meshCache = {}

local function buildMeshPart(node)
	local p = node.Props or {}
	local meshIdStr = tostring(p.MeshId or "")
	local texIdStr = tostring(p.TextureID or "")
	local assetIdMatch = meshIdStr:match("%d+")

	if fastMeshMode then
		local mp = Instance.new("Part")
		mp.Name = tostring(node.Name or "MeshPart")
		mp.Size = tableToVec3(p.Size, Vector3.new(10, 10, 10))
		if meshIdStr ~= "" then
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.FileMesh
			sm.MeshId = meshIdStr
			sm.Scale = Vector3.new(1, 1, 1)
			if texIdStr ~= "" then sm.TextureId = texIdStr end
			sm.Parent = mp
		end
		return mp
	end

	if assetIdMatch and tonumber(assetIdMatch) and tonumber(assetIdMatch) > 999 then
		local key = assetIdMatch .. "|" .. texIdStr
		local cached = meshCache[key]
		if not cached then
			local meshUri = meshIdStr
			if getMeshFnCached and getMeshFnCached:IsA("RemoteFunction") then
				pcall(function()
					local _, r2, r3 = getMeshFnCached:InvokeServer(assetIdMatch)
					if type(r2) == "string" and r2 ~= "" then meshUri = r2 end
					if type(r3) == "string" and r3 ~= "" then texIdStr = r3 end
				end)
			end
			local uri = meshUri:find("://", 2, true) and meshUri or ("rbxassetid://" .. assetIdMatch)
			local meshInst = nil
			pcall(function()
				meshInst = AssetService:CreateMeshPartAsync(Content.fromUri(uri))
			end)
			cached = { template = meshInst, tex = texIdStr }
			meshCache[key] = cached
		end
		if cached.template then
			local cloneMesh = cached.template:Clone()
			if cached.tex and cached.tex ~= "" then cloneMesh.TextureID = cached.tex end
			return cloneMesh
		end
	end

	local fb = Instance.new("Part")
	fb.Size = tableToVec3(p.Size, Vector3.new(10, 10, 10))
	return fb
end

local function applySurface(part, propName, surfaceName)
	if surfaceName and Enum.SurfaceType[surfaceName] then
		safeSet(part, propName, Enum.SurfaceType[surfaceName])
	end
end

local function applyBasePartExact(inst, p)
	if not inst:IsA("BasePart") then return end
	inst.Anchored = (p.Anchored ~= nil) and (p.Anchored == true) or true
	inst.CanCollide = (p.CanCollide ~= nil) and (p.CanCollide == true) or false
	safeSet(inst, "CanTouch", (p.CanTouch ~= nil) and (p.CanTouch == true) or true)
	safeSet(inst, "CanQuery", (p.CanQuery ~= nil) and (p.CanQuery == true) or true)
	safeSet(inst, "CastShadow", (p.CastShadow ~= nil) and (p.CastShadow == true) or true)

	if inst:IsA("Part") and p.Shape and Enum.PartType[p.Shape] then
		inst.Shape = Enum.PartType[p.Shape]
	end
	inst.Size = tableToVec3(p.Size, Vector3.new(4, 1, 2))
	inst.Color = tableToColor3(p.Color)
	inst.Transparency = tonumber(p.Transparency) or 0
	inst.Reflectance = tonumber(p.Reflectance) or 0
	if p.Material and Enum.Material[p.Material] then
		inst.Material = Enum.Material[p.Material]
	end
	if type(p.MaterialVariant) == "string" and p.MaterialVariant ~= "" then
		safeSet(inst, "MaterialVariant", p.MaterialVariant)
	end
	if inst:IsA("MeshPart") and p.DoubleSided ~= nil then
		safeSet(inst, "DoubleSided", p.DoubleSided == true)
	end

	applySurface(inst, "TopSurface", p.TopSurface)
	applySurface(inst, "BottomSurface", p.BottomSurface)
	applySurface(inst, "FrontSurface", p.FrontSurface)
	applySurface(inst, "BackSurface", p.BackSurface)
	applySurface(inst, "LeftSurface", p.LeftSurface)
	applySurface(inst, "RightSurface", p.RightSurface)
	inst.CFrame = componentsToCFrame(p.CFrame)
end

local function deserializeNode(node, parentInst, createdRoots, stats, deferredModels)
	if cancelRequested then return nil end
	if type(node) ~= "table" or type(node.ClassName) ~= "string" then return nil end
	if BLOCKED_CLASSES[node.ClassName] then return nil end
	if not passesFilter(node.ClassName) then return nil end

	local p = node.Props or {}
	local inst
	if node.ClassName == "MeshPart" then
		inst = buildMeshPart(node)
	else
		local ok, created = pcall(function() return Instance.new(node.ClassName) end)
		if not ok or not created then return nil end
		inst = created
	end

	inst.Name = tostring(node.Name or node.ClassName)
	safeSet(inst, "Archivable", true)

	if inst:IsA("BasePart") then
		applyBasePartExact(inst, p)
	elseif inst:IsA("Decal") or inst:IsA("Texture") then
		inst.Texture = tostring(p.Texture or "")
		if p.Face and Enum.NormalId[p.Face] then inst.Face = Enum.NormalId[p.Face] end
		inst.Color3 = tableToColor3(p.Color3, Color3.fromRGB(255, 255, 255))
		inst.Transparency = tonumber(p.Transparency) or 0
		safeSet(inst, "ZIndex", tonumber(p.ZIndex) or 1)
		if inst:IsA("Texture") then
			inst.StudsPerTileU = tonumber(p.StudsPerTileU) or 2
			inst.StudsPerTileV = tonumber(p.StudsPerTileV) or 2
			inst.OffsetStudsU = tonumber(p.OffsetStudsU) or 0
			inst.OffsetStudsV = tonumber(p.OffsetStudsV) or 0
		end
	elseif inst:IsA("SpecialMesh") then
		if p.MeshType and Enum.MeshType[p.MeshType] then inst.MeshType = Enum.MeshType[p.MeshType] end
		inst.MeshId = tostring(p.MeshId or "")
		inst.TextureId = tostring(p.TextureId or "")
		inst.Scale = tableToVec3(p.Scale, Vector3.new(1, 1, 1))
		inst.Offset = tableToVec3(p.Offset, Vector3.new(0, 0, 0))
		inst.VertexColor = tableToVec3(p.VertexColor, Vector3.new(1, 1, 1))
	elseif inst:IsA("SurfaceAppearance") then
		if p.ColorMap and p.ColorMap ~= "" then safeSet(inst, "ColorMap", tostring(p.ColorMap)) end
		if p.NormalMap and p.NormalMap ~= "" then safeSet(inst, "NormalMap", tostring(p.NormalMap)) end
		if p.RoughnessMap and p.RoughnessMap ~= "" then safeSet(inst, "RoughnessMap", tostring(p.RoughnessMap)) end
		if p.MetalnessMap and p.MetalnessMap ~= "" then safeSet(inst, "MetalnessMap", tostring(p.MetalnessMap)) end
		safeSet(inst, "Color", tableToColor3(p.Color, Color3.fromRGB(255, 255, 255)))
		if p.AlphaMode and Enum.AlphaMode[p.AlphaMode] then
			safeSet(inst, "AlphaMode", Enum.AlphaMode[p.AlphaMode])
		end
	elseif inst:IsA("Attachment") then
		inst.CFrame = componentsToCFrame(p.CFrame)
		safeSet(inst, "Visible", p.Visible == true)
	elseif inst:IsA("Light") then
		inst.Color = tableToColor3(p.Color, Color3.fromRGB(255, 255, 255))
		inst.Brightness = tonumber(p.Brightness) or 1
		safeSet(inst, "Range", tonumber(p.Range) or 8)
		inst.Shadows = p.Shadows == true
		inst.Enabled = p.Enabled ~= false
		if inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
			inst.Angle = tonumber(p.Angle) or 90
			if p.Face and Enum.NormalId[p.Face] then inst.Face = Enum.NormalId[p.Face] end
		end
	elseif inst:IsA("Atmosphere") then
		safeSet(inst, "Density", tonumber(p.Density) or 0.395)
		safeSet(inst, "Offset", tonumber(p.Offset) or 0)
		safeSet(inst, "Color", tableToColor3(p.Color, Color3.fromRGB(199, 170, 107)))
		safeSet(inst, "Decay", tableToColor3(p.Decay, Color3.fromRGB(92, 67, 45)))
		safeSet(inst, "Glare", tonumber(p.Glare) or 0)
		safeSet(inst, "Haze", tonumber(p.Haze) or 0)
	elseif inst:IsA("BloomEffect") then
		inst.Enabled = p.Enabled ~= false
		inst.Intensity = tonumber(p.Intensity) or 1
		inst.Size = tonumber(p.Size) or 24
		inst.Threshold = tonumber(p.Threshold) or 2
	elseif inst:IsA("BlurEffect") then
		inst.Enabled = p.Enabled ~= false
		inst.Size = tonumber(p.Size) or 24
	elseif inst:IsA("ColorCorrectionEffect") then
		inst.Enabled = p.Enabled ~= false
		inst.Brightness = tonumber(p.Brightness) or 0
		inst.Contrast = tonumber(p.Contrast) or 0
		inst.Saturation = tonumber(p.Saturation) or 0
		inst.TintColor = tableToColor3(p.TintColor, Color3.fromRGB(255, 255, 255))
	elseif inst:IsA("SunRaysEffect") then
		inst.Enabled = p.Enabled ~= false
		inst.Intensity = tonumber(p.Intensity) or 0.25
		inst.Spread = tonumber(p.Spread) or 1
	elseif inst:IsA("Sound") then
		inst.SoundId = tostring(p.SoundId or "")
		inst.Volume = tonumber(p.Volume) or 0.5
		inst.PlaybackSpeed = tonumber(p.PlaybackSpeed) or 1
		inst.Looped = p.Looped == true
		if p.RollOffMaxDistance then inst.RollOffMaxDistance = tonumber(p.RollOffMaxDistance) or 10000 end
		if p.RollOffMinDistance then inst.RollOffMinDistance = tonumber(p.RollOffMinDistance) or 10 end
	elseif inst:IsA("ParticleEmitter") then
		inst.Texture = tostring(p.Texture or "")
		inst.Rate = tonumber(p.Rate) or 20
		inst.Enabled = p.Enabled ~= false
		inst.LightEmission = tonumber(p.LightEmission) or 0
		inst.LightInfluence = tonumber(p.LightInfluence) or 1
	elseif inst:IsA("Beam") then
		inst.Texture = tostring(p.Texture or "")
		inst.Width0 = tonumber(p.Width0) or 1
		inst.Width1 = tonumber(p.Width1) or 1
		inst.LightEmission = tonumber(p.LightEmission) or 0
		inst.FaceCamera = p.FaceCamera == true
	elseif inst:IsA("Trail") then
		inst.Texture = tostring(p.Texture or "")
		inst.Lifetime = tonumber(p.Lifetime) or 2
		inst.MinLength = tonumber(p.MinLength) or 0.1
		inst.LightEmission = tonumber(p.LightEmission) or 0
	elseif inst:IsA("GuiObject") then
		inst.Position = tableToUdim2(p.Position, UDim2.new())
		inst.Size = tableToUdim2(p.Size, UDim2.fromOffset(100, 40))
		local ap = tableToVec3(p.AnchorPoint, Vector3.zero)
		inst.AnchorPoint = Vector2.new(ap.X, ap.Y)
		inst.BackgroundColor3 = tableToColor3(p.BackgroundColor3, Color3.fromRGB(255, 255, 255))
		inst.BackgroundTransparency = tonumber(p.BackgroundTransparency) or 0
		inst.BorderSizePixel = tonumber(p.BorderSizePixel) or 0
		inst.Visible = p.Visible ~= false
		inst.ZIndex = tonumber(p.ZIndex) or 1
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			inst.Text = tostring(p.Text or "")
			inst.TextColor3 = tableToColor3(p.TextColor3, Color3.fromRGB(255, 255, 255))
			inst.TextSize = tonumber(p.TextSize) or 14
			inst.TextScaled = p.TextScaled == true
			if p.Font and Enum.Font[p.Font] then inst.Font = Enum.Font[p.Font] end
		elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			inst.Image = tostring(p.Image or "")
			inst.ImageColor3 = tableToColor3(p.ImageColor3, Color3.fromRGB(255, 255, 255))
			inst.ImageTransparency = tonumber(p.ImageTransparency) or 0
		end
	elseif inst:IsA("LayerCollector") then
		inst.Enabled = p.Enabled ~= false
		if p.ResetOnSpawn ~= nil then safeSet(inst, "ResetOnSpawn", p.ResetOnSpawn == true) end
	elseif inst:IsA("UICorner") and type(p.CornerRadius) == "table" then
		inst.CornerRadius = UDim.new(tonumber(p.CornerRadius[1]) or 0, tonumber(p.CornerRadius[2]) or 8)
	elseif inst:IsA("UIStroke") then
		inst.Color = tableToColor3(p.Color, Color3.fromRGB(255, 255, 255))
		inst.Thickness = tonumber(p.Thickness) or 1
		inst.Transparency = tonumber(p.Transparency) or 0
	elseif inst:IsA("UIPadding") then
		if type(p.PaddingTop) == "table" then inst.PaddingTop = UDim.new(tonumber(p.PaddingTop[1]) or 0, tonumber(p.PaddingTop[2]) or 0) end
		if type(p.PaddingBottom) == "table" then inst.PaddingBottom = UDim.new(tonumber(p.PaddingBottom[1]) or 0, tonumber(p.PaddingBottom[2]) or 0) end
		if type(p.PaddingLeft) == "table" then inst.PaddingLeft = UDim.new(tonumber(p.PaddingLeft[1]) or 0, tonumber(p.PaddingLeft[2]) or 0) end
		if type(p.PaddingRight) == "table" then inst.PaddingRight = UDim.new(tonumber(p.PaddingRight[1]) or 0, tonumber(p.PaddingRight[2]) or 0) end
	elseif inst:IsA("UIScale") then
		safeSet(inst, "Scale", tonumber(p.Scale) or 1)
	elseif inst:IsA("UIListLayout") or inst:IsA("UIGridLayout") then
		if type(p.Padding) == "table" then inst.Padding = UDim.new(tonumber(p.Padding[1]) or 0, tonumber(p.Padding[2]) or 0) end
		if p.SortOrder and Enum.SortOrder[p.SortOrder] then safeSet(inst, "SortOrder", Enum.SortOrder[p.SortOrder]) end
	elseif inst:IsA("ValueBase") and p.Value ~= nil then
		if inst:IsA("Color3Value") then
			inst.Value = tableToColor3(p.Value, Color3.new(1, 1, 1))
		elseif inst:IsA("Vector3Value") then
			inst.Value = tableToVec3(p.Value, Vector3.zero)
		elseif inst:IsA("CFrameValue") then
			inst.Value = componentsToCFrame(p.Value)
		else
			safeSet(inst, "Value", p.Value)
		end
	end

	if type(node.Attributes) == "table" then
		for attrName, encEntry in pairs(node.Attributes) do
			local decVal = decodeAttributeValue(encEntry)
			if decVal ~= nil then
				pcall(function() inst:SetAttribute(attrName, decVal) end)
			end
		end
	end

	if type(node.Tags) == "table" then
		for _, tagName in ipairs(node.Tags) do
			if type(tagName) == "string" and tagName ~= "" then
				pcall(function() CollectionService:AddTag(inst, tagName) end)
			end
		end
	end

	if inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Folder") then
		if inst:GetAttribute("SL_Anchored") == nil then
			pcall(function()
				inst:SetAttribute("SL_Anchored", inst:IsA("BasePart") and inst.Anchored or true)
			end)
		end
		if inst:GetAttribute("SL_CanCollide") == nil then
			pcall(function()
				inst:SetAttribute("SL_CanCollide", inst:IsA("BasePart") and inst.CanCollide or true)
			end)
		end
	end

	if type(node.Children) == "table" then
		for _, childNode in ipairs(node.Children) do
			if cancelRequested then break end
			deserializeNode(childNode, inst, nil, stats, deferredModels)
		end
	end

	if inst:IsA("Model") and deferredModels then
		table.insert(deferredModels, { model = inst, props = p })
	end

	local okParent = pcall(function()
		inst.Parent = parentInst or Workspace
	end)
	if not okParent then
		pcall(function() inst:Destroy() end)
		return nil
	end

	if inst:IsA("BasePart") and p.CFrame then
		pcall(function()
			inst.CFrame = componentsToCFrame(p.CFrame)
		end)
	end

	stats.count += 1
	stats.sinceYield += 1

	if (not parentInst or parentInst == Workspace) and createdRoots then
		table.insert(createdRoots, inst)
	end

	if stats.sinceYield >= 200 then
		stats.sinceYield = 0
		setProgress(stats.count, stats.totalHint, "Memuat objek...")
		task.wait()
	end
	return inst
end

local function runCopyMap()
	clearLog()
	cancelRequested = false
	autoMapFile = getDefaultMapFileName()
	local fileName = sanitizeMapFileName(FileNameBox.Text, autoMapFile)
	FileNameBox.Text = fileName

	if type(writefile) ~= "function" then
		appendLog("[ERROR] writefile() tidak tersedia.")
		return
	end

	local selectedEntries = {}
	for _, s in ipairs(TARGET_SERVICES) do
		if s.selected then table.insert(selectedEntries, s) end
	end
	if #selectedEntries == 0 then
		appendLog("[WARN] Pilih minimal 1 service terlebih dahulu.")
		return
	end

	appendLog("[COPY] Menyalin ke " .. fileName .. "...")
	local bundles = {}
	local totalItems = 0

	for idx, svc in ipairs(selectedEntries) do
		if cancelRequested then
			appendLog("[BATAL] Copy dibatalkan.")
			setProgress(0, 1, "Dibatalkan")
			return
		end
		setProgress(idx - 1, #selectedEntries, "Scan " .. svc.name)
		local svcNodes = {}
		local isWs = (svc.ref == Workspace)
		for _, child in ipairs(svc.ref:GetChildren()) do
			local n = serializeNode(child, isWs)
			if n then table.insert(svcNodes, n) end
		end
		table.insert(bundles, { service = svc.name, objects = svcNodes })
		task.wait()
	end

	local function countNodes(list)
		for _, item in ipairs(list) do
			totalItems += 1
			if type(item.Children) == "table" then countNodes(item.Children) end
		end
	end
	for _, b in ipairs(bundles) do countNodes(b.objects) end

	local payload = {
		version = "9.0-OMNI",
		sourcePlaceId = game.PlaceId,
		fileName = fileName,
		totalItems = totalItems,
		services = bundles,
	}

	local okEnc, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
	if not okEnc then
		appendLog("[ERROR] Gagal encode: " .. tostring(encoded))
		return
	end

	local okWrite, errWrite = pcall(function() writefile(fileName, encoded) end)
	if not okWrite then
		appendLog("[ERROR] Gagal simpan: " .. tostring(errWrite))
		return
	end

	setProgress(totalItems, math.max(totalItems, 1), "Selesai")
	appendLog("[OK] Tersimpan: " .. fileName .. " (" .. totalItems .. " item)")
end

local function runImportMap()
	clearLog()
	cancelRequested = false
	local tStart = os.clock()
	local fileName = sanitizeMapFileName(FileNameBox.Text, autoMapFile)

	if type(readfile) ~= "function" then
		appendLog("[ERROR] readfile() tidak tersedia.")
		return
	end
	if type(isfile) == "function" and not isfile(fileName) then
		appendLog("[ERROR] File tidak ada: " .. fileName)
		return
	end

	local okRead, raw = pcall(function() return readfile(fileName) end)
	if not okRead or not raw then
		appendLog("[ERROR] Gagal baca file.")
		return
	end

	local okDec, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
	if not okDec or type(decoded) ~= "table" then
		appendLog("[ERROR] Format file tidak valid.")
		return
	end

	local createdRoots = {}
	local deferredModels = {}
	local totalHint = tonumber(decoded.totalItems) or 500
	local stats = { count = 0, sinceYield = 0, totalHint = math.max(totalHint, 1) }

	local serviceGroups = decoded.services
	if type(serviceGroups) == "table" then
		for _, grp in ipairs(serviceGroups) do
			if cancelRequested then break end
			local parentTarget = Workspace
			if grp.service == "Lighting" then parentTarget = Lighting
			elseif grp.service == "ReplicatedStorage" then parentTarget = ReplicatedStorage
			elseif grp.service == "StarterGui" then parentTarget = StarterGui
			elseif grp.service == "StarterPack" then parentTarget = StarterPack
			elseif grp.service == "SoundService" then parentTarget = SoundService
			elseif grp.service == "Teams" then parentTarget = Teams end

			for _, node in ipairs(grp.objects or {}) do
				if cancelRequested then break end
				deserializeNode(node, parentTarget, createdRoots, stats, deferredModels)
			end
		end
	elseif type(decoded.objects) == "table" then
		for _, node in ipairs(decoded.objects) do
			if cancelRequested then break end
			deserializeNode(node, Workspace, createdRoots, stats, deferredModels)
		end
	end

	for _, mItem in ipairs(deferredModels) do
		local mdl = mItem.model
		local pr = mItem.props or {}
		if mdl and mdl.Parent then
			if not mdl.PrimaryPart then
				local firstPart = mdl:FindFirstChildWhichIsA("BasePart", true)
				if firstPart then mdl.PrimaryPart = firstPart end
			end
			if pr.PrimaryPartName and type(pr.PrimaryPartName) == "string" then
				local foundByName = mdl:FindFirstChild(pr.PrimaryPartName, true)
				if foundByName and foundByName:IsA("BasePart") then
					mdl.PrimaryPart = foundByName
				end
			end
			if pr.ModelStreamingMode and Enum.ModelStreamingMode[pr.ModelStreamingMode] then
				safeSet(mdl, "ModelStreamingMode", Enum.ModelStreamingMode[pr.ModelStreamingMode])
			end
		end
	end

	local studioGui = PlayerGui:FindFirstChild("StudioGui")
	local explorerPanel = studioGui and studioGui:FindFirstChild("ExplorerPanel")
	local setSelectionFn = explorerPanel and explorerPanel:FindFirstChild("SetSelection")
	if setSelectionFn and setSelectionFn:IsA("BindableFunction") and #createdRoots > 0 then
		pcall(function() setSelectionFn:Invoke(createdRoots) end)
	end

	local elapsed = string.format("%.2f", os.clock() - tStart)
	setProgress(stats.count, math.max(stats.count, totalHint), cancelRequested and "Dibatalkan" or "Selesai")
	appendLog("[DONE] " .. elapsed .. "s | Instance: " .. stats.count)
end

bindButton(ActionButton, function()
	if isBusy then return end
	isBusy = true
	FileNameBox:ReleaseFocus()
	if activeTab == "Copy" then
		runCopyMap()
		if ImportPanel.Visible then refreshFileList() end
	else
		runImportMap()
	end
	isBusy = false
end)
