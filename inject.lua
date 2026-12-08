local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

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

-- Panel utama persegi empat sedang (440 x 330)
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(440, 330)
MainFrame.Position = UDim2.new(0.5, -220, 0.5, -165)
MainFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(60, 65, 78)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

-- Drag bar
local HeaderBar = Instance.new("Frame")
HeaderBar.Size = UDim2.new(1, 0, 0, 26)
HeaderBar.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
HeaderBar.BorderSizePixel = 0
HeaderBar.Active = true
HeaderBar.Parent = MainFrame
Instance.new("UICorner", HeaderBar).CornerRadius = UDim.new(0, 8)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -16, 1, 0)
TitleLabel.Position = UDim2.fromOffset(10, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "SL Bridge v8 - Fast All Part / Mesh / Decal"
TitleLabel.TextColor3 = Color3.fromRGB(235, 238, 245)
TitleLabel.TextSize = 12
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = HeaderBar

do
	local dragging = false
	local dragInput, dragStart, startPos
	HeaderBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = MainFrame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	HeaderBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local delta = input.Position - dragStart
			MainFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
end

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

local function getPlaceFileName()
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
	return cleaned .. ".json"
end

local autoPlaceFile = getPlaceFileName()

-- 2 Tab: 1. Copy | 2. Import
local TabContainer = Instance.new("Frame")
TabContainer.Size = UDim2.new(1, -20, 0, 26)
TabContainer.Position = UDim2.fromOffset(10, 30)
TabContainer.BackgroundTransparency = 1
TabContainer.Parent = MainFrame

local CopyTabBtn = Instance.new("TextButton")
CopyTabBtn.Size = UDim2.new(0.5, -4, 1, 0)
CopyTabBtn.Position = UDim2.fromOffset(0, 0)
CopyTabBtn.BackgroundColor3 = Color3.fromRGB(52, 96, 175)
CopyTabBtn.Text = "1. Copy"
CopyTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CopyTabBtn.TextSize = 12
CopyTabBtn.Font = Enum.Font.GothamBold
CopyTabBtn.AutoButtonColor = true
CopyTabBtn.Parent = TabContainer
Instance.new("UICorner", CopyTabBtn).CornerRadius = UDim.new(0, 6)

local ImportTabBtn = Instance.new("TextButton")
ImportTabBtn.Size = UDim2.new(0.5, -4, 1, 0)
ImportTabBtn.Position = UDim2.new(0.5, 4, 0, 0)
ImportTabBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 55)
ImportTabBtn.Text = "2. Import"
ImportTabBtn.TextColor3 = Color3.fromRGB(190, 196, 210)
ImportTabBtn.TextSize = 12
ImportTabBtn.Font = Enum.Font.GothamBold
ImportTabBtn.AutoButtonColor = true
ImportTabBtn.Parent = TabContainer
Instance.new("UICorner", ImportTabBtn).CornerRadius = UDim.new(0, 6)

-- Mode Mesh (Fast vs Full) + Input nama file JSON
local ModeRow = Instance.new("Frame")
ModeRow.Size = UDim2.new(1, -20, 0, 22)
ModeRow.Position = UDim2.fromOffset(10, 60)
ModeRow.BackgroundTransparency = 1
ModeRow.Parent = MainFrame

local fastMeshMode = true
local MeshModeBtn = Instance.new("TextButton")
MeshModeBtn.Size = UDim2.fromOffset(96, 22)
MeshModeBtn.Position = UDim2.fromOffset(0, 0)
MeshModeBtn.BackgroundColor3 = Color3.fromRGB(45, 52, 68)
MeshModeBtn.Text = "Mesh: Fast"
MeshModeBtn.TextColor3 = Color3.fromRGB(165, 210, 255)
MeshModeBtn.TextSize = 10
MeshModeBtn.Font = Enum.Font.GothamBold
MeshModeBtn.Parent = ModeRow
Instance.new("UICorner", MeshModeBtn).CornerRadius = UDim.new(0, 5)

bindButton(MeshModeBtn, function()
	fastMeshMode = not fastMeshMode
	MeshModeBtn.Text = fastMeshMode and "Mesh: Fast" or "Mesh: Full"
end)

local FileNameBox = Instance.new("TextBox")
FileNameBox.Size = UDim2.new(1, -102, 1, 0)
FileNameBox.Position = UDim2.fromOffset(102, 0)
FileNameBox.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
FileNameBox.Text = autoPlaceFile
FileNameBox.PlaceholderText = "Nama file .json (otomatis nama place)"
FileNameBox.TextColor3 = Color3.fromRGB(220, 225, 235)
FileNameBox.TextSize = 11
FileNameBox.Font = Enum.Font.Code
FileNameBox.ClearTextOnFocus = false
FileNameBox.Parent = ModeRow
Instance.new("UICorner", FileNameBox).CornerRadius = UDim.new(0, 5)

-- List File Frame (tampil di tab Import)
local FileListFrame = Instance.new("ScrollingFrame")
FileListFrame.Size = UDim2.new(1, -20, 0, 54)
FileListFrame.Position = UDim2.fromOffset(10, 86)
FileListFrame.BackgroundColor3 = Color3.fromRGB(18, 21, 28)
FileListFrame.BorderSizePixel = 0
FileListFrame.ScrollBarThickness = 3
FileListFrame.CanvasSize = UDim2.fromOffset(0, 0)
FileListFrame.Visible = false
FileListFrame.Parent = MainFrame
Instance.new("UICorner", FileListFrame).CornerRadius = UDim.new(0, 6)

local FileListStroke = Instance.new("UIStroke")
FileListStroke.Color = Color3.fromRGB(52, 62, 82)
FileListStroke.Thickness = 1
FileListStroke.Parent = FileListFrame

local FileListLayout = Instance.new("UIListLayout")
FileListLayout.Padding = UDim.new(0, 3)
FileListLayout.SortOrder = Enum.SortOrder.LayoutOrder
FileListLayout.Parent = FileListFrame

-- Pembuat 2 Console dengan update batch
local function createConsole(titleText, yPos, heightPx)
	local boxFrame = Instance.new("Frame")
	boxFrame.Size = UDim2.new(1, -20, 0, heightPx)
	boxFrame.Position = UDim2.fromOffset(10, yPos)
	boxFrame.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
	boxFrame.BorderSizePixel = 0
	boxFrame.Parent = MainFrame
	Instance.new("UICorner", boxFrame).CornerRadius = UDim.new(0, 6)

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(45, 50, 62)
	stroke.Thickness = 1
	stroke.Parent = boxFrame

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -12, 0, 15)
	lbl.Position = UDim2.fromOffset(6, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = titleText
	lbl.TextColor3 = Color3.fromRGB(140, 165, 220)
	lbl.TextSize = 10
	lbl.Font = Enum.Font.GothamBold
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = boxFrame

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -10, 1, -18)
	scroll.Position = UDim2.fromOffset(5, 17)
	scroll.BackgroundTransparency = 1
	scroll.ScrollBarThickness = 3
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = boxFrame

	local logText = Instance.new("TextLabel")
	logText.Size = UDim2.new(1, -4, 0, 0)
	logText.AutomaticSize = Enum.AutomaticSize.Y
	logText.BackgroundTransparency = 1
	logText.Text = "Siap..."
	logText.TextColor3 = Color3.fromRGB(205, 212, 225)
	logText.TextSize = 10
	logText.Font = Enum.Font.Code
	logText.TextWrapped = true
	logText.TextXAlignment = Enum.TextXAlignment.Left
	logText.TextYAlignment = Enum.TextYAlignment.Top
	logText.Parent = scroll

	local pending = {}
	local flushScheduled = false

	local function flush()
		flushScheduled = false
		if #pending == 0 then return end
		local joined = table.concat(pending, "\n")
		table.clear(pending)
		if logText.Text == "" then
			logText.Text = joined
		else
			logText.Text = logText.Text .. "\n" .. joined
		end
		scroll.CanvasSize = UDim2.fromOffset(0, logText.AbsoluteSize.Y + 8)
		scroll.CanvasPosition = Vector2.new(0, math.max(0, logText.AbsoluteSize.Y - scroll.AbsoluteSize.Y))
	end

	return boxFrame, function(msg)
		table.insert(pending, tostring(msg))
		if not flushScheduled then
			flushScheduled = true
			task.defer(flush)
		end
	end, function()
		table.clear(pending)
		logText.Text = ""
		scroll.CanvasSize = UDim2.fromOffset(0, 0)
	end
end

local Console1Frame, logCopy, clearCopyLog = createConsole("Console 1: Copy All Part / Mesh / Decal", 86, 86)
local Console2Frame, logImport, clearImportLog = createConsole("Console 2: Fast Import ke SL Studio Lite", 177, 86)

local function refreshJsonFileList()
	for _, child in ipairs(FileListFrame:GetChildren()) do
		if child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	if type(listfiles) ~= "function" then
		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, -8, 0, 20)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "listfiles() tidak tersedia di executor ini."
		emptyLbl.TextColor3 = Color3.fromRGB(210, 140, 140)
		emptyLbl.TextSize = 10
		emptyLbl.Font = Enum.Font.Code
		emptyLbl.TextXAlignment = Enum.TextXAlignment.Left
		emptyLbl.Parent = FileListFrame
		return
	end

	local foundFiles = {}
	local okList, entries = pcall(function() return listfiles("") end)
	if not okList or type(entries) ~= "table" then
		okList, entries = pcall(function() return listfiles(".") end)
	end

	if okList and type(entries) == "table" then
		for _, fullPath in ipairs(entries) do
			local strPath = tostring(fullPath)
			if strPath:match("%.json$") then
				local shortName = strPath:match("([^/\\]+)$") or strPath
				table.insert(foundFiles, { full = strPath, name = shortName })
			end
		end
	end

	if #foundFiles == 0 then
		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, -8, 0, 20)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "Belum ada file .json tersimpan."
		emptyLbl.TextColor3 = Color3.fromRGB(175, 182, 198)
		emptyLbl.TextSize = 10
		emptyLbl.Font = Enum.Font.Code
		emptyLbl.TextXAlignment = Enum.TextXAlignment.Left
		emptyLbl.Parent = FileListFrame
		FileListFrame.CanvasSize = UDim2.fromOffset(0, 24)
		return
	end

	for idx, item in ipairs(foundFiles) do
		local fileBtn = Instance.new("TextButton")
		fileBtn.Size = UDim2.new(1, -6, 0, 20)
		fileBtn.BackgroundColor3 = Color3.fromRGB(30, 36, 48)
		fileBtn.Text = "  " .. item.name
		fileBtn.TextColor3 = Color3.fromRGB(185, 220, 255)
		fileBtn.TextSize = 10
		fileBtn.Font = Enum.Font.Code
		fileBtn.TextXAlignment = Enum.TextXAlignment.Left
		fileBtn.LayoutOrder = idx
		fileBtn.Parent = FileListFrame
		Instance.new("UICorner", fileBtn).CornerRadius = UDim.new(0, 4)

		bindButton(fileBtn, function()
			FileNameBox.Text = item.name
			logImport("[FILE] Dipilih: " .. item.name)
		end)
	end

	FileListFrame.CanvasSize = UDim2.fromOffset(0, (#foundFiles * 23) + 4)
end

-- Tombol tengah bawah
local ActionButton = Instance.new("TextButton")
ActionButton.Size = UDim2.fromOffset(190, 32)
ActionButton.Position = UDim2.new(0.5, -95, 1, -39)
ActionButton.BackgroundColor3 = Color3.fromRGB(46, 134, 92)
ActionButton.Text = "Copy All Workspace"
ActionButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ActionButton.TextSize = 12
ActionButton.Font = Enum.Font.GothamBold
ActionButton.AutoButtonColor = true
ActionButton.ZIndex = 5
ActionButton.Parent = MainFrame
Instance.new("UICorner", ActionButton).CornerRadius = UDim.new(0, 6)

local activeTab = "Copy"
local function setTab(tabName)
	activeTab = tabName
	if tabName == "Copy" then
		CopyTabBtn.BackgroundColor3 = Color3.fromRGB(52, 96, 175)
		CopyTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		ImportTabBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 55)
		ImportTabBtn.TextColor3 = Color3.fromRGB(190, 196, 210)
		ActionButton.Text = "Copy All Workspace"
		ActionButton.BackgroundColor3 = Color3.fromRGB(46, 134, 92)

		FileListFrame.Visible = false
		Console1Frame.Position = UDim2.fromOffset(10, 86)
		Console1Frame.Size = UDim2.new(1, -20, 0, 86)
		Console2Frame.Position = UDim2.fromOffset(10, 177)
		Console2Frame.Size = UDim2.new(1, -20, 0, 86)
	else
		ImportTabBtn.BackgroundColor3 = Color3.fromRGB(52, 96, 175)
		ImportTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		CopyTabBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 55)
		CopyTabBtn.TextColor3 = Color3.fromRGB(190, 196, 210)
		ActionButton.Text = "Fast Import"
		ActionButton.BackgroundColor3 = Color3.fromRGB(168, 108, 36)

		FileListFrame.Visible = true
		Console1Frame.Position = UDim2.fromOffset(10, 144)
		Console1Frame.Size = UDim2.new(1, -20, 0, 56)
		Console2Frame.Position = UDim2.fromOffset(10, 204)
		Console2Frame.Size = UDim2.new(1, -20, 0, 82)
		refreshJsonFileList()
	end
end

bindButton(CopyTabBtn, function() setTab("Copy") end)
bindButton(ImportTabBtn, function() setTab("Import") end)

local function vec3ToTable(v)
	return { v.X, v.Y, v.Z }
end

local function tableToVec3(t, fallback)
	if type(t) == "table" and #t >= 3 then
		return Vector3.new(tonumber(t[1]) or 0, tonumber(t[2]) or 0, tonumber(t[3]) or 0)
	end
	return fallback or Vector3.new(4, 1, 2)
end

local function cframeToComponents(cf)
	return { cf:GetComponents() }
end

local function componentsToCFrame(t)
	if type(t) == "table" and #t >= 12 then
		return CFrame.new(
			t[1], t[2], t[3],
			t[4], t[5], t[6],
			t[7], t[8], t[9],
			t[10], t[11], t[12]
		)
	end
	return CFrame.identity
end

local function color3ToTable(c)
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end

local function tableToColor3(t, fallback)
	if type(t) == "table" and #t >= 3 then
		return Color3.fromRGB(tonumber(t[1]) or 200, tonumber(t[2]) or 200, tonumber(t[3]) or 200)
	end
	return fallback or Color3.fromRGB(163, 162, 165)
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
		return { kind = "UDim2", value = { val.X.Scale, val.X.Offset, val.Y.Scale, val.Y.Offset } }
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
	elseif entry.kind == "UDim2" and type(entry.value) == "table" and #entry.value >= 4 then
		return UDim2.new(entry.value[1], entry.value[2], entry.value[3], entry.value[4])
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

local function canSerialize(inst, isTopLevel)
	if not inst or BLOCKED_CLASSES[inst.ClassName] then
		return false
	end
	if isTopLevel and isIgnoredRoot(inst) then
		return false
	end
	local okNew = pcall(function()
		local probe = Instance.new(inst.ClassName)
		probe:Destroy()
	end)
	return okNew or inst:IsA("BasePart")
end

local function serializeNode(inst, isTopLevel)
	if not canSerialize(inst, isTopLevel) then
		return nil
	end

	local attrs = {}
	for k, v in pairs(inst:GetAttributes()) do
		local enc = encodeAttributeValue(v)
		if enc then
			attrs[k] = enc
		end
	end

	local node = {
		Name = inst.Name,
		ClassName = inst.ClassName,
		Attributes = attrs,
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
		p.MaterialVariant = inst.MaterialVariant
		p.Anchored = inst.Anchored
		p.CanCollide = inst.CanCollide
		p.CanTouch = inst.CanTouch
		p.CanQuery = inst.CanQuery
		p.CastShadow = inst.CastShadow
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
		end
	elseif inst:IsA("Decal") or inst:IsA("Texture") then
		p.Texture = tostring(inst.Texture)
		p.Face = inst.Face.Name
		p.Color3 = color3ToTable(inst.Color3)
		p.Transparency = inst.Transparency
		p.ZIndex = inst.ZIndex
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
	elseif inst:IsA("Attachment") then
		p.CFrame = cframeToComponents(inst.CFrame)
		p.Visible = inst.Visible
	elseif inst:IsA("Light") then
		p.Color = color3ToTable(inst.Color)
		p.Brightness = inst.Brightness
		p.Range = inst.Range
		p.Shadows = inst.Shadows
		p.Enabled = inst.Enabled
		if inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
			p.Angle = inst.Angle
			p.Face = inst.Face.Name
		end
	elseif inst:IsA("Sound") then
		p.SoundId = tostring(inst.SoundId)
		p.Volume = inst.Volume
		p.PlaybackSpeed = inst.PlaybackSpeed
		p.Looped = inst.Looped
		p.RollOffMaxDistance = inst.RollOffMaxDistance
		p.RollOffMinDistance = inst.RollOffMinDistance
	elseif inst:IsA("TextLabel") or inst:IsA("TextButton") then
		p.Text = inst.Text
		p.TextColor3 = color3ToTable(inst.TextColor3)
		p.TextSize = inst.TextSize
		p.BackgroundTransparency = inst.BackgroundTransparency
		p.BackgroundColor3 = color3ToTable(inst.BackgroundColor3)
	elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		p.Image = tostring(inst.Image)
		p.ImageColor3 = color3ToTable(inst.ImageColor3)
		p.ImageTransparency = inst.ImageTransparency
		p.BackgroundTransparency = inst.BackgroundTransparency
	elseif inst:IsA("GuiObject") then
		p.BackgroundColor3 = color3ToTable(inst.BackgroundColor3)
		p.BackgroundTransparency = inst.BackgroundTransparency
	end

	for _, child in ipairs(inst:GetChildren()) do
		local serializedChild = serializeNode(child, false)
		if serializedChild then
			table.insert(node.Children, serializedChild)
		end
	end

	return node
end

local function sanitizeFileName(rawName, defaultName)
	local n = (rawName or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if n == "" then
		n = defaultName
	end
	n = n:gsub('[\\/:*?"<>|]', "_")
	if not n:match("%.json$") then
		n = n .. ".json"
	end
	return n
end

local function runCopyToJson()
	clearCopyLog()
	autoPlaceFile = getPlaceFileName()
	local fileName = sanitizeFileName(FileNameBox.Text, autoPlaceFile)
	FileNameBox.Text = fileName
	logCopy("[RUN] Copy ALL -> " .. fileName)

	if type(writefile) ~= "function" then
		logCopy("[ERROR] Executor tidak mendukung writefile().")
		return
	end

	local exportedNodes = {}
	for _, child in ipairs(Workspace:GetChildren()) do
		local node = serializeNode(child, true)
		if node then
			table.insert(exportedNodes, node)
		end
	end

	if #exportedNodes == 0 then
		logCopy("[WARN] Tidak ada objek yang bisa disalin di Workspace.")
		return
	end

	local totalNodes, totalParts, totalMeshes, totalDecals = 0, 0, 0, 0
	local function walkCount(list)
		for _, item in ipairs(list) do
			totalNodes += 1
			if item.ClassName == "MeshPart" then
				totalMeshes += 1
			elseif item.ClassName == "Part" or item.ClassName == "WedgePart" or item.ClassName == "CornerWedgePart" or item.ClassName == "TrussPart" or item.ClassName == "SpawnLocation" then
				totalParts += 1
			elseif item.ClassName == "Decal" or item.ClassName == "Texture" then
				totalDecals += 1
			end
			if type(item.Children) == "table" then
				walkCount(item.Children)
			end
		end
	end
	walkCount(exportedNodes)

	local payload = {
		version = "8.0",
		scope = "AllWorkspace",
		sourcePlaceId = game.PlaceId,
		fileName = fileName,
		totalTopLevel = #exportedNodes,
		totalNodes = totalNodes,
		totalParts = totalParts,
		totalMeshes = totalMeshes,
		totalDecals = totalDecals,
		objects = exportedNodes,
	}

	local okEncode, jsonStr = pcall(function()
		return HttpService:JSONEncode(payload)
	end)
	if not okEncode then
		logCopy("[ERROR] Gagal encode JSON: " .. tostring(jsonStr))
		return
	end

	local okWrite, errWrite = pcall(function()
		writefile(fileName, jsonStr)
	end)
	if not okWrite then
		logCopy("[ERROR] Gagal simpan file: " .. tostring(errWrite))
		return
	end

	logCopy("[OK] Tersimpan: " .. fileName)
	logCopy("Part: " .. totalParts .. " | Mesh: " .. totalMeshes .. " | Decal: " .. totalDecals .. " | Total: " .. totalNodes)
end

local studioFolderCached = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local getMeshFnCached = studioFolderCached and studioFolderCached:FindFirstChild("GetMeshInfoServerFunction")
local meshCache = {}

local function buildMeshPartFast(node)
	local p = node.Props or {}
	local meshIdStr = tostring(p.MeshId or "")
	local texIdStr = tostring(p.TextureID or "")
	local assetIdMatch = meshIdStr:match("%d+")

	-- Mode Fast: langsung pakai Part/SpecialMesh atau MeshPart dengan MeshId/TextureID dari JSON tanpa blocking server call
	if fastMeshMode then
		local mp = Instance.new("Part")
		mp.Name = tostring(node.Name or "MeshPart")
		mp.Size = tableToVec3(p.Size, Vector3.new(10, 10, 10))
		if meshIdStr ~= "" then
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.FileMesh
			sm.MeshId = meshIdStr
			if texIdStr ~= "" then
				sm.TextureId = texIdStr
			end
			sm.Parent = mp
		end
		return mp
	end

	-- Mode Full: pakai cache + GetMeshInfoServerFunction + AssetService:CreateMeshPartAsync
	if assetIdMatch and tonumber(assetIdMatch) and tonumber(assetIdMatch) > 999 then
		local cacheKey = assetIdMatch .. "|" .. texIdStr
		local cachedInfo = meshCache[cacheKey]
		if not cachedInfo then
			local fetchedName, fetchedMeshUri, fetchedTex = nil, meshIdStr, texIdStr
			if getMeshFnCached and getMeshFnCached:IsA("RemoteFunction") then
				pcall(function()
					local r1, r2, r3 = getMeshFnCached:InvokeServer(assetIdMatch)
					if type(r1) == "string" and r1 ~= "" then fetchedName = r1 end
					if type(r2) == "string" and r2 ~= "" then fetchedMeshUri = r2 end
					if type(r3) == "string" then fetchedTex = r3 end
				end)
			end
			local uriToLoad = fetchedMeshUri:find("://", 2, true) and fetchedMeshUri or ("rbxassetid://" .. assetIdMatch)
			local meshInst = nil
			pcall(function()
				meshInst = AssetService:CreateMeshPartAsync(Content.fromUri(uriToLoad))
			end)
			cachedInfo = {
				template = meshInst,
				name = fetchedName,
				tex = fetchedTex,
			}
			meshCache[cacheKey] = cachedInfo
		end

		if cachedInfo.template then
			local clonedMesh = cachedInfo.template:Clone()
			if cachedInfo.name then node.Name = cachedInfo.name end
			if cachedInfo.tex and cachedInfo.tex ~= "" then
				clonedMesh.TextureID = cachedInfo.tex
			elseif texIdStr ~= "" then
				clonedMesh.TextureID = texIdStr
			end
			return clonedMesh
		end
	end

	local fallbackPart = Instance.new("Part")
	fallbackPart.Size = tableToVec3(p.Size, Vector3.new(10, 10, 10))
	return fallbackPart
end

local function applySurface(part, propName, surfaceName)
	if surfaceName and Enum.SurfaceType[surfaceName] then
		pcall(function()
			part[propName] = Enum.SurfaceType[surfaceName]
		end)
	end
end

local function deserializeNodeFast(node, parentInst, createdRoots, stats)
	if type(node) ~= "table" or type(node.ClassName) ~= "string" then
		return nil
	end
	if BLOCKED_CLASSES[node.ClassName] then
		return nil
	end

	local p = node.Props or {}
	local inst = nil

	if node.ClassName == "MeshPart" then
		inst = buildMeshPartFast(node)
	else
		local okNew, created = pcall(function()
			return Instance.new(node.ClassName)
		end)
		if not okNew or not created then
			return nil
		end
		inst = created
	end

	inst.Name = tostring(node.Name or node.ClassName)

	if inst:IsA("BasePart") then
		if inst:IsA("Part") and p.Shape and Enum.PartType[p.Shape] then
			inst.Shape = Enum.PartType[p.Shape]
		end
		inst.Size = tableToVec3(p.Size, Vector3.new(4, 1, 2))
		inst.CFrame = componentsToCFrame(p.CFrame)
		inst.Color = tableToColor3(p.Color)
		inst.Transparency = tonumber(p.Transparency) or 0
		inst.Reflectance = tonumber(p.Reflectance) or 0
		if p.Material and Enum.Material[p.Material] then
			inst.Material = Enum.Material[p.Material]
		end
		if type(p.MaterialVariant) == "string" and p.MaterialVariant ~= "" then
			pcall(function() inst.MaterialVariant = p.MaterialVariant end)
		end
		inst.Anchored = p.Anchored ~= nil and p.Anchored or true
		inst.CanCollide = p.CanCollide ~= nil and p.CanCollide or false
		inst.CanTouch = p.CanTouch ~= nil and p.CanTouch or true
		inst.CanQuery = p.CanQuery ~= nil and p.CanQuery or true
		inst.CastShadow = p.CastShadow ~= nil and p.CastShadow or true

		applySurface(inst, "TopSurface", p.TopSurface)
		applySurface(inst, "BottomSurface", p.BottomSurface)
		applySurface(inst, "FrontSurface", p.FrontSurface)
		applySurface(inst, "BackSurface", p.BackSurface)
		applySurface(inst, "LeftSurface", p.LeftSurface)
		applySurface(inst, "RightSurface", p.RightSurface)
	elseif inst:IsA("Decal") or inst:IsA("Texture") then
		inst.Texture = tostring(p.Texture or "")
		if p.Face and Enum.NormalId[p.Face] then inst.Face = Enum.NormalId[p.Face] end
		inst.Color3 = tableToColor3(p.Color3, Color3.fromRGB(255, 255, 255))
		inst.Transparency = tonumber(p.Transparency) or 0
		inst.ZIndex = tonumber(p.ZIndex) or 1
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
	elseif inst:IsA("Attachment") then
		inst.CFrame = componentsToCFrame(p.CFrame)
		inst.Visible = p.Visible == true
	elseif inst:IsA("Light") then
		inst.Color = tableToColor3(p.Color, Color3.fromRGB(255, 255, 255))
		inst.Brightness = tonumber(p.Brightness) or 1
		inst.Range = tonumber(p.Range) or 8
		inst.Shadows = p.Shadows == true
		inst.Enabled = p.Enabled ~= false
		if inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
			inst.Angle = tonumber(p.Angle) or 90
			if p.Face and Enum.NormalId[p.Face] then inst.Face = Enum.NormalId[p.Face] end
		end
	elseif inst:IsA("Sound") then
		inst.SoundId = tostring(p.SoundId or "")
		inst.Volume = tonumber(p.Volume) or 0.5
		inst.PlaybackSpeed = tonumber(p.PlaybackSpeed) or 1
		inst.Looped = p.Looped == true
		if p.RollOffMaxDistance then inst.RollOffMaxDistance = tonumber(p.RollOffMaxDistance) or 10000 end
		if p.RollOffMinDistance then inst.RollOffMinDistance = tonumber(p.RollOffMinDistance) or 10 end
	elseif inst:IsA("TextLabel") or inst:IsA("TextButton") then
		inst.Text = tostring(p.Text or "")
		inst.TextColor3 = tableToColor3(p.TextColor3, Color3.fromRGB(255, 255, 255))
		inst.TextSize = tonumber(p.TextSize) or 14
		inst.BackgroundTransparency = tonumber(p.BackgroundTransparency) or 0
		inst.BackgroundColor3 = tableToColor3(p.BackgroundColor3, Color3.fromRGB(255, 255, 255))
	elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		inst.Image = tostring(p.Image or "")
		inst.ImageColor3 = tableToColor3(p.ImageColor3, Color3.fromRGB(255, 255, 255))
		inst.ImageTransparency = tonumber(p.ImageTransparency) or 0
		inst.BackgroundTransparency = tonumber(p.BackgroundTransparency) or 0
	elseif inst:IsA("GuiObject") then
		inst.BackgroundColor3 = tableToColor3(p.BackgroundColor3, Color3.fromRGB(255, 255, 255))
		inst.BackgroundTransparency = tonumber(p.BackgroundTransparency) or 0
	end

	if type(node.Attributes) == "table" then
		for attrName, encEntry in pairs(node.Attributes) do
			local decVal = decodeAttributeValue(encEntry)
			if decVal ~= nil then
				inst:SetAttribute(attrName, decVal)
			end
		end
	end

	if inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Folder") then
		if inst:GetAttribute("SL_Anchored") == nil then
			inst:SetAttribute("SL_Anchored", inst:IsA("BasePart") and inst.Anchored or true)
		end
		if inst:GetAttribute("SL_CanCollide") == nil then
			inst:SetAttribute("SL_CanCollide", inst:IsA("BasePart") and inst.CanCollide or true)
		end
	end

	if type(node.Children) == "table" then
		for _, childNode in ipairs(node.Children) do
			deserializeNodeFast(childNode, inst, nil, stats)
		end
	end

	if inst:IsA("Model") and not inst.PrimaryPart then
		local firstPart = inst:FindFirstChildWhichIsA("BasePart", true)
		if firstPart then
			inst.PrimaryPart = firstPart
		end
	end

	inst.Parent = parentInst or Workspace
	stats.count += 1
	stats.sinceYield += 1

	if (not parentInst or parentInst == Workspace) and createdRoots then
		table.insert(createdRoots, inst)
	end

	if stats.sinceYield >= 200 then
		stats.sinceYield = 0
		task.wait()
	end

	return inst
end

local isBusy = false

local function runFastImportFromJson()
	if isBusy then return end
	isBusy = true

	clearImportLog()
	local tStart = os.clock()
	local fileName = sanitizeFileName(FileNameBox.Text, autoPlaceFile)
	logImport("[FAST] Import (" .. (fastMeshMode and "Mesh:Fast" or "Mesh:Full") .. "): " .. fileName)

	if type(readfile) ~= "function" then
		logImport("[ERROR] Executor tidak mendukung readfile().")
		isBusy = false
		return
	end
	if type(isfile) == "function" and not isfile(fileName) then
		logImport("[ERROR] File tidak ditemukan: " .. fileName)
		isBusy = false
		return
	end

	local okRead, rawContent = pcall(function()
		return readfile(fileName)
	end)
	if not okRead or not rawContent then
		logImport("[ERROR] Gagal membaca file JSON.")
		isBusy = false
		return
	end

	local okDecode, decoded = pcall(function()
		return HttpService:JSONDecode(rawContent)
	end)
	if not okDecode or type(decoded) ~= "table" or type(decoded.objects) ~= "table" then
		logImport("[ERROR] Format JSON tidak valid.")
		isBusy = false
		return
	end

	local createdRoots = {}
	local stats = { count = 0, sinceYield = 0 }

	for _, node in ipairs(decoded.objects) do
		local okBuild, errBuild = pcall(function()
			deserializeNodeFast(node, Workspace, createdRoots, stats)
		end)
		if not okBuild then
			logImport("[WARN] Gagal '" .. tostring(node.Name) .. "': " .. tostring(errBuild))
		end
	end

	local studioGui = PlayerGui:FindFirstChild("StudioGui")
	local explorerPanel = studioGui and studioGui:FindFirstChild("ExplorerPanel")
	local setSelectionFn = explorerPanel and explorerPanel:FindFirstChild("SetSelection")
	if setSelectionFn and setSelectionFn:IsA("BindableFunction") and #createdRoots > 0 then
		pcall(function()
			setSelectionFn:Invoke(createdRoots)
		end)
	end

	local elapsed = string.format("%.2f", os.clock() - tStart)
	logImport("[DONE] " .. elapsed .. "s | Root: " .. #createdRoots .. " | Instance: " .. stats.count)
	isBusy = false
end

bindButton(ActionButton, function()
	FileNameBox:ReleaseFocus()
	if activeTab == "Copy" then
		if not isBusy then
			isBusy = true
			runCopyToJson()
			if FileListFrame.Visible then
				refreshJsonFileList()
			end
			isBusy = false
		end
	else
		runFastImportFromJson()
	end
end)
