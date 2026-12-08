local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Hapus UI lama jika script dijalankan ulang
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

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 8)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(60, 65, 78)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

-- Drag handle di bagian atas
local HeaderBar = Instance.new("Frame")
HeaderBar.Size = UDim2.new(1, 0, 0, 28)
HeaderBar.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
HeaderBar.BorderSizePixel = 0
HeaderBar.Parent = MainFrame

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 8)
HeaderCorner.Parent = HeaderBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -16, 1, 0)
TitleLabel.Position = UDim2.fromOffset(10, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "SL Building & Part JSON Bridge"
TitleLabel.TextColor3 = Color3.fromRGB(235, 238, 245)
TitleLabel.TextSize = 13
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

-- Input nama file JSON tipis di bawah tab
local FileNameBox = Instance.new("TextBox")
FileNameBox.Size = UDim2.new(1, -20, 0, 24)
FileNameBox.Position = UDim2.fromOffset(10, 68)
FileNameBox.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
FileNameBox.Text = "sl_building_export.json"
FileNameBox.PlaceholderText = "Nama file .json"
FileNameBox.TextColor3 = Color3.fromRGB(220, 225, 235)
FileNameBox.TextSize = 11
FileNameBox.Font = Enum.Font.Code
FileNameBox.ClearTextOnFocus = false
FileNameBox.Parent = MainFrame
Instance.new("UICorner", FileNameBox).CornerRadius = UDim.new(0, 5)

-- Helper pembuat 2 Console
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

-- Console 1 (Copy) dan Console 2 (Import)
local logCopy, clearCopyLog = createConsole("Console 1: Copy & JSON Export", 98, 84)
local logImport, clearImportLog = createConsole("Console 2: Import ke SL Studio Lite", 188, 84)

-- Tombol aksi utama di tengah bawah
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

CopyTabBtn.MouseButton1Click:Connect(function()
	setTab("Copy")
end)
ImportTabBtn.MouseButton1Click:Connect(function()
	setTab("Import")
end)

-- Utilitas serialisasi data building & part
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

local function serializeNode(inst)
	if isCharacterOrIgnored(inst) then
		return nil
	end

	local className = inst.ClassName
	local supported = inst:IsA("BasePart") or className == "Model" or className == "Folder"
	if not supported then
		return nil
	end

	local node = {
		Name = inst.Name,
		ClassName = className,
		Attributes = {
			SL_Anchored = inst:GetAttribute("SL_Anchored"),
			SL_CanCollide = inst:GetAttribute("SL_CanCollide"),
		},
		Children = {},
	}

	if inst:IsA("BasePart") then
		node.Size = vec3ToTable(inst.Size)
		node.CFrame = cframeToComponents(inst.CFrame)
		node.Color = color3ToTable(inst.Color)
		node.Transparency = inst.Transparency
		node.Reflectance = inst.Reflectance
		node.Material = inst.Material.Name
		node.Anchored = inst.Anchored
		node.CanCollide = inst.CanCollide
		node.CastShadow = inst.CastShadow

		if inst:IsA("Part") then
			node.Shape = inst.Shape.Name
		elseif inst:IsA("MeshPart") then
			node.MeshId = tostring(inst.MeshId)
			node.TextureID = tostring(inst.TextureID)
		end
	end

	for _, child in ipairs(inst:GetChildren()) do
		local serializedChild = serializeNode(child)
		if serializedChild then
			table.insert(node.Children, serializedChild)
		end
	end

	return node
end

-- Fungsi Copy ke JSON
local function runCopyToJson()
	clearCopyLog()
	local fileName = FileNameBox.Text
	if fileName == "" then
		fileName = "sl_building_export.json"
	end
	if not fileName:match("%.json$") then
		fileName = fileName .. ".json"
	end

	if type(writefile) ~= "function" then
		logCopy("[ERROR] Executor tidak mendukung fungsi writefile().")
		return
	end

	logCopy("Scanning workspace building & parts...")
	local exportedNodes = {}
	local partCount = 0

	for _, child in ipairs(Workspace:GetChildren()) do
		local node = serializeNode(child)
		if node then
			table.insert(exportedNodes, node)
		end
	end

	local function countParts(list)
		for _, item in ipairs(list) do
			if item.ClassName == "Part" or item.ClassName == "MeshPart" or item.ClassName == "WedgePart" or item.ClassName == "CornerWedgePart" or item.ClassName == "TrussPart" or item.ClassName == "SpawnLocation" then
				partCount += 1
			end
			if item.Children then
				countParts(item.Children)
			end
		end
	end
	countParts(exportedNodes)

	local payload = {
		version = "1.0",
		sourcePlaceId = game.PlaceId,
		totalTopLevel = #exportedNodes,
		totalParts = partCount,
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

	logCopy("[OK] File tersimpan: " .. fileName)
	logCopy("Top-level: " .. #exportedNodes .. " | Total Part/Mesh: " .. partCount)
end

-- Helper membuat MeshPart dengan fallback CreateMeshPartAsync seperti kode Toolbox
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
				local fallbackUri = "rbxassetid://" .. assetIdMatch
				meshInst = AssetService:CreateMeshPartAsync(Content.fromUri(fallbackUri))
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
		inst.Anchored = node.Anchored ~= nil and node.Anchored or true
		inst.CanCollide = node.CanCollide ~= nil and node.CanCollide or false
		inst.CastShadow = node.CastShadow ~= nil and node.CastShadow or true
	end

	-- Atribut SL Studio Lite (mengikuti pola SL_Anchored & SL_CanCollide)
	local slAnchored = node.Attributes and node.Attributes.SL_Anchored
	local slCanCollide = node.Attributes and node.Attributes.SL_CanCollide
	inst:SetAttribute("SL_Anchored", slAnchored ~= nil and slAnchored or true)
	inst:SetAttribute("SL_CanCollide", slCanCollide ~= nil and slCanCollide or true)

	inst.Parent = parentInst or Workspace

	if not parentInst and createdRoots then
		table.insert(createdRoots, inst)
	end

	if type(node.Children) == "table" then
		for _, childNode in ipairs(node.Children) do
			deserializeNode(childNode, inst, nil)
		end
	end

	-- Jika Model punya PrimaryPart otomatis seperti ChoosePrimaryPart di kode main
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

-- Fungsi Import dari JSON ke SL Studio Lite
local function runImportFromJson()
	clearImportLog()
	local fileName = FileNameBox.Text
	if fileName == "" then
		fileName = "sl_building_export.json"
	end
	if not fileName:match("%.json$") then
		fileName = fileName .. ".json"
	end

	if type(readfile) ~= "function" then
		logImport("[ERROR] Executor tidak mendukung fungsi readfile().")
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

	logImport("Membaca " .. #decoded.objects .. " objek dari " .. fileName .. "...")
	local createdRoots = {}
	for _, node in ipairs(decoded.objects) do
		local okBuild, errBuild = pcall(function()
			deserializeNode(node, Workspace, createdRoots)
		end)
		if not okBuild then
			logImport("[WARN] Gagal build '" .. tostring(node.Name) .. "': " .. tostring(errBuild))
		end
	end

	-- Sinkronisasi dengan SL Studio Lite ExplorerPanel.SetSelection bila tersedia
	local studioGui = PlayerGui:FindFirstChild("StudioGui")
	local explorerPanel = studioGui and studioGui:FindFirstChild("ExplorerPanel")
	local setSelectionFn = explorerPanel and explorerPanel:FindFirstChild("SetSelection")
	if setSelectionFn and setSelectionFn:IsA("BindableFunction") and #createdRoots > 0 then
		pcall(function()
			setSelectionFn:Invoke(createdRoots)
		end)
		logImport("[OK] Terhubung ke StudioGui.ExplorerPanel.SetSelection")
	else
		logImport("[INFO] Selesai di-spawn ke Workspace (StudioGui seleksi opsional).")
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
