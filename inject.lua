--[[
    IKYY FISHING ENGINE (STANDALONE + FAST SAFE / ANTI-SPAM GUARD + REMOTE SCANNER)
    - Tanpa hook (lebih stabil & tidak menambah jejak hook di klien)
    - Preset lebih cepat dengan rate-limit, jitter & adaptive backoff tetap aktif
    - Scan otomatis RemoteEvent/RemoteFunction jika nama remote bawaan tidak ditemukan
]]

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local CoreDest = pcall(function() return CoreGui.Name end) and CoreGui or LocalPlayer:WaitForChild("PlayerGui")

-- ═══════════════════════════════════════════════════════════════════════
-- KONFIGURASI FISHING ENGINE (FAST SAFE / ANTI-SPAM)
-- ═══════════════════════════════════════════════════════════════════════
local FishConfig = {
    Enabled = false,
    SafeMode = true,           -- Jeda acak kecil + rate-limit + backoff saat gagal/timeout
    SafeJitter = 0.03,         -- Variasi jeda acak halus (detik) agar pola tidak kaku
    MinCycleInterval = 0.14,   -- Jeda minimum antar siklus (lebih cepat namun tetap terjaga)
    MaxRemoteCallsPerSec = 22, -- Batas panggilan remote per detik
    BackoffStep = 0.15,        -- Penambahan jeda saat gagal/timeout beruntun
    MaxBackoff = 1.2,          -- Batas maksimum backoff (detik)
    SkipRodCheck = false,      -- Ubah ke true jika game tidak memakai Tool rod standar
    NoVisualFishing = true,
    HideFishingGui = true,
    CastDelay = 0.08,
    ReelInterval = 0.04,
    CycleDelay = 0.08,
    Power = 0.85,
    AutoEquipRod = true,
    AutoSellWhenFull = true,
    PerfWindowSeconds = 1.0,
    PerfLogInterval = 2.0,
    VerboseLog = false
}

local FishState = {
    MinigameActive = false,
    LastGUID = nil,
    IsFishing = false,
    CaughtSignal = 0,
    CyclesAttempted = 0,
    CyclesCompleted = 0,
    CyclesPerSecond = 0,
    AvgCycleMs = 0,
    LastCycleMs = 0,
    LastStatus = "Ready",
    LastAttemptClock = 0,
    ConsecutiveFailures = 0,
    CurrentBackoff = 0
}

local fishCompletionTimestamps: { number } = {}
local remoteCallTimestamps: { number } = {}
local fishLastPerfClock = os.clock()
local fishSmoothedCycleSec = 0
local hiddenFishVisuals: { [Instance]: { Parent: Instance?, Enabled: boolean?, Transparency: number? } } = {}

local function fishLog(...)
    if FishConfig.VerboseLog then
        print("[IkyyFish]", ...)
    end
end

local function safeWait(baseDelay: number, useJitter: boolean?)
    local d = math.max(tonumber(baseDelay) or 0, 0)
    if useJitter and FishConfig.SafeMode then
        local jitter = math.max(tonumber(FishConfig.SafeJitter) or 0, 0)
        if jitter > 0 then
            d += math.random() * jitter
        end
    end
    if d > 0 then
        task.wait(d)
    else
        RunService.Heartbeat:Wait()
    end
end

local function waitRemoteSlot()
    if not FishConfig.SafeMode then return end
    local maxCps = math.max(tonumber(FishConfig.MaxRemoteCallsPerSec) or 22, 1)
    while FishConfig.Enabled do
        local now = os.clock()
        local cutoff = now - 1.0
        while #remoteCallTimestamps > 0 and remoteCallTimestamps[1] < cutoff do
            table.remove(remoteCallTimestamps, 1)
        end
        if #remoteCallTimestamps < maxCps then
            table.insert(remoteCallTimestamps, now)
            return
        end
        local waitNeeded = math.max((remoteCallTimestamps[1] + 1.0) - now, 0.01)
        task.wait(math.min(waitNeeded, 0.1))
    end
end

local function safeInvoke(rem: RemoteFunction?, ...)
    if not rem then return false end
    waitRemoteSlot()
    return pcall(rem.InvokeServer, rem, ...)
end

local function safeFire(rem: RemoteEvent?, ...)
    if not rem then return false end
    waitRemoteSlot()
    return pcall(rem.FireServer, rem, ...)
end

local function recordCycleOutcome(success: boolean)
    if success then
        FishState.ConsecutiveFailures = 0
        FishState.CurrentBackoff = 0
    else
        FishState.ConsecutiveFailures += 1
        if FishConfig.SafeMode then
            local step = math.max(tonumber(FishConfig.BackoffStep) or 0.15, 0)
            local cap = math.max(tonumber(FishConfig.MaxBackoff) or 1.2, step)
            FishState.CurrentBackoff = math.min(FishState.ConsecutiveFailures * step, cap)
        else
            FishState.CurrentBackoff = 0
        end
    end
end

-- ═══════════════════════════════════════════════════════════════════════
-- NO VISUAL FISHING
-- ═══════════════════════════════════════════════════════════════════════
local function fishRememberAndHide(inst: Instance)
    if not inst or not inst.Parent or hiddenFishVisuals[inst] then
        return
    end

    local rec = { Parent = inst.Parent }
    if inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles") or inst:IsA("Highlight") or inst:IsA("ScreenGui") then
        rec.Enabled = inst.Enabled
        inst.Enabled = false
    elseif inst:IsA("BasePart") or inst:IsA("Decal") then
        rec.Transparency = inst.Transparency
        inst.Transparency = 1
    end

    local n = string.lower(inst.Name)
    local isFishingProp = string.find(n, "bobber")
        or string.find(n, "float")
        or string.find(n, "line")
        or string.find(n, "hook")
        or string.find(n, "caughtfish")
        or string.find(n, "fishingvisual")
        or inst:GetAttribute("FishingVisual") == true

    if isFishingProp and not inst:IsA("ScreenGui") then
        inst.Parent = nil
    end

    hiddenFishVisuals[inst] = rec
end

local function fishRestoreVisuals()
    for inst, rec in pairs(hiddenFishVisuals) do
        pcall(function()
            if rec.Enabled ~= nil and (inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles") or inst:IsA("Highlight") or inst:IsA("ScreenGui")) then
                inst.Enabled = rec.Enabled
            end
            if rec.Transparency ~= nil and (inst:IsA("BasePart") or inst:IsA("Decal")) then
                inst.Transparency = rec.Transparency
            end
            if rec.Parent and inst.Parent == nil then
                inst.Parent = rec.Parent
            end
        end)
        hiddenFishVisuals[inst] = nil
    end
end

local function fishSuppressVisuals()
    if not FishConfig.NoVisualFishing then
        fishRestoreVisuals()
        return
    end

    local cam = workspace.CurrentCamera
    if cam then
        local schoolRoot = cam:FindFirstChild("ClientRuntimeSchools")
        if schoolRoot then
            for _, child in ipairs(schoolRoot:GetChildren()) do
                pcall(function() child:Destroy() end)
            end
        end
    end

    local char = LocalPlayer.Character
    if char then
        for _, desc in ipairs(char:GetDescendants()) do
            local n = string.lower(desc.Name)
            if desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Beam") or string.find(n, "bobber") or string.find(n, "line") then
                pcall(fishRememberAndHide, desc)
            end
        end
    end

    for _, obj in ipairs(workspace:GetChildren()) do
        local n = string.lower(obj.Name)
        if string.find(n, "bobber") or string.find(n, "fishing") or string.find(n, "caught") then
            for _, desc in ipairs(obj:GetDescendants()) do
                if desc:IsA("BasePart") or desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Beam") or desc:IsA("Highlight") then
                    pcall(fishRememberAndHide, desc)
                end
            end
            if obj:IsA("BasePart") or obj:IsA("Model") then
                pcall(fishRememberAndHide, obj)
            end
        end
    end

    if FishConfig.HideFishingGui then
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if pg then
            for _, gui in ipairs(pg:GetChildren()) do
                if gui:IsA("ScreenGui") and gui.Name ~= "IkyyFishingEngineUI" and gui.Enabled then
                    local gn = string.lower(gui.Name)
                    if string.find(gn, "fish") or string.find(gn, "minigame") or string.find(gn, "reel") then
                        pcall(fishRememberAndHide, gui)
                    end
                end
            end
        end
    end
end

-- ═══════════════════════════════════════════════════════════════════════
-- TELEMETRI CPS & REMOTE SCANNER + FALLBACK
-- ═══════════════════════════════════════════════════════════════════════
local function fishUpdateMetrics(completedNow: boolean, durationSec: number)
    local now = os.clock()
    FishState.LastCycleMs = durationSec * 1000

    if fishSmoothedCycleSec == 0 then
        fishSmoothedCycleSec = durationSec
    else
        fishSmoothedCycleSec = fishSmoothedCycleSec * 0.85 + durationSec * 0.15
    end
    FishState.AvgCycleMs = fishSmoothedCycleSec * 1000

    if completedNow then
        table.insert(fishCompletionTimestamps, now)
    end

    local winSec = math.max(tonumber(FishConfig.PerfWindowSeconds) or 1.0, 0.1)
    local cutoff = now - winSec
    while #fishCompletionTimestamps > 0 and fishCompletionTimestamps[1] < cutoff do
        table.remove(fishCompletionTimestamps, 1)
    end

    FishState.CyclesPerSecond = #fishCompletionTimestamps / winSec

    local logInt = tonumber(FishConfig.PerfLogInterval) or 0
    if logInt > 0 and (now - fishLastPerfClock) >= logInt then
        fishLastPerfClock = now
        local rate = FishState.CyclesAttempted > 0
            and (FishState.CyclesCompleted / FishState.CyclesAttempted) * 100
            or 0
        print(string.format(
            "[IkyyFish-Perf] CPS: %.1f | Avg: %.2f ms | Done: %d/%d (%.1f%%) | Caught: %d | Backoff: %.2fs | Status: %s",
            FishState.CyclesPerSecond,
            FishState.AvgCycleMs,
            FishState.CyclesCompleted,
            FishState.CyclesAttempted,
            rate,
            FishState.CaughtSignal,
            FishState.CurrentBackoff,
            FishState.LastStatus
        ))
    end
end

local cachedNetModule = nil
local netChecked = false

local function getNetModule()
    if netChecked then
        return cachedNetModule
    end
    netChecked = true

    local packages = ReplicatedStorage:FindFirstChild("Packages")
    if not packages then
        return nil
    end

    local netObj = packages:FindFirstChild("Net")
    if not netObj or not netObj:IsA("ModuleScript") then
        return nil
    end

    local ok, mod = pcall(require, netObj)
    if ok and mod then
        cachedNetModule = mod
    end
    return cachedNetModule
end

local function collectAllRemotes()
    local events: { RemoteEvent } = {}
    local functions: { RemoteFunction } = {}
    local seen: { [Instance]: boolean } = {}

    local roots = {
        ReplicatedStorage,
        LocalPlayer:FindFirstChildOfClass("PlayerGui"),
        LocalPlayer.Character
    }

    for _, root in ipairs(roots) do
        if root then
            for _, obj in ipairs(root:GetDescendants()) do
                if not seen[obj] then
                    if obj:IsA("RemoteEvent") then
                        seen[obj] = true
                        table.insert(events, obj)
                    elseif obj:IsA("RemoteFunction") then
                        seen[obj] = true
                        table.insert(functions, obj)
                    end
                end
            end
        end
    end

    return events, functions
end

local allEvents, allFunctions = collectAllRemotes()

local function scoreRemoteName(rem: Instance, keywords: { [string]: number }): number
    local lowerName = string.lower(rem.Name)
    local fullPath = string.lower(rem:GetFullName())
    local score = 0

    for kw, weight in pairs(keywords) do
        if string.find(lowerName, kw, 1, true) then
            score += weight * 2
        elseif string.find(fullPath, kw, 1, true) then
            score += weight
        end
    end

    if string.find(lowerName, "chat", 1, true)
        or string.find(lowerName, "music", 1, true)
        or string.find(lowerName, "setting", 1, true)
        or string.find(lowerName, "effect", 1, true) then
        score -= 5
    end

    return score
end

local function findBestRemote(exactNames: { string }, isFunction: boolean, keywords: { [string]: number })
    local NetMod = getNetModule()

    for _, exactName in ipairs(exactNames) do
        if NetMod then
            local okCall, rem = pcall(function()
                if isFunction then
                    return NetMod:RemoteFunction(exactName)
                end
                return NetMod:RemoteEvent(exactName)
            end)
            if okCall and rem then
                return rem, "NetExact:" .. exactName
            end
        end

        local pool = isFunction and allFunctions or allEvents
        for _, rem in ipairs(pool) do
            if rem.Name == exactName then
                return rem, "Exact:" .. rem:GetFullName()
            end
        end
    end

    local pool = isFunction and allFunctions or allEvents
    local bestRem = nil
    local bestScore = 0

    for _, rem in ipairs(pool) do
        local s = scoreRemoteName(rem, keywords)
        if s > bestScore then
            bestScore = s
            bestRem = rem
        end
    end

    if bestRem and bestScore > 0 then
        return bestRem, string.format("Scan(%d):%s", bestScore, bestRem.Name)
    end

    return nil, "NotFound"
end

local ChargeRem, ChargeSrc = findBestRemote(
    { "ChargeFishingRod", "ChargeRod" },
    true,
    { charge = 4, power = 3, rod = 2, fish = 1 }
)

local CastRem, CastSrc = findBestRemote(
    { "RequestFishingMinigameStarted", "CastRod", "CastLine", "StartFishing" },
    true,
    { cast = 5, start = 3, minigame = 3, fish = 2, rod = 1 }
)

local CompleteRem, CompleteSrc = findBestRemote(
    { "CatchFishCompleted", "FishingCompleted", "ReelComplete", "CompleteFishing" },
    false,
    { complete = 5, catch = 4, reel = 4, finish = 3, fish = 2 }
)

local CaughtRem, CaughtSrc = findBestRemote(
    { "FishCaught", "CaughtFish", "OnFishCaught" },
    false,
    { caught = 5, catch = 3, fish = 2, reward = 1 }
)

local ChangedRem, ChangedSrc = findBestRemote(
    { "FishingMinigameChanged", "MinigameChanged" },
    false,
    { minigame = 4, fish = 2, state = 1 }
)

local StoppedRem, StoppedSrc = findBestRemote(
    { "FishingStopped", "StopFishing" },
    false,
    { stop = 4, fish = 2 }
)

local SellAllRem, SellAllSrc = findBestRemote(
    { "SellAllItems", "SellAll", "SellInventory" },
    true,
    { sellall = 6, sell = 4, inventory = 2 }
)

local FishRemotes = {
    Changed = ChangedRem,
    Stopped = StoppedRem,
    Caught = CaughtRem,
    Complete = CompleteRem,
    Charge = ChargeRem,
    Cast = CastRem,
    SellAll = SellAllRem
}

print(string.format(
    "[IkyyFish-Scan] Cast=%s | Complete=%s | Caught=%s | Sell=%s",
    CastSrc, CompleteSrc, CaughtSrc, SellAllSrc
))

if FishRemotes.Changed then
    FishRemotes.Changed.OnClientEvent:Connect(function(status, payload)
        if status == "Stop" then
            FishState.MinigameActive = false
            FishState.LastGUID = nil
        else
            FishState.MinigameActive = true
            if typeof(payload) == "table" and payload.UUID then
                FishState.LastGUID = payload.UUID
            end
        end
        if FishConfig.NoVisualFishing then
            fishSuppressVisuals()
        end
        fishLog("MinigameChanged:", status)
    end)
end

if FishRemotes.Stopped then
    FishRemotes.Stopped.OnClientEvent:Connect(function()
        FishState.MinigameActive = false
        FishState.IsFishing = false
        FishState.LastGUID = nil
        if FishConfig.NoVisualFishing then
            fishSuppressVisuals()
        end
        fishLog("FishingStopped")
    end)
end

if FishRemotes.Caught then
    FishRemotes.Caught.OnClientEvent:Connect(function()
        FishState.CaughtSignal += 1
        FishState.MinigameActive = false
        FishState.IsFishing = false
        if FishConfig.NoVisualFishing then
            fishSuppressVisuals()
        end
        fishLog("FishCaught!")
    end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- DETEKSI ROD & SIKLUS MEMANCING
-- ═══════════════════════════════════════════════════════════════════════
local function isRodTool(item: Instance)
    if not item or not item:IsA("Tool") then return false end
    local n = string.lower(item.Name)
    local attr = tostring(item:GetAttribute("ItemType") or item:GetAttribute("Category") or item:GetAttribute("Type") or "")
    local lAttr = string.lower(attr)
    if string.find(n, "rod") or string.find(n, "pancing") or string.find(n, "fish") or string.find(n, "reel") or string.find(n, "pole") then
        return true
    end
    if string.find(lAttr, "rod") or string.find(lAttr, "fish") then
        return true
    end
    if item:FindFirstChild("Bobber") or item:FindFirstChild("Handle") then
        for _, d in ipairs(item:GetDescendants()) do
            local dn = string.lower(d.Name)
            if string.find(dn, "bobber") or string.find(dn, "fishing") or string.find(dn, "reel") then
                return true
            end
        end
    end
    return false
end

local function getEquippedRod()
    if FishConfig.SkipRodCheck then return true end
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, item in ipairs(char:GetChildren()) do
        if isRodTool(item) then
            return item
        end
    end
    return nil
end

local function ensureRodEquipped()
    if FishConfig.SkipRodCheck then return true end
    if getEquippedRod() then
        return true
    end
    if not FishConfig.AutoEquipRod then
        return false
    end
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (backpack and hum) then
        return false
    end
    for _, item in ipairs(backpack:GetChildren()) do
        if isRodTool(item) then
            pcall(function() hum:EquipTool(item) end)
            safeWait(0.1, true)
            if getEquippedRod() ~= nil then
                return true
            end
        end
    end
    return false
end

local function getTargetWaterY()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return 0 end

    local power = tonumber(FishConfig.Power) or 0.85
    local origin = hrp.Position + hrp.CFrame.LookVector * (power * 15 + 10)
    local params = RaycastParams.new()
    params.IgnoreWater = false
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { char }

    local result = workspace:Raycast(origin + Vector3.new(0, 10, 0), Vector3.new(0, -120, 0), params)
    if result then
        return result.Position.Y
    end
    return hrp.Position.Y - 3
end

local function runSingleFishCycle()
    local now = os.clock()
    if FishConfig.SafeMode then
        local elapsedSinceAttempt = now - FishState.LastAttemptClock
        local minGap = math.max(tonumber(FishConfig.MinCycleInterval) or 0.14, 0) + FishState.CurrentBackoff
        if elapsedSinceAttempt < minGap then
            safeWait(minGap - elapsedSinceAttempt, false)
        end
    end

    local cycleStart = os.clock()
    FishState.LastAttemptClock = cycleStart
    FishState.CyclesAttempted += 1

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        FishState.LastStatus = "NoHRP"
        recordCycleOutcome(false)
        fishUpdateMetrics(false, os.clock() - cycleStart)
        safeWait(0.25, true)
        return
    end

    if not ensureRodEquipped() then
        FishState.LastStatus = "NoRod"
        recordCycleOutcome(false)
        fishUpdateMetrics(false, os.clock() - cycleStart)
        safeWait(0.3, true)
        return
    end

    FishState.IsFishing = true
    FishState.MinigameActive = false
    local caughtBefore = FishState.CaughtSignal

    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    end

    if FishRemotes.Charge then
        safeInvoke(FishRemotes.Charge)
    end

    local targetY = getTargetWaterY()
    local castOk = false
    if FishRemotes.Cast then
        local okInvoke, res1, res2 = safeInvoke(
            FishRemotes.Cast,
            targetY,
            tonumber(FishConfig.Power) or 0.85,
            workspace:GetServerTimeNow()
        )
        if okInvoke then
            if typeof(res1) == "table" then
                castOk = res1.Success == true
                if not castOk and res1.Message and string.find(string.lower(tostring(res1.Message)), "space") and FishConfig.AutoSellWhenFull and FishRemotes.SellAll then
                    safeInvoke(FishRemotes.SellAll)
                end
            else
                castOk = res1 == true or res2 ~= nil
            end
        end
    end

    if not castOk then
        FishState.IsFishing = false
        FishState.LastStatus = "CastFail"
        recordCycleOutcome(false)
        fishUpdateMetrics(false, os.clock() - cycleStart)
        safeWait(math.max(tonumber(FishConfig.CycleDelay) or 0.08, 0.16), true)
        return
    end

    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    end

    if (tonumber(FishConfig.CastDelay) or 0) > 0 then
        safeWait(tonumber(FishConfig.CastDelay), true)
    end

    local startClock = os.clock()
    local timeout = 6
    local caughtInCycle = false
    while FishConfig.Enabled and FishState.IsFishing and (os.clock() - startClock) < timeout do
        if FishState.CaughtSignal > caughtBefore then
            caughtInCycle = true
            break
        end
        if FishConfig.NoVisualFishing then
            fishSuppressVisuals()
        end
        if FishRemotes.Complete then
            safeFire(FishRemotes.Complete)
        end
        safeWait(FishConfig.ReelInterval, true)
    end

    FishState.IsFishing = false
    FishState.MinigameActive = false

    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    end

    if caughtInCycle then
        FishState.CyclesCompleted += 1
        FishState.LastStatus = "Caught"
        recordCycleOutcome(true)
        fishUpdateMetrics(true, os.clock() - cycleStart)
    else
        FishState.LastStatus = "Timeout"
        recordCycleOutcome(false)
        fishUpdateMetrics(false, os.clock() - cycleStart)
    end
end

task.spawn(function()
    while true do
        if FishConfig.Enabled then
            local ok, err = pcall(runSingleFishCycle)
            if not ok then
                fishLog("Cycle error:", err)
                FishState.IsFishing = false
                FishState.LastStatus = "Error"
                recordCycleOutcome(false)
                safeWait(0.25, true)
            end
            safeWait((tonumber(FishConfig.CycleDelay) or 0.08) + FishState.CurrentBackoff, true)
        else
            if not FishConfig.NoVisualFishing then
                fishRestoreVisuals()
            end
            task.wait(0.2)
        end
    end
end)

_G.IKYY_FISHING_CONFIG = FishConfig
_G.IKYY_FISHING_STATE = FishState

-- ═══════════════════════════════════════════════════════════════════════
-- UI FISHING ENGINE ONLY (COMPACT DARK WHITE)
-- ═══════════════════════════════════════════════════════════════════════
if CoreDest:FindFirstChild("IkyyFishingEngineUI") then
    CoreDest:FindFirstChild("IkyyFishingEngineUI"):Destroy()
end

local UI = Instance.new("ScreenGui", CoreDest)
UI.Name = "IkyyFishingEngineUI"
UI.ResetOnSpawn = false
UI.DisplayOrder = 100
UI.IgnoreGuiInset = true

local COLORS = {
    shell = Color3.fromRGB(10, 10, 12),
    panel = Color3.fromRGB(18, 18, 22),
    panelSoft = Color3.fromRGB(28, 28, 34),
    panelRaised = Color3.fromRGB(40, 40, 48),
    line = Color3.fromRGB(220, 220, 228),
    text = Color3.fromRGB(255, 255, 255),
    muted = Color3.fromRGB(200, 200, 210),
    accent = Color3.fromRGB(255, 255, 255),
    accentInk = Color3.fromRGB(10, 10, 12)
}

local function addCorner(parent, radius)
    local corner = Instance.new("UICorner", parent)
    corner.CornerRadius = UDim.new(0, radius or 12)
    return corner
end

local function addStroke(parent, color, thickness, transparency)
    local stroke = Instance.new("UIStroke", parent)
    stroke.Color = color or COLORS.line
    stroke.Thickness = thickness or 1
    stroke.Transparency = transparency or 0
    return stroke
end

local function isPressInput(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function isMoveInput(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

local ToggleFrame = Instance.new("Frame", UI)
ToggleFrame.Name = "ToggleFrame"
ToggleFrame.Size = UDim2.new(0, 40, 0, 40)
ToggleFrame.Position = UDim2.new(0, 14, 0.5, -20)
ToggleFrame.BackgroundColor3 = COLORS.panel
ToggleFrame.BorderSizePixel = 0
ToggleFrame.Active = true
addCorner(ToggleFrame, 12)
addStroke(ToggleFrame, COLORS.line, 1.3, 0.15)

local ToggleBtn = Instance.new("TextButton", ToggleFrame)
ToggleBtn.Size = UDim2.new(1, 0, 1, 0)
ToggleBtn.BackgroundTransparency = 1
ToggleBtn.Text = "FISH"
ToggleBtn.TextColor3 = COLORS.text
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 8

local GUI_W, GUI_H = 316, 292
local Main = Instance.new("Frame", UI)
Main.Name = "MainFrame"
Main.Size = UDim2.new(0, GUI_W, 0, GUI_H)
Main.Position = UDim2.new(0.5, -GUI_W / 2, 0.5, -GUI_H / 2)
Main.BackgroundColor3 = COLORS.shell
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Visible = true
addCorner(Main, 16)
addStroke(Main, COLORS.line, 1.3, 0.15)

local tDrag, tStart, tPos, tMoved
ToggleFrame.InputBegan:Connect(function(input)
    if isPressInput(input) then
        tDrag = true; tMoved = false; tStart = input.Position; tPos = ToggleFrame.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if tDrag and isMoveInput(input) then
        local d = input.Position - tStart
        if d.Magnitude > 5 then tMoved = true end
        ToggleFrame.Position = UDim2.new(tPos.X.Scale, tPos.X.Offset + d.X, tPos.Y.Scale, tPos.Y.Offset + d.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if isPressInput(input) then tDrag = false end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    if tMoved then return end
    Main.Visible = not Main.Visible
end)

local TitleBar = Instance.new("Frame", Main)
TitleBar.Size = UDim2.new(1, 0, 0, 36)
TitleBar.BackgroundColor3 = COLORS.panel
TitleBar.BorderSizePixel = 0

local TitleLbl = Instance.new("TextLabel", TitleBar)
TitleLbl.Size = UDim2.new(1, -16, 1, 0)
TitleLbl.Position = UDim2.new(0, 10, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "IKYY FISHING ENGINE  •  FAST SAFE"
TitleLbl.TextColor3 = COLORS.text
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 9
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left

local mDrag, mStart, mPos
TitleBar.InputBegan:Connect(function(input)
    if isPressInput(input) then
        mDrag = true; mStart = input.Position; mPos = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if mDrag and isMoveInput(input) then
        local d = input.Position - mStart
        Main.Position = UDim2.new(mPos.X.Scale, mPos.X.Offset + d.X, mPos.Y.Scale, mPos.Y.Offset + d.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if isPressInput(input) then mDrag = false end
end)

local TelemetryCard = Instance.new("Frame", Main)
TelemetryCard.Size = UDim2.new(1, -16, 0, 40)
TelemetryCard.Position = UDim2.new(0, 8, 0, 42)
TelemetryCard.BackgroundColor3 = COLORS.panelSoft
TelemetryCard.BorderSizePixel = 0
addCorner(TelemetryCard, 9)
addStroke(TelemetryCard, COLORS.line, 1, 0.35)

local TelemetryLbl = Instance.new("TextLabel", TelemetryCard)
TelemetryLbl.Size = UDim2.new(1, -12, 1, -4)
TelemetryLbl.Position = UDim2.new(0, 6, 0, 2)
TelemetryLbl.BackgroundTransparency = 1
TelemetryLbl.Font = Enum.Font.Code
TelemetryLbl.Text = "CPS: 0.0 | Avg: 0.00 ms\nCaught: 0 | Status: Ready"
TelemetryLbl.TextColor3 = COLORS.text
TelemetryLbl.TextSize = 8
TelemetryLbl.TextXAlignment = Enum.TextXAlignment.Left

local function makeDelayRow(yPos: number, labelStr: string, cfgKey: string)
    local row = Instance.new("Frame", Main)
    row.Size = UDim2.new(1, -16, 0, 24)
    row.Position = UDim2.new(0, 8, 0, yPos)
    row.BackgroundColor3 = COLORS.panelSoft
    row.BorderSizePixel = 0
    addCorner(row, 8)
    addStroke(row, COLORS.line, 1, 0.35)

    local lbl = Instance.new("TextLabel", row)
    lbl.Size = UDim2.new(0.54, -6, 1, 0)
    lbl.Position = UDim2.new(0, 8, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.Text = labelStr
    lbl.TextColor3 = COLORS.muted
    lbl.TextSize = 8
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local box = Instance.new("TextBox", row)
    box.Size = UDim2.new(0.44, -6, 1, -6)
    box.Position = UDim2.new(0.55, 0, 0, 3)
    box.BackgroundColor3 = COLORS.panelRaised
    box.BorderSizePixel = 0
    box.ClearTextOnFocus = false
    box.Font = Enum.Font.Code
    box.Text = tostring(FishConfig[cfgKey] or 0)
    box.TextColor3 = COLORS.text
    box.TextSize = 8
    addCorner(box, 6)

    box.FocusLost:Connect(function()
        local num = tonumber((string.gsub(box.Text, ",", ".")))
        if num and num >= 0 and num == num and num ~= math.huge then
            FishConfig[cfgKey] = num
            box.Text = tostring(num)
        else
            box.Text = tostring(FishConfig[cfgKey] or 0)
        end
    end)

    return box
end

local boxCast = makeDelayRow(88, "CastDelay (s)", "CastDelay")
local boxReel = makeDelayRow(116, "ReelInterval (s)", "ReelInterval")
local boxCycle = makeDelayRow(144, "CycleDelay (s)", "CycleDelay")

local SafeBtn = Instance.new("TextButton", Main)
SafeBtn.Size = UDim2.new(0.5, -11, 0, 26)
SafeBtn.Position = UDim2.new(0, 8, 0, 174)
SafeBtn.BorderSizePixel = 0
SafeBtn.Font = Enum.Font.GothamBold
SafeBtn.TextSize = 8
addCorner(SafeBtn, 8)
addStroke(SafeBtn, COLORS.line, 1, 0.3)

local RodBypassBtn = Instance.new("TextButton", Main)
RodBypassBtn.Size = UDim2.new(0.5, -11, 0, 26)
RodBypassBtn.Position = UDim2.new(0.5, 3, 0, 174)
RodBypassBtn.BorderSizePixel = 0
RodBypassBtn.Font = Enum.Font.GothamBold
RodBypassBtn.TextSize = 8
addCorner(RodBypassBtn, 8)
addStroke(RodBypassBtn, COLORS.line, 1, 0.3)

local NoVisualBtn = Instance.new("TextButton", Main)
NoVisualBtn.Size = UDim2.new(1, -16, 0, 26)
NoVisualBtn.Position = UDim2.new(0, 8, 0, 205)
NoVisualBtn.BorderSizePixel = 0
NoVisualBtn.Font = Enum.Font.GothamBold
NoVisualBtn.TextSize = 8
addCorner(NoVisualBtn, 8)
addStroke(NoVisualBtn, COLORS.line, 1, 0.3)

local ToggleFishBtn = Instance.new("TextButton", Main)
ToggleFishBtn.Size = UDim2.new(1, -16, 0, 34)
ToggleFishBtn.Position = UDim2.new(0, 8, 0, 238)
ToggleFishBtn.BorderSizePixel = 0
ToggleFishBtn.Font = Enum.Font.GothamBold
ToggleFishBtn.TextSize = 9
addCorner(ToggleFishBtn, 10)

local function refreshButtons()
    SafeBtn.Text = FishConfig.SafeMode and "ANTI-SPAM: ON" or "ANTI-SPAM: OFF"
    SafeBtn.BackgroundColor3 = FishConfig.SafeMode and COLORS.panelRaised or COLORS.panelSoft
    SafeBtn.TextColor3 = FishConfig.SafeMode and COLORS.text or COLORS.muted

    RodBypassBtn.Text = FishConfig.SkipRodCheck and "SKIP ROD: ON" or "SKIP ROD: OFF"
    RodBypassBtn.BackgroundColor3 = FishConfig.SkipRodCheck and COLORS.panelRaised or COLORS.panelSoft
    RodBypassBtn.TextColor3 = FishConfig.SkipRodCheck and COLORS.text or COLORS.muted

    NoVisualBtn.Text = FishConfig.NoVisualFishing and "NO VISUAL: ON (Sembunyi Efek)" or "NO VISUAL: OFF (Tampil Efek)"
    NoVisualBtn.BackgroundColor3 = FishConfig.NoVisualFishing and COLORS.panelRaised or COLORS.panelSoft
    NoVisualBtn.TextColor3 = FishConfig.NoVisualFishing and COLORS.text or COLORS.muted

    if FishConfig.Enabled then
        ToggleFishBtn.Text = "AUTO FISH: RUNNING (KLIK UNTUK STOP)"
        ToggleFishBtn.BackgroundColor3 = COLORS.accent
        ToggleFishBtn.TextColor3 = COLORS.accentInk
    else
        ToggleFishBtn.Text = "AUTO FISH: OFF (KLIK UNTUK START)"
        ToggleFishBtn.BackgroundColor3 = COLORS.panelRaised
        ToggleFishBtn.TextColor3 = COLORS.text
    end
end

SafeBtn.MouseButton1Click:Connect(function()
    FishConfig.SafeMode = not FishConfig.SafeMode
    refreshButtons()
end)

RodBypassBtn.MouseButton1Click:Connect(function()
    FishConfig.SkipRodCheck = not FishConfig.SkipRodCheck
    refreshButtons()
end)

NoVisualBtn.MouseButton1Click:Connect(function()
    FishConfig.NoVisualFishing = not FishConfig.NoVisualFishing
    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    else
        fishRestoreVisuals()
    end
    refreshButtons()
end)

ToggleFishBtn.MouseButton1Click:Connect(function()
    FishConfig.Enabled = not FishConfig.Enabled
    if FishConfig.Enabled and FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    elseif not FishConfig.Enabled then
        FishState.IsFishing = false
        FishState.MinigameActive = false
    end
    refreshButtons()
end)

refreshButtons()

RunService.Heartbeat:Connect(function()
    if not UI.Parent or not Main.Visible then return end
    TelemetryLbl.Text = string.format(
        "CPS: %.1f | Avg: %.2f ms\nCaught: %d | Status: %s",
        FishState.CyclesPerSecond,
        FishState.AvgCycleMs,
        FishState.CaughtSignal,
        FishState.LastStatus
    )
    if not boxCast:IsFocused() then boxCast.Text = tostring(FishConfig.CastDelay or 0) end
    if not boxReel:IsFocused() then boxReel.Text = tostring(FishConfig.ReelInterval or 0) end
    if not boxCycle:IsFocused() then boxCycle.Text = tostring(FishConfig.CycleDelay or 0) end
end)

print("IKYY FISHING ENGINE loaded (Fast Safe | Anti-Spam Guard + Scanner active)")
