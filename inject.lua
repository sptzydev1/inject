-- // AxomJB - Durian Orchard Teleport Module (Delta Compatible)
-- // Logika Murni: Teleport ke Climb Spot, Pohon Durian, Durian Jatuh & Titik Jual (Sell)

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- // Helper Karakter & CFrame
local function getHRP()
    local char = LocalPlayer.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hum and hum.Health > 0 and hrp and hrp:IsA("BasePart") then
        return hrp
    end
    return nil
end

local function teleportToCFrame(cf, yOffset)
    local hrp = getHRP()
    if not hrp or typeof(cf) ~= "CFrame" then return false end
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.CFrame = cf + Vector3.new(0, yOffset or 2.5, 0)
    return true
end

local function teleportToPos(pos, yOffset)
    local hrp = getHRP()
    if not hrp or typeof(pos) ~= "Vector3" then return false end
    local lookDir = hrp.CFrame.LookVector
    local flatDir = Vector3.new(lookDir.X, 0, lookDir.Z)
    local targetPos = pos + Vector3.new(0, yOffset or 2.5, 0)
    hrp.AssemblyLinearVelocity = Vector3.zero
    if flatDir.Magnitude > 0.05 then
        hrp.CFrame = CFrame.lookAt(targetPos, targetPos + flatDir.Unit)
    else
        hrp.CFrame = CFrame.new(targetPos)
    end
    return true
end

-- // Resolver Target Teleport
local function tpToNearestClimbSpot()
    local hrp = getHRP()
    if not hrp then return false, "Karakter belum siap" end
    local spots = workspace:FindFirstChild("DurianClimbSpots")
    if not spots then return false, "DurianClimbSpots tidak ada" end

    local bestCF, bestDist = nil, math.huge
    for _, spot in ipairs(spots:GetChildren()) do
        if spot:IsA("BasePart") then
            local dist = (spot.Position - hrp.Position).Magnitude
            if dist < bestDist then
                bestDist = dist
                bestCF = spot.CFrame
            end
        end
    end

    if bestCF then
        teleportToCFrame(bestCF, 2.5)
        return true, string.format("TP Spot (%.0fm)", bestDist)
    end
    return false, "Spot tidak ditemukan"
end

local function tpToNearestFruitTree()
    local hrp = getHRP()
    if not hrp then return false, "Karakter belum siap" end
    local spots = workspace:FindFirstChild("DurianClimbSpots")
    if not spots then return false, "DurianClimbSpots tidak ada" end

    local bestCF, bestDist, bestName = nil, math.huge, "Tree"
    for _, spot in ipairs(spots:GetChildren()) do
        local treeVal = spot:FindFirstChild("Tree")
        local tree = treeVal and treeVal:IsA("ObjectValue") and treeVal.Value or nil
        local count = tree and (tonumber(tree:GetAttribute("FruitCount")) or 0) or 0
        if tree and count > 0 and spot:IsA("BasePart") then
            local dist = (spot.Position - hrp.Position).Magnitude
            if dist < bestDist then
                bestDist = dist
                bestCF = spot.CFrame
                bestName = tree.Name
            end
        end
    end

    if bestCF then
        teleportToCFrame(bestCF, 2.5)
        return true, "TP Pohon: " .. bestName
    end
    return false, "Tidak ada pohon berbuah"
end

local function tpToNearestDroppedDurian()
    local hrp = getHRP()
    if not hrp then return false, "Karakter belum siap" end

    local bestPos, bestDist = nil, math.huge
    for _, folderName in ipairs({ "OrchardDropped", "OrchardDiscarded", "OrchardFruit" }) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            for _, item in ipairs(folder:GetChildren()) do
                local pos = nil
                if item:IsA("BasePart") then
                    pos = item.Position
                elseif item:IsA("Model") then
                    local tip = item:GetAttribute("Tip")
                    if typeof(tip) == "Vector3" then
                        pos = tip
                    else
                        pos = item:GetPivot().Position
                    end
                end
                if pos then
                    local dist = (pos - hrp.Position).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        bestPos = pos
                    end
                end
            end
        end
    end

    if bestPos then
        teleportToPos(bestPos, 2.5)
        return true, string.format("TP Durian (%.0fm)", bestDist)
    end
    return false, "Durian tidak ditemukan"
end

local function tpToSellPoint()
    local hrp = getHRP()
    if not hrp then return false, "Karakter belum siap" end

    local keywords = { "sell", "jual", "buyer", "market", "shop", "merchant", "kasir", "durian" }
    local spotsFolder = workspace:FindFirstChild("DurianClimbSpots")
    local bestPos, bestDist = nil, math.huge

    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ProximityPrompt") and not (spotsFolder and obj:IsDescendantOf(spotsFolder)) then
            local a = string.lower(obj.ActionText or "")
            local o = string.lower(obj.ObjectText or "")
            local p = obj.Parent and string.lower(obj.Parent.Name) or ""
            local gp = (obj.Parent and obj.Parent.Parent) and string.lower(obj.Parent.Parent.Name) or ""
            for _, kw in ipairs(keywords) do
                if string.find(a, kw) or string.find(o, kw) or string.find(p, kw) or string.find(gp, kw) then
                    local part = obj.Parent:IsA("BasePart") and obj.Parent or obj.Parent:FindFirstAncestorWhichIsA("BasePart")
                    if part then
                        local dist = (part.Position - hrp.Position).Magnitude
                        if dist < bestDist then
                            bestDist = dist
                            bestPos = part.Position
                        end
                    end
                    break
                end
            end
        end
    end

    if not bestPos then
        local mapFolder = workspace:FindFirstChild("Map")
        local house = mapFolder and mapFolder:FindFirstChild("DurianGoldHouse")
        if house then
            bestPos = house:GetPivot().Position
        end
    end

    if bestPos then
        teleportToPos(bestPos, 2.5)
        return true, "TP ke Titik Sell"
    end
    return false, "Titik Sell tidak ditemukan"
end

-- // UI Teleport Panel (Draggable)
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AxomJB_TeleportOnly"
ScreenGui.ResetOnSpawn = false
pcall(function() ScreenGui.Parent = CoreGui end)
if not ScreenGui.Parent then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local Frame = Instance.new("Frame")
Frame.Size = UDim2.new(0, 225, 0, 212)
Frame.Position = UDim2.new(0.04, 0, 0.30, 0)
Frame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
Frame.BorderSizePixel = 0
Frame.Active = true
Frame.Draggable = true
Frame.Parent = ScreenGui
Instance.new("UICorner", Frame).CornerRadius = UDim.new(0, 8)

local Stroke = Instance.new("UIStroke", Frame)
Stroke.Color = Color3.fromRGB(255, 195, 45)
Stroke.Thickness = 1.5

local Header = Instance.new("TextLabel")
Header.Size = UDim2.new(1, -16, 0, 26)
Header.Position = UDim2.new(0, 8, 0, 4)
Header.BackgroundTransparency = 1
Header.Text = "⚡ AxomJB | Durian TP"
Header.TextColor3 = Color3.fromRGB(255, 205, 65)
Header.Font = Enum.Font.GothamBold
Header.TextSize = 14
Header.TextXAlignment = Enum.TextXAlignment.Left
Header.Parent = Frame

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -16, 0, 20)
Status.Position = UDim2.new(0, 8, 0, 28)
Status.BackgroundTransparency = 1
Status.Text = "Status: Siap Teleport"
Status.TextColor3 = Color3.fromRGB(185, 190, 200)
Status.Font = Enum.Font.Gotham
Status.TextSize = 12
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Frame

local function makeBtn(text, yPos, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -16, 0, 32)
    btn.Position = UDim2.new(0, 8, 0, yPos)
    btn.BackgroundColor3 = Color3.fromRGB(30, 34, 46)
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(235, 240, 250)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 12
    btn.Parent = Frame
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    btn.MouseButton1Click:Connect(function()
        local _, msg = callback()
        Status.Text = "Status: " .. tostring(msg)
    end)
    return btn
end

makeBtn("TP ke Pohon Berbuah Terdekat", 54, tpToNearestFruitTree)
makeBtn("TP ke Climb Spot Terdekat", 92, tpToNearestClimbSpot)
makeBtn("TP ke Durian Terdekat", 130, tpToNearestDroppedDurian)
makeBtn("TP ke Titik Sell", 168, tpToSellPoint)
