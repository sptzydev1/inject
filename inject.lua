local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

-- Panel utama persegi empat sedang (440 x 320)
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(440, 320)
MainFrame.Position = UDim2.new(0.5, -220, 0.5, -160)
MainFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(60, 65, 78)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

-- Header drag bar
local HeaderBar = Instance.new("Frame")
HeaderBar.Size = UDim2.new(1, 0, 0, 28)
HeaderBar.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
HeaderBar.BorderSizePixel = 0
HeaderBar.Parent = MainFrame
Instance.new("UICorner", HeaderBar).CornerRadius = UDim.new(0, 8)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -16, 1, 0)
TitleLabel.Position = UDim2.fromOffset(10, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "SL Building & Part JSON Bridge (Full Props + Children)"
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

-- 2 Tab: 1. Copy | 2. Import
local TabContainer = Instance.new("Frame")
TabContainer.Size = UDim2.new(1, -20, 0, 30)
TabContainer.Position = UDim2.fromOffset(10, 34)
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
ImportTabBtn.Parent = TabContainer
Instance.new("UICorner", ImportTabBtn).CornerRadius = UDim.new(0, 6)

-- Input nama file JSON
local FileNameBox = Instance.new("TextBox")
FileNameBox.Size = UDim2.new(1, -20, 0, 24)
FileNameBox.Position = UDim2.fromOffset(10, 68)
FileNameBox.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
FileNameBox.Text = "sl_building_full.json"
FileNameBox.PlaceholderText = "Nama file .json"
FileNameBox.TextColor3 = Color3.fromRGB(220, 225, 235)
FileNameBox.TextSize = 11
FileNameBox.Font = Enum.Font.Code
FileNameBox.ClearTextOnFocus = false
FileNameBox.Parent = MainFrame
Instance.new("UICorner", FileNameBox).CornerRadius = UDim.new(0, 5)

-- Pembuat 2 Console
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
	lbl.Size = UDim2.new(1, -12, 0, 16)
	lbl.Position = UDim2.fromOffset(6, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = titleText
	lbl.TextColor3 = Color3.fromRGB(140, 165, 220)
	lbl.TextSize = 10
	lbl.Font = Enum.Font.GothamBold
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = boxFrame

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -10, 1, -20)
	scroll.Position = UDim2.fromOffset(5, 18)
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

	return function(msg)
		logText.Text = logText.Text .. "\n" .. tostring(msg)
		task.defer(function()
			scroll.CanvasSize = UDim2.fromOffset(0, logText.AbsoluteSize.Y + 8)
			scroll.CanvasPosition = Vector2.new(0, math.max(0, logText.AbsoluteSize.Y - scroll.AbsoluteSize.Y))
		end)
	end, function()
		logText.Text = ""
	end
end

local logCopy, clearCopyLog = createConsole("Console 1: Copy & JSON Export", 98, 84)
local logImport, clearImportLog = createConsole("Console 2: Import ke SL Studio Lite", 188, 84)

-- Tombol tengah bawah
local ActionButton = Instance.new("TextButton")
ActionButton.Size = UDim2.fromOffset(180, 32)
ActionButton.Position = UDim2.new(0.5, -90, 1, -40)
ActionButton.BackgroundColor3 = Color3.fromRGB(46, 134, 92)
ActionButton.Text = "Copy ke JSON"
ActionButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ActionButton.TextSize = 12
ActionButton.Font = Enum.Font.GothamBold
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
		ActionButton.Text = "Copy ke JSON"
		ActionButton.BackgroundColor3 = Color3.fromRGB(46, 134, 92)
	else
		ImportTabBtn.BackgroundColor3 = Color3.fromRGB(52, 96, 175)
		ImportTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		CopyTabBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 55)
		CopyTabBtn.TextColor3 = Color3.fromRGB(190, 196, 210)
		ActionButton.Text = "Import ke SL Lite"
		ActionButton.BackgroundColor3 = Color3.fromRGB(168, 108, 36)
	end
end

CopyTabBtn.MouseButton1Click:Connect(function() setTab("Copy") end)
ImportTabBtn.MouseButton1Click:Connect(function() setTab("Import") end)

-- Helper konversi tipe data ke/dari JSON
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

local function isCharacterOrIgnored(inst)
	if not inst or inst == Workspace or inst == Workspace.CurrentCamera then
		return true
	end
	if inst.Name == "Baseplate" or inst.Name == "SL_AttachmentAdornee" then
		return true
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)) then
			return true
		end
	end
	return false
end

local SUPPORTED_CHILD_CLASSES = {
	Part = true,
	WedgePart = true,
	CornerWedgePart = true,
	TrussPart = true,
	MeshPart = true,
	Model = true,
	Folder = true,
	Decal = true,
	Texture = true,
	SpecialMesh = true,
	Attachment = true,
	PointLight = true,
	SpotLight = true,
	SurfaceLight = true,
}

local function serializeNode(inst, isTopLevel)
	if isTopLevel and isCharacterOrIgnored(inst) then
		return nil
	end
	if not SUPPORTED_CHILD_CLASSES[inst.ClassName] then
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
		Children = {},
	}

	if inst:IsA("BasePart") then
		node.Size = vec3ToTable(inst.Size)
		node.CFrame = cframeToComponents(inst.CFrame)
		node.Color = color3ToTable(inst.Color)
		node.Transparency = inst.Transparency
		node.Reflectance = inst.Reflectance
		node.Material = inst.Material.Name
		node.MaterialVariant = inst.MaterialVariant
		node.Anchored = inst.Anchored
		node.CanCollide = inst.CanCollide
		node.CanTouch = inst.CanTouch
		node.CanQuery = inst.CanQuery
		node.CastShadow = inst.CastShadow

		if inst:IsA("Part") then
			node.Shape = inst.Shape.Name
		elseif inst:IsA("MeshPart") then
			node.MeshId = tostring(inst.MeshId)
			node.TextureID = tostring(inst.TextureID)
		end
	elseif inst:IsA("Decal") or inst:IsA("Texture") then
		node.Texture = tostring(inst.Texture)
		node.Face = inst.Face.Name
		node.Color3 = color3ToTable(inst.Color3)
		node.Transparency = inst.Transparency
		node.ZIndex = inst.ZIndex
		if inst:IsA("Texture") then
			node.StudsPerTileU = inst.StudsPerTileU
			node.StudsPerTileV = inst.StudsPerTileV
			node.OffsetStudsU = inst.OffsetStudsU
			node.OffsetStudsV = inst.OffsetStudsV
		end
	elseif inst:IsA("SpecialMesh") then
		node.MeshType = inst.MeshType.Name
		node.MeshId = tostring(inst.MeshId)
		node.TextureId = tostring(inst.TextureId)
		node.Scale = vec3ToTable(inst.Scale)
		node.Offset = vec3ToTable(inst.Offset)
		node.VertexColor = vec3ToTable(inst.VertexColor)
	elseif inst:IsA("Attachment") then
		node.CFrame = cframeToComponents(inst.CFrame)
		node.Visible = inst.Visible
	elseif inst:IsA("Light") then
		node.Color = color3ToTable(inst.Color)
		node.Brightness = inst.Brightness
		node.Range = inst.Range
		node.Shadows = inst.Shadows
		node.Enabled = inst.Enabled
		if inst:IsA("SpotLight") then
			node.Angle = inst.Angle
			node.Face = inst.Face.Name
		elseif inst:IsA("SurfaceLight") then
			node.Angle = inst.Angle
			node.Face = inst.Face.Name
		end
	end

	for _, child in ipairs(inst:GetChildren()) do
		local serializedChild = serializeNode(child, false)
		if serializedChild then
			table.insert(node.Children, serializedChild)
		end
	end

	return node
end

-- Copy ke JSON
local function runCopyToJson()
	clearCopyLog()
	local fileName = FileNameBox.Text
	if fileName == "" then
		fileName = "sl_building_full.json"
	end
	if not fileName:match("%.json$") then
		fileName = fileName .. ".json"
	end

	if type(writefile) ~= "function" then
		logCopy("[ERROR] Executor tidak mendukung writefile().")
		return
	end

	logCopy("Scanning building, part properti & child (Decal/Mesh/dll)...")
	local exportedNodes = {}
	for _, child in ipairs(Workspace:GetChildren()) do
		local node = serializeNode(child, true)
		if node then
			table.insert(exportedNodes, node)
		end
	end

	local partCount, decalCount = 0, 0
	local function countStats(list)
		for _, item in ipairs(list) do
			if item.ClassName == "Part" or item.ClassName == "MeshPart" or item.ClassName == "WedgePart" or item.ClassName == "CornerWedgePart" or item.ClassName == "TrussPart" then
				partCount += 1
			elseif item.ClassName == "Decal" or item.ClassName == "Texture" then
				decalCount += 1
			end
			if item.Children then
				countStats(item.Children)
			end
		end
	end
	countStats(exportedNodes)

	local payload = {
		version = "2.0",
		sourcePlaceId = game.PlaceId,
		totalTopLevel = #exportedNodes,
		totalParts = partCount,
		totalDecals = decalCount,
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
	logCopy("Objek: " .. #exportedNodes .. " | Part/Mesh: " .. partCount .. " | Decal/Texture: " .. decalCount)
end

-- Build MeshPart dengan fallback CreateMeshPartAsync + GetMeshInfoServerFunction
local function buildMeshPart(node)
	local meshIdStr = tostring(node.MeshId or "")
	local assetIdMatch = meshIdStr:match("%d+")
	local meshInst = nil

	if assetIdMatch and tonumber(assetIdMatch) and tonumber(assetIdMatch) > 999 then
		local studioFolder = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
		local getMeshFn = studioFolder and studioFolder:FindFirstChild("GetMeshInfoServerFunction")
		local fetchedName, fetchedMeshUri, fetchedTex = nil, meshIdStr, tostring(node.TextureID or "")

		if getMeshFn and getMeshFn:IsA("RemoteFunction") then
			pcall(function()
				local r1, r2, r3 = getMeshFn:InvokeServer(assetIdMatch)
				if type(r1) == "string" and r1 ~= "" then fetchedName = r1 end
				if type(r2) == "string" and r2 ~= "" then fetchedMeshUri = r2 end
				if type(r3) == "string" then fetchedTex = r3 end
			end)
		end

		local okCreate = pcall(function()
			if fetchedMeshUri:find("://", 2, true) then
				meshInst = AssetService:CreateMeshPartAsync(Content.fromUri(fetchedMeshUri))
			else
				meshInst = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. assetIdMatch))
			end
		end)

		if okCreate and meshInst then
			if fetchedName then
				node.Name = fetchedName
			end
			if fetchedTex ~= "" then
				meshInst.TextureID = fetchedTex
			end
		end
	end

	if not meshInst then
		local fallbackPart = Instance.new("Part")
		fallbackPart.Size = tableToVec3(node.Size, Vector3.new(10, 10, 10))
		return fallbackPart
	end

	return meshInst
end

local function deserializeNode(node, parentInst, createdRoots)
	local className = node.ClassName
	local inst = nil

	if className == "Folder" then
		inst = Instance.new("Folder")
	elseif className == "Model" then
		inst = Instance.new("Model")
	elseif className == "MeshPart" then
		inst = buildMeshPart(node)
	elseif className == "Decal" then
		local d = Instance.new("Decal")
		d.Texture = tostring(node.Texture or "")
		if node.Face and Enum.NormalId[node.Face] then d.Face = Enum.NormalId[node.Face] end
		d.Color3 = tableToColor3(node.Color3, Color3.fromRGB(255, 255, 255))
		d.Transparency = tonumber(node.Transparency) or 0
		d.ZIndex = tonumber(node.ZIndex) or 1
		inst = d
	elseif className == "Texture" then
		local tx = Instance.new("Texture")
		tx.Texture = tostring(node.Texture or "")
		if node.Face and Enum.NormalId[node.Face] then tx.Face = Enum.NormalId[node.Face] end
		tx.Color3 = tableToColor3(node.Color3, Color3.fromRGB(255, 255, 255))
		tx.Transparency = tonumber(node.Transparency) or 0
		tx.ZIndex = tonumber(node.ZIndex) or 1
		tx.StudsPerTileU = tonumber(node.StudsPerTileU) or 2
		tx.StudsPerTileV = tonumber(node.StudsPerTileV) or 2
		tx.OffsetStudsU = tonumber(node.OffsetStudsU) or 0
		tx.OffsetStudsV = tonumber(node.OffsetStudsV) or 0
		inst = tx
	elseif className == "SpecialMesh" then
		local sm = Instance.new("SpecialMesh")
		if node.MeshType and Enum.MeshType[node.MeshType] then sm.MeshType = Enum.MeshType[node.MeshType] end
		sm.MeshId = tostring(node.MeshId or "")
		sm.TextureId = tostring(node.TextureId or "")
		sm.Scale = tableToVec3(node.Scale, Vector3.new(1, 1, 1))
		sm.Offset = tableToVec3(node.Offset, Vector3.new(0, 0, 0))
		sm.VertexColor = tableToVec3(node.VertexColor, Vector3.new(1, 1, 1))
		inst = sm
	elseif className == "Attachment" then
		local att = Instance.new("Attachment")
		att.CFrame = componentsToCFrame(node.CFrame)
		att.Visible = node.Visible == true
		inst = att
	elseif className == "PointLight" or className == "SpotLight" or className == "SurfaceLight" then
		local lt = Instance.new(className)
		lt.Color = tableToColor3(node.Color, Color3.fromRGB(255, 255, 255))
		lt.Brightness = tonumber(node.Brightness) or 1
		lt.Range = tonumber(node.Range) or 8
		lt.Shadows = node.Shadows == true
		lt.Enabled = node.Enabled ~= false
		if className == "SpotLight" or className == "SurfaceLight" then
			lt.Angle = tonumber(node.Angle) or 90
			if node.Face and Enum.NormalId[node.Face] then lt.Face = Enum.NormalId[node.Face] end
		end
		inst = lt
	else
		local part = Instance.new("Part")
		if node.Shape and Enum.PartType[node.Shape] then
			part.Shape = Enum.PartType[node.Shape]
		end
		inst = part
	end

	inst.Name = tostring(node.Name or className)

	if inst:IsA("BasePart") then
		inst.Size = tableToVec3(node.Size, Vector3.new(4, 1, 2))
		inst.CFrame = componentsToCFrame(node.CFrame)
		inst.Color = tableToColor3(node.Color)
		inst.Transparency = tonumber(node.Transparency) or 0
		inst.Reflectance = tonumber(node.Reflectance) or 0
		if node.Material and Enum.Material[node.Material] then
			inst.Material = Enum.Material[node.Material]
		end
		if type(node.MaterialVariant) == "string" and node.MaterialVariant ~= "" then
			pcall(function() inst.MaterialVariant = node.MaterialVariant end)
		end
		inst.Anchored = node.Anchored ~= nil and node.Anchored or true
		inst.CanCollide = node.CanCollide ~= nil and node.CanCollide or false
		inst.CanTouch = node.CanTouch ~= nil and node.CanTouch or true
		inst.CanQuery = node.CanQuery ~= nil and node.CanQuery or true
		inst.CastShadow = node.CastShadow ~= nil and node.CastShadow or true
	end

	-- Terapkan seluruh attribute dari JSON
	if type(node.Attributes) == "table" then
		for attrName, encEntry in pairs(node.Attributes) do
			local decVal = decodeAttributeValue(encEntry)
			if decVal ~= nil then
				inst:SetAttribute(attrName, decVal)
			end
		end
	end

	-- Pastikan atribut SL_* tersedia untuk kompatibilitas SL Studio Lite
	if inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Folder") then
		if inst:GetAttribute("SL_Anchored") == nil then
			inst:SetAttribute("SL_Anchored", inst:IsA("BasePart") and inst.Anchored or true)
		end
		if inst:GetAttribute("SL_CanCollide") == nil then
			inst:SetAttribute("SL_CanCollide", inst:IsA("BasePart") and inst.CanCollide or true)
		end
	end

	inst.Parent = parentInst or Workspace

	if not parentInst and createdRoots then
		table.insert(createdRoots, inst)
	end

	if type(node.Children) == "table" then
		for _, childNode in ipairs(node.Children) do
			deserializeNode(childNode, inst, nil)
		end
	end

	if inst:IsA("Model") and not inst.PrimaryPart then
		local bestPart, bestMass = nil, -1
		for _, desc in ipairs(inst:GetDescendants()) do
			if desc:IsA("BasePart") then
				local m = desc:GetMass()
				if m > bestMass then
					bestMass = m
					bestPart = desc
				end
			end
		end
		if bestPart then
			inst.PrimaryPart = bestPart
		end
	end

	return inst
end

-- Import dari JSON ke SL Studio Lite
local function runImportFromJson()
	clearImportLog()
	local fileName = FileNameBox.Text
	if fileName == "" then
		fileName = "sl_building_full.json"
	end
	if not fileName:match("%.json$") then
		fileName = fileName .. ".json"
	end

	if type(readfile) ~= "function" then
		logImport("[ERROR] Executor tidak mendukung readfile().")
		return
	end
	if type(isfile) == "function" and not isfile(fileName) then
		logImport("[ERROR] File tidak ditemukan: " .. fileName)
		return
	end

	local okRead, rawContent = pcall(function()
		return readfile(fileName)
	end)
	if not okRead or not rawContent then
		logImport("[ERROR] Gagal membaca file JSON.")
		return
	end

	local okDecode, decoded = pcall(function()
		return HttpService:JSONDecode(rawContent)
	end)
	if not okDecode or type(decoded) ~= "table" or type(decoded.objects) ~= "table" then
		logImport("[ERROR] Format JSON tidak valid.")
		return
	end

	logImport("Import " .. #decoded.objects .. " objek dari " .. fileName .. "...")
	local createdRoots = {}
	for _, node in ipairs(decoded.objects) do
		local okBuild, errBuild = pcall(function()
			deserializeNode(node, Workspace, createdRoots)
		end)
		if not okBuild then
			logImport("[WARN] Gagal build '" .. tostring(node.Name) .. "': " .. tostring(errBuild))
		end
	end

	local studioGui = PlayerGui:FindFirstChild("StudioGui")
	local explorerPanel = studioGui and studioGui:FindFirstChild("ExplorerPanel")
	local setSelectionFn = explorerPanel and explorerPanel:FindFirstChild("SetSelection")
	if setSelectionFn and setSelectionFn:IsA("BindableFunction") and #createdRoots > 0 then
		pcall(function()
			setSelectionFn:Invoke(createdRoots)
		end)
		logImport("[OK] Terhubung ke StudioGui.ExplorerPanel.SetSelection")
	else
		logImport("[INFO] Selesai di-spawn ke Workspace.")
	end

	logImport("[DONE] Berhasil import " .. #createdRoots .. " objek utama.")
end

ActionButton.MouseButton1Click:Connect(function()
	if activeTab == "Copy" then
		runCopyToJson()
	else
		runImportFromJson()
	end
end)
