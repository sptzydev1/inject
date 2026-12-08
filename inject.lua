local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local existingGui = PlayerGui:FindFirstChild("SLClientCopyGui")
if existingGui then
	existingGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SLClientCopyGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

-- Panel utama persegi empat sedang (420 x 290)
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(420, 290)
MainFrame.Position = UDim2.new(0.5, -210, 0.5, -145)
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
TitleLabel.Text = "SL Client Copy (Anti-Freeze)"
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

-- Input nama file JSON
local FileNameBox = Instance.new("TextBox")
FileNameBox.Size = UDim2.new(1, -20, 0, 24)
FileNameBox.Position = UDim2.fromOffset(10, 34)
FileNameBox.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
FileNameBox.Text = autoPlaceFile
FileNameBox.PlaceholderText = "Nama file .json (otomatis nama place)"
FileNameBox.TextColor3 = Color3.fromRGB(220, 225, 235)
FileNameBox.TextSize = 11
FileNameBox.Font = Enum.Font.Code
FileNameBox.ClearTextOnFocus = false
FileNameBox.Parent = MainFrame
Instance.new("UICorner", FileNameBox).CornerRadius = UDim.new(0, 5)

-- Console log
local ConsoleFrame = Instance.new("Frame")
ConsoleFrame.Size = UDim2.new(1, -20, 1, -112)
ConsoleFrame.Position = UDim2.fromOffset(10, 66)
ConsoleFrame.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
ConsoleFrame.BorderSizePixel = 0
ConsoleFrame.Parent = MainFrame
Instance.new("UICorner", ConsoleFrame).CornerRadius = UDim.new(0, 6)

local ConsoleStroke = Instance.new("UIStroke")
ConsoleStroke.Color = Color3.fromRGB(45, 50, 62)
ConsoleStroke.Thickness = 1
ConsoleStroke.Parent = ConsoleFrame

local ConsoleScroll = Instance.new("ScrollingFrame")
ConsoleScroll.Size = UDim2.new(1, -10, 1, -8)
ConsoleScroll.Position = UDim2.fromOffset(5, 4)
ConsoleScroll.BackgroundTransparency = 1
ConsoleScroll.ScrollBarThickness = 3
ConsoleScroll.CanvasSize = UDim2.fromOffset(0, 0)
ConsoleScroll.Parent = ConsoleFrame

local LogText = Instance.new("TextLabel")
LogText.Size = UDim2.new(1, -4, 0, 0)
LogText.AutomaticSize = Enum.AutomaticSize.Y
LogText.BackgroundTransparency = 1
LogText.Text = "Siap copy client..."
LogText.TextColor3 = Color3.fromRGB(205, 212, 225)
LogText.TextSize = 10
LogText.Font = Enum.Font.Code
LogText.TextWrapped = true
LogText.TextXAlignment = Enum.TextXAlignment.Left
LogText.TextYAlignment = Enum.TextYAlignment.Top
LogText.Parent = ConsoleScroll

local pendingLogs = {}
local flushScheduled = false

local function flushLogs()
	flushScheduled = false
	if #pendingLogs == 0 then return end
	local joined = table.concat(pendingLogs, "\n")
	table.clear(pendingLogs)
	if LogText.Text == "" then
		LogText.Text = joined
	else
		LogText.Text = LogText.Text .. "\n" .. joined
	end
	ConsoleScroll.CanvasSize = UDim2.fromOffset(0, LogText.AbsoluteSize.Y + 8)
	ConsoleScroll.CanvasPosition = Vector2.new(0, math.max(0, LogText.AbsoluteSize.Y - ConsoleScroll.AbsoluteSize.Y))
end

local function logMsg(msg)
	table.insert(pendingLogs, tostring(msg))
	if not flushScheduled then
		flushScheduled = true
		task.defer(flushLogs)
	end
end

local function clearLog()
	table.clear(pendingLogs)
	LogText.Text = ""
	ConsoleScroll.CanvasSize = UDim2.fromOffset(0, 0)
end

-- Tombol Copy di tengah bawah
local CopyButton = Instance.new("TextButton")
CopyButton.Size = UDim2.fromOffset(190, 32)
CopyButton.Position = UDim2.new(0.5, -95, 1, -39)
CopyButton.BackgroundColor3 = Color3.fromRGB(46, 134, 92)
CopyButton.Text = "Copy Client"
CopyButton.TextColor3 = Color3.fromRGB(255, 255, 255)
CopyButton.TextSize = 12
CopyButton.Font = Enum.Font.GothamBold
CopyButton.AutoButtonColor = true
CopyButton.Parent = MainFrame
Instance.new("UICorner", CopyButton).CornerRadius = UDim.new(0, 6)

-- Utilitas serialisasi
local function vec3ToTable(v)
	return { v.X, v.Y, v.Z }
end

local function cframeToComponents(cf)
	return { cf:GetComponents() }
end

local function color3ToTable(c)
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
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

local BLOCKED_CLASSES = {
	Terrain = true,
	Camera = true,
	Script = true,
	LocalScript = true,
	ModuleScript = true,
}

local serializableClassCache = {}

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

local function canSerializeClass(className)
	if BLOCKED_CLASSES[className] then
		return false
	end
	if serializableClassCache[className] ~= nil then
		return serializableClassCache[className]
	end
	local ok = pcall(function()
		local probe = Instance.new(className)
		probe:Destroy()
	end)
	serializableClassCache[className] = ok
	return ok
end

local function serializeNodeAsync(inst, isTopLevel, stats)
	if not inst or isBLOCKED_CLASSES[inst.ClassName] then
		return nil
	end
	if isTopLevel and isIgnoredRoot(inst) then
		return nil
	end
	if not canSerializeClass(inst.ClassName) and not inst:IsA("BasePart") then
		return nil
	end

	stats.nodes += 1
	stats.sinceYield += 1
	if stats.sinceYield >= 250 then
		stats.sinceYield = 0
		task.wait()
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
		stats.parts += 1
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
			stats.meshes += 1
			p.MeshId = tostring(inst.MeshId)
			p.TextureID = tostring(inst.TextureID)
		end
	elseif inst:IsA("Decal") or inst:IsA("Texture") then
		stats.decals += 1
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
		local serializedChild = serializeNodeAsync(child, false, stats)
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

local isCopying = false

local function runClientCopy()
	if isCopying then return end
	isCopying = true
	clearLog()

	local tStart = os.clock()
	autoPlaceFile = getPlaceFileName()
	local fileName = sanitizeFileName(FileNameBox.Text, autoPlaceFile)
	FileNameBox.Text = fileName
	logMsg("[COPY] Scanning Workspace: " .. fileName)

	if type(writefile) ~= "function" then
		logMsg("[ERROR] Executor tidak mendukung writefile().")
		isCopying = false
		return
	end

	local exportedNodes = {}
	local stats = { nodes = 0, parts = 0, meshes = 0, decals = 0, sinceYield = 0 }

	for _, child in ipairs(Workspace:GetChildren()) do
		local node = serializeNodeAsync(child, true, stats)
		if node then
			table.insert(exportedNodes, node)
		end
	end

	task.wait()

	local payload = {
		version = "client-copy-1.0",
		scope = "AllWorkspace",
		sourcePlaceId = game.PlaceId,
		fileName = fileName,
		totalTopLevel = #exportedNodes,
		totalNodes = stats.nodes,
		totalParts = stats.parts,
		totalMeshes = stats.meshes,
		totalDecals = stats.decals,
		objects = exportedNodes,
	}

	local okEncode, jsonStr = pcall(function()
		return HttpService:JSONEncode(payload)
	end)
	if not okEncode then
		logMsg("[ERROR] Gagal encode JSON: " .. tostring(jsonStr))
		isCopying = false
		return
	end

	task.wait()

	local okWrite, errWrite = pcall(function()
		writefile(fileName, jsonStr)
	end)
	if not okWrite then
		logMsg("[ERROR] Gagal simpan file: " .. tostring(errWrite))
		isCopying = false
		return
	end

	local elapsed = string.format("%.2f", os.clock() - tStart)
	logMsg("[OK] Tersimpan (" .. elapsed .. "s): " .. fileName)
	logMsg("Root: " .. #exportedNodes .. " | Part: " .. stats.parts .. " | Mesh: " .. stats.meshes .. " | Decal: " .. stats.decals)
	isCopying = false
end

bindButton(CopyButton, function()
	FileNameBox:ReleaseFocus()
	runClientCopy()
end)
