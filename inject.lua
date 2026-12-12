-- // AxomJB - Durian Orchard Auto-Farm Engine v2.0 (Delta Compatible)
-- // Fitur: Auto Climb, Auto Cut, Auto Throw/Drop, Auto Proximity (Durian & Sell), Anti-Idle

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local Remotes = require(Shared:WaitForChild("Remotes"))
local DurianTrunk = require(Shared:WaitForChild("DurianTrunk"))
local DurianClimbRules = require(Shared:WaitForChild("DurianClimbRules"))

-- // Konfigurasi State
local Config = {
    Enabled = false,
    AutoSell = true,
    ThrowMode = "Ground", -- "Ground" atau "Player"
    ScanDelay = 0.35,
    CutBuffer = 0.15,
    MaxFruitCarry = 5 -- Batas estimasi sebelum otomatis lari ke tempat jual (jika atribut Carrying dipakai)
}

-- // Anti-AFK
LocalPlayer.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

-- // Helper Eksekusi ProximityPrompt Aman (Support Delta)
local function triggerPrompt(prompt)
    if not (prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled) then return false end
    if type(fireproximityprompt) == "function" then
        pcall(function()
            fireproximityprompt(prompt)
        end)
        return true
    else
        pcall(function()
            prompt:InputHoldBegin()
            task.wait((prompt.HoldDuration or 0) + 0.05)
            prompt:InputHoldEnd()
        end)
        return true
    end
end

-- // Helper Remote Wrapper
local function invokeClimb(...)
    local rf = Remotes.get("DurianClimb")
    if not rf then return { ok = false, key = "NO_REMOTE" } end
    local ok, res = pcall(function(...)
        return rf:InvokeServer(...)
    end, ...)
    if not ok or type(res) ~= "table" then
        return { ok = false, key = "ERR" }
    end
    if res.ok == false and res.key == "TOO_FAST" then
        task.wait(0.25)
        ok, res = pcall(function(...)
            return rf:InvokeServer(...)
        end, ...)
    end
    return res
end

-- // UI Minimalis & Draggable
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AxomJB_DurianFarm_V2"
ScreenGui.ResetOnSpawn = false
pcall(function() ScreenGui.Parent = CoreGui end)
if not ScreenGui.Parent then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 240, 0, 182)
MainFrame.Position = UDim2.new(0.04, 0, 0.32, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)
local UIStroke = Instance.new("UIStroke", MainFrame)
UIStroke.Color = Color3.fromRGB(255, 195, 45)
UIStroke.Thickness = 1.5

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -16, 0, 28)
Title.Position = UDim2.new(0, 8, 0, 4)
Title.BackgroundTransparency = 1
Title.Text = "⚡ AxomJB | Durian & Sell v2"
Title.TextColor3 = Color3.fromRGB(255, 205, 65)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = MainFrame

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -16, 0, 22)
StatusLabel.Position = UDim2.new(0, 8, 0, 32)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Status: Standby"
StatusLabel.TextColor3 = Color3.fromRGB(180, 185, 195)
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextSize = 12
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Parent = MainFrame

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(1, -16, 0, 34)
ToggleBtn.Position = UDim2.new(0, 8, 0, 60)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
ToggleBtn.Text = "AUTO FARM: OFF"
ToggleBtn.TextColor3 = Color3.fromRGB(255, 95, 95)
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 13
ToggleBtn.Parent = MainFrame
Instance.new("UICorner", ToggleBtn).CornerRadius = UDim.new(0, 6)

local SellBtn = Instance.new("TextButton")
SellBtn.Size = UDim2.new(1, -16, 0, 30)
SellBtn.Position = UDim2.new(0, 8, 0, 102)
SellBtn.BackgroundColor3 = Color3.fromRGB(28, 52, 38)
SellBtn.Text = "Auto Sell & Proximity: ON"
SellBtn.TextColor3 = Color3.fromRGB(90, 255, 130)
SellBtn.Font = Enum.Font.GothamSemibold
SellBtn.TextSize = 12
SellBtn.Parent = MainFrame
Instance.new("UICorner", SellBtn).CornerRadius = UDim.new(0, 6)

local ModeBtn = Instance.new("TextButton")
ModeBtn.Size = UDim2.new(1, -16, 0, 30)
ModeBtn.Position = UDim2.new(0, 8, 0, 140)
ModeBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 44)
ModeBtn.Text = "Mode Lempar: Ground (Bawah)"
ModeBtn.TextColor3 = Color3.fromRGB(220, 225, 235)
ModeBtn.Font = Enum.Font.GothamSemibold
ModeBtn.TextSize = 12
ModeBtn.Parent = MainFrame
Instance.new("UICorner", ModeBtn).CornerRadius = UDim.new(0, 6)

local function setStatus(msg)
    StatusLabel.Text = "Status: " .. msg
end

ToggleBtn.MouseButton1Click:Connect(function()
    Config.Enabled = not Config.Enabled
    if Config.Enabled then
        ToggleBtn.Text = "AUTO FARM: ON"
        ToggleBtn.TextColor3 = Color3.fromRGB(90, 255, 130)
        ToggleBtn.BackgroundColor3 = Color3.fromRGB(28, 52, 38)
        setStatus("Memulai sistem...")
    else
        ToggleBtn.Text = "AUTO FARM: OFF"
        ToggleBtn.TextColor3 = Color3.fromRGB(255, 95, 95)
        ToggleBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
        setStatus("Dimatikan")
        pcall(function() invokeClimb("End") end)
    end
end)

SellBtn.MouseButton1Click:Connect(function()
    Config.AutoSell = not Config.AutoSell
    if Config.AutoSell then
        SellBtn.Text = "Auto Sell & Proximity: ON"
        SellBtn.TextColor3 = Color3.fromRGB(90, 255, 130)
        SellBtn.BackgroundColor3 = Color3.fromRGB(28, 52, 38)
    else
        SellBtn.Text = "Auto Sell & Proximity: OFF"
        SellBtn.TextColor3 = Color3.fromRGB(255, 95, 95)
        SellBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
    end
end)

ModeBtn.MouseButton1Click:Connect(function()
    if Config.ThrowMode == "Ground" then
        Config.ThrowMode = "Player"
        ModeBtn.Text = "Mode Lempar: Player (Catcher)"
    else
        Config.ThrowMode = "Ground"
        ModeBtn.Text = "Mode Lempar: Ground (Bawah)"
    end
end)

-- // Helper Pencari Karakter & Objek
local function getCharacterParts()
    local char = LocalPlayer.Character
    if not char then return nil, nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    return char, hum, hrp
end

-- // Pencari NPC / Booth Penjualan Durian (Auto Sell Proximity)
local function findSellPoint()
    local keywords = { "sell", "jual", "buyer", "market", "shop", "merchant", "kasir", "durian" }
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") and obj.Enabled then
            local actionText = string.lower(obj.ActionText or "")
            local objText = string.lower(obj.ObjectText or "")
            local parentName = obj.Parent and string.lower(obj.Parent.Name) or ""
            local grandParentName = (obj.Parent and obj.Parent.Parent) and string.lower(obj.Parent.Parent.Name) or ""

            -- Hindari prompt panjat pohon
            if obj.Name ~= "DurianClimbPrompt" and not obj:IsDescendantOf(workspace:FindFirstChild("DurianClimbSpots") or workspace) then
                for _, kw in ipairs(keywords) do
                    if string.find(actionText, kw) or string.find(objText, kw) or string.find(parentName, kw) or string.find(grandParentName, kw) then
                        local part = obj.Parent:IsA("BasePart") and obj.Parent or obj.Parent:FindFirstAncestorWhichIsA("BasePart")
                        if part then
                            return part, obj
                        end
                    end
                end
            end
        end
    end
    return nil, nil
end

-- // Eksekusi Auto Sell (Setor Durian ke Pembeli)
local function executeAutoSell(hrp)
    if not Config.AutoSell then return false end
    local sellPart, sellPrompt = findSellPoint()
    if sellPart and sellPrompt then
        setStatus("Menjual durian...")
        hrp.CFrame = sellPart.CFrame + Vector3.new(0, 2.5, 0)
        task.wait(0.25)
        for _ = 1, 3 do
            if LocalPlayer:GetAttribute("Carrying") == nil and not LocalPlayer.Character:FindFirstChildOfClass("Tool") then
                break
            end
            triggerPrompt(sellPrompt)
            task.wait(0.25)
        end
        return true
    end
    return false
end

-- // Auto Proximity Pungut Semua Durian Jatuh di Tanah
local function collectAllDroppedDurians(hrp)
    local folders = { "OrchardDropped", "OrchardDiscarded" }
    local collectedAny = false

    for _, folderName in ipairs(folders) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            for _, item in ipairs(folder:GetChildren()) do
                if not Config.Enabled then break end
                -- Jika sudah penuh saat memungut, langsung jual dulu
                if LocalPlayer:GetAttribute("Carrying") ~= nil then
                    executeAutoSell(hrp)
                end

                local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
                local targetPart = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart")
                if prompt and targetPart then
                    setStatus("Mengambil durian jatuh...")
                    hrp.CFrame = targetPart.CFrame + Vector3.new(0, 2.5, 0)
                    task.wait(0.15)
                    triggerPrompt(prompt)
                    collectedAny = true
                    task.wait(0.15)
                end
            end
        end
    end

    -- Jika setelah memungut karakter membawa durian, langsung jual
    if Config.AutoSell and (LocalPlayer:GetAttribute("Carrying") ~= nil or LocalPlayer.Character:FindFirstChildOfClass("Tool")) then
        executeAutoSell(hrp)
    end

    return collectedAny
end

local function findNearestTreeWithFruit(hrp)
    local spots = workspace:FindFirstChild("DurianClimbSpots")
    if not spots then return nil, nil end

    local bestTree, bestSpot, bestDist = nil, nil, math.huge
    for _, spot in ipairs(spots:GetChildren()) do
        local treeVal = spot:FindFirstChild("Tree")
        local tree = treeVal and treeVal:IsA("ObjectValue") and treeVal.Value or nil
        if tree and tree:GetAttribute("ClimbBusyBy") == nil then
            local fruitCount = tonumber(tree:GetAttribute("FruitCount")) or 0
            if fruitCount > 0 and spot:IsA("BasePart") then
                local dist = (spot.Position - hrp.Position).Magnitude
                if dist < bestDist then
                    bestDist = dist
                    bestTree = tree
                    bestSpot = spot
                end
            end
        end
    end
    return bestTree, bestSpot
end

local function getFruitsOnTree(path)
    local folder = workspace:FindFirstChild("OrchardFruit")
    local list = {}
    if not folder then return list end

    for _, fruit in ipairs(folder:GetChildren()) do
        if fruit:IsA("Model")
            and fruit:GetAttribute("ClimbHeldBy") == nil
            and fruit:GetAttribute("ThrowT0") == nil
            and fruit:GetAttribute("ClimbCut") == nil then
            local tip = fruit:GetAttribute("Tip")
            if typeof(tip) == "Vector3" then
                local s, radial = DurianTrunk.project(path, tip)
                if radial <= 9 and s <= path.total then
                    table.insert(list, { model = fruit, tip = tip, s = s })
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.s < b.s end)
    return list
end

local function findCatcherPlayer()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local cHrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if cHrp and plr.Character:GetAttribute("DurianCatchReady") == LocalPlayer.UserId then
                return plr
            end
        end
    end
    return nil
end

-- // Loop Latar Belakang: Auto Proximity Instan (Saat Karakter Dekat Durian / Booth Sell)
task.spawn(function()
    while true do
        task.wait(0.2)
        if not Config.Enabled then continue end
        local _, _, hrp = getCharacterParts()
        if not hrp then continue end

        -- Cek buah jatuh di radius dekat tanpa perlu teleport
        for _, folderName in ipairs({ "OrchardDropped", "OrchardDiscarded" }) do
            local folder = workspace:FindFirstChild(folderName)
            if folder then
                for _, item in ipairs(folder:GetChildren()) do
                    local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
                    local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart")
                    if prompt and prompt.Enabled and part and (part.Position - hrp.Position).Magnitude <= (prompt.MaxActivationDistance + 4) then
                        triggerPrompt(prompt)
                    end
                end
            end
        end
    end
end)

-- // Core Loop Auto Farm Utama
task.spawn(function()
    while true do
        task.wait(Config.ScanDelay)
        if not Config.Enabled then continue end

        local char, hum, hrp = getCharacterParts()
        if not (char and hum and hrp and hum.Health > 0) then
            setStatus("Menunggu karakter...")
            continue
        end

        -- Cek apakah karakter sedang membawa durian / tool hasil panen -> langsung jual
        if LocalPlayer:GetAttribute("Carrying") ~= nil or char:FindFirstChildOfClass("Tool") then
            if Config.AutoSell then
                local sold = executeAutoSell(hrp)
                if not sold then
                    setStatus("Titik jual tidak ditemukan!")
                    task.wait(1)
                end
            else
                setStatus("Bawaan penuh (Auto Sell OFF)")
            end
            continue
        end

        -- Pungut durian yang jatuh terlebih dahulu sebelum memanjat pohon baru
        collectAllDroppedDurians(hrp)

        local tree, spot = findNearestTreeWithFruit(hrp)
        if not (tree and spot) then
            setStatus("Menunggu pohon berbuah...")
            continue
        end

        setStatus("Menuju: " .. tree.Name)
        hrp.CFrame = spot.CFrame + Vector3.new(0, 2, 0)
        task.wait(0.2)

        -- Trigger ProximityPrompt pohon jika ada, lalu panggil Remote Start
        local spotPrompt = spot:FindFirstChildWhichIsA("ProximityPrompt")
        if spotPrompt then triggerPrompt(spotPrompt) end

        local startRes = invokeClimb("Start", tree)
        if not (startRes and startRes.ok) then
            setStatus("Gagal panjat (" .. tostring(startRes and startRes.key) .. ")")
            task.wait(0.5)
            continue
        end

        local path = DurianTrunk.path(tree)

        while Config.Enabled do
            char, hum, hrp = getCharacterParts()
            if not (char and hum and hrp and hum.Health > 0) then break end
            if LocalPlayer:GetAttribute("Carrying") ~= nil then break end

            local fruits = getFruitsOnTree(path)
            if #fruits == 0 then
                setStatus("Pohon bersih! Turun...")
                break
            end

            local target = fruits[1]
            if not target.model.Parent then continue end

            local targetTheta = DurianTrunk.sideOf(path, target.tip)
            local targetS = math.clamp(target.s - 1.5, path.footS, path.topS)
            local bodyCF = DurianTrunk.bodyFrame(path, targetS, targetTheta)
            hrp.CFrame = bodyCF
            hrp.AssemblyLinearVelocity = Vector3.zero
            task.wait(0.15)

            setStatus("Memotong: " .. target.model.Name)
            local cutBegin = invokeClimb("CutBegin", target.model.Name)
            if cutBegin and cutBegin.ok then
                local cutTime = (type(cutBegin.data) == "table" and tonumber(cutBegin.data.cutTime))
                    or DurianClimbRules.cutSeconds(1)
                task.wait(cutTime + Config.CutBuffer)

                local cutDone = invokeClimb("Cut", target.model.Name)
                if cutDone and cutDone.ok then
                    task.wait(0.15)
                    local threw = false
                    if Config.ThrowMode == "Player" then
                        local catcher = findCatcherPlayer()
                        if catcher then
                            setStatus("Lempar ke " .. catcher.DisplayName)
                            local tRes = invokeClimb("Throw", "Player", catcher.UserId)
                            threw = tRes and tRes.ok
                        end
                    end

                    if not threw then
                        setStatus("Menjatuhkan durian...")
                        local dropPos = path.base + Vector3.new(3, 0.5, 3)
                        invokeClimb("Throw", "Ground", dropPos)
                    end
                    task.wait(0.3)
                end
            else
                task.wait(0.2)
            end
        end

        invokeClimb("End")
        task.wait(0.25)
        collectAllDroppedDurians(hrp)
    end
end)
