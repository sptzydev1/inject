-- // AxomJB - Durian Orchard Auto-Farm Engine (Delta Compatible)
-- // Fitur: Auto Climb, Auto Cut, Auto Throw/Drop, Anti-Idle & UI Toggle

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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
    ThrowMode = "Ground", -- "Ground" (Jatuhkan ke bawah) atau "Player" (Lempar ke pemain terdekat)
    ScanDelay = 0.35,
    CutBuffer = 0.15,
    AutoCollect = true
}

-- // Anti-AFK
LocalPlayer.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

-- // Helper Remote Wrapper (Sesuai Struktur Game)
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

-- // UI Minimalis & Draggable (Delta Ready)
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AxomJB_DurianFarm"
ScreenGui.ResetOnSpawn = false
pcall(function() ScreenGui.Parent = CoreGui end)
if not ScreenGui.Parent then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 230, 0, 145)
MainFrame.Position = UDim2.new(0.04, 0, 0.35, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

local UICorner = Instance.new("UICorner", MainFrame)
UICorner.CornerRadius = UDim.new(0, 8)

local UIStroke = Instance.new("UIStroke", MainFrame)
UIStroke.Color = Color3.fromRGB(255, 195, 45)
UIStroke.Thickness = 1.5

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -16, 0, 28)
Title.Position = UDim2.new(0, 8, 0, 4)
Title.BackgroundTransparency = 1
Title.Text = "⚡ AxomJB | Durian Farm"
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

local ModeBtn = Instance.new("TextButton")
ModeBtn.Size = UDim2.new(1, -16, 0, 30)
ModeBtn.Position = UDim2.new(0, 8, 0, 102)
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
        setStatus("Mencari pohon...")
    else
        ToggleBtn.Text = "AUTO FARM: OFF"
        ToggleBtn.TextColor3 = Color3.fromRGB(255, 95, 95)
        ToggleBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
        setStatus("Dimatikan")
        pcall(function() invokeClimb("End") end)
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

-- // Fungsi Pencari Target
local function getCharacterParts()
    local char = LocalPlayer.Character
    if not char then return nil, nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    return char, hum, hrp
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

local function findCatcherPlayer(treeBase)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local cHrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if cHrp and plr.Character:GetAttribute("DurianCatchReady") == LocalPlayer.UserId then
                return plr, cHrp.Position + Vector3.new(0, 0.4, 0)
            end
        end
    end
    return nil, nil
end

local function collectDroppedFruits(hrp)
    if not Config.AutoCollect then return end
    local dropped = workspace:FindFirstChild("OrchardDropped")
    if not dropped then return end

    for _, item in ipairs(dropped:GetChildren()) do
        if not Config.Enabled then break end
        local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
        local targetPart = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart")
        if prompt and targetPart then
            hrp.CFrame = targetPart.CFrame + Vector3.new(0, 2.5, 0)
            task.wait(0.15)
            pcall(function()
                fireproximityprompt(prompt)
            end)
            task.wait(0.15)
        end
    end
end

-- // Core Loop Auto Farm
task.spawn(function()
    while true do
        task.wait(Config.ScanDelay)
        if not Config.Enabled then continue end

        local char, hum, hrp = getCharacterParts()
        if not (char and hum and hrp and hum.Health > 0) then
            setStatus("Menunggu karakter...")
            continue
        end

        -- Jika sedang membawa hasil panen penuh, berhenti panjat sementara
        if LocalPlayer:GetAttribute("Carrying") ~= nil then
            setStatus("Tas/Bawaan penuh! Setor dulu.")
            continue
        end

        local tree, spot = findNearestTreeWithFruit(hrp)
        if not (tree and spot) then
            setStatus("Belum ada pohon berbuah...")
            collectDroppedFruits(hrp)
            continue
        end

        -- Dekati spot pohon
        setStatus("Menuju pohon: " .. tree.Name)
        hrp.CFrame = spot.CFrame + Vector3.new(0, 2, 0)
        task.wait(0.25)

        -- Mulai memanjat via Remote asli game
        local startRes = invokeClimb("Start", tree)
        if not (startRes and startRes.ok) then
            setStatus("Gagal panjat (" .. tostring(startRes and startRes.key) .. ")")
            task.wait(0.5)
            continue
        end

        local path = DurianTrunk.path(tree)
        local side = (type(startRes.data) == "table" and startRes.data.side) or DurianTrunk.sideOf(path, hrp.Position)

        -- Loop panen semua buah di pohon ini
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

            -- Posisikan karakter sejajar dengan tangkai buah
            local targetTheta = DurianTrunk.sideOf(path, target.tip)
            local targetS = math.clamp(target.s - 1.5, path.footS, path.topS)
            local bodyCF = DurianTrunk.bodyFrame(path, targetS, targetTheta)
            hrp.CFrame = bodyCF
            hrp.AssemblyLinearVelocity = Vector3.zero
            task.wait(0.15)

            -- Mulai potong tangkai durian
            setStatus("Memotong: " .. target.model.Name)
            local cutBegin = invokeClimb("CutBegin", target.model.Name)
            if cutBegin and cutBegin.ok then
                local cutTime = (type(cutBegin.data) == "table" and tonumber(cutBegin.data.cutTime))
                    or DurianClimbRules.cutSeconds(1)
                task.wait(cutTime + Config.CutBuffer)

                local cutDone = invokeClimb("Cut", target.model.Name)
                if cutDone and cutDone.ok then
                    task.wait(0.15)
                    -- Lempar durian ke pemain catcher atau ke tanah di bawah pohon
                    local threw = false
                    if Config.ThrowMode == "Player" then
                        local catcher, _ = findCatcherPlayer(path.base)
                        if catcher then
                            setStatus("Melempar ke " .. catcher.DisplayName)
                            local tRes = invokeClimb("Throw", "Player", catcher.UserId)
                            threw = tRes and tRes.ok
                        end
                    end

                    if not threw then
                        setStatus("Menjatuhkan durian ke tanah")
                        local dropPos = path.base + Vector3.new(3, 0.5, 3)
                        invokeClimb("Throw", "Ground", dropPos)
                    end
                    task.wait(0.35)
                end
            else
                task.wait(0.25)
            end
        end

        -- Akhiri sesi panjat dan ambil buah yang jatuh
        invokeClimb("End")
        task.wait(0.3)
        collectDroppedFruits(hrp)
    end
end)
