--[[
    IKYY FISHING ENGINE (FISHING SYSTEM FLOW + FAST SPEED + ANTI VISUAL + SPAM TOGGLE)
    - Tanpa hook & tanpa remote scanner
    - Mengikuti alur FishingConfig, PowerBarSystem, MinigameSystem & Cutscene/Visual sebelumnya
    - Mendukung Fast Speed + Safe Mode (Anti-Spam / Rate Limit / Backoff) + Spam ON/OFF
]]

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local CoreDest = pcall(function() return CoreGui.Name end) and CoreGui or LocalPlayer:WaitForChild("PlayerGui")

local FishingSystemFolder = ReplicatedStorage:FindFirstChild("FishingSystem")
local FishingConfigMod = nil
if FishingSystemFolder and FishingSystemFolder:FindFirstChild("FishingConfig") then
    local okCfg, cfgData = pcall(require, FishingSystemFolder:FindFirstChild("FishingConfig"))
    if okCfg and type(cfgData) == "table" then
        FishingConfigMod = cfgData
    end
end

-- ═══════════════════════════════════════════════════════════════════════
-- KONFIGURASI FISHING ENGINE
-- ═══════════════════════════════════════════════════════════════════════
local FishConfig = {
    Enabled = false,
    SpamEnabled = false,
    SpamBurstPerTick = 4,

    FastSpeedMode = false,
    FastMinCycleInterval = 0.025,
    FastMaxRemoteCallsPerSec = 50,
    FastCycleTimeout = 2.2,

    SafeMode = true,
    SafeJitter = 0.03,
    MinCycleInterval = 0.14,
    MaxRemoteCallsPerSec = 22,
    BackoffStep = 0.15,
    MaxBackoff = 1.2,

    SkipRodCheck = false,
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
    IsFishing = false,
    CaughtSignal = 0,
    SpamSent = 0,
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
local visualWatcherConnections: { RBXScriptConnection } = {}

local function fishLog(...)
    if FishConfig.VerboseLog then
        print("[IkyyFish]", ...)
    end
end

local function isFastActive(): boolean
    return FishConfig.FastSpeedMode == true
end

local function safeWait(baseDelay: number, useJitter: boolean?)
    local d = math.max(tonumber(baseDelay) or 0, 0)
    if isFastActive() then
        d = math.min(d, 0.02)
    elseif useJitter and FishConfig.SafeMode then
        local jitter = math.max(tonumber(FishConfig.SafeJitter) or 0, 0)
        if jitter > 0 then
            d += math.random() * jitter
        end
    end

    if d > 0.004 then
        task.wait(d)
    else
        RunService.Heartbeat:Wait()
    end
end

local function waitRemoteSlot()
    if not FishConfig.SafeMode and not isFastActive() then return end
    local maxCps = isFastActive()
        and math.max(tonumber(FishConfig.FastMaxRemoteCallsPerSec) or 50, 1)
        or math.max(tonumber(FishConfig.MaxRemoteCallsPerSec) or 22, 1)

    while FishConfig.Enabled or FishConfig.SpamEnabled do
        local now = os.clock()
        local cutoff = now - 1.0
        while #remoteCallTimestamps > 0 and remoteCallTimestamps[1] < cutoff do
            table.remove(remoteCallTimestamps, 1)
        end
        if #remoteCallTimestamps < maxCps then
            table.insert(remoteCallTimestamps, now)
            return
        end
        local waitNeeded = math.max((remoteCallTimestamps[1] + 1.0) - now, 0.004)
        task.wait(math.min(waitNeeded, 0.04))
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
            if isFastActive() then
                step *= 0.35
            end
            local cap = math.max(tonumber(FishConfig.MaxBackoff) or 1.2, step)
            FishState.CurrentBackoff = math.min(FishState.ConsecutiveFailures * step, cap)
        else
            FishState.CurrentBackoff = 0
        end
    end
end

-- ═══════════════════════════════════════════════════════════════════════
-- REFERENSI REMOTE LANGSUNG DARI FISHING SYSTEM (TANPA SCANNER)
-- ═══════════════════════════════════════════════════════════════════════
local function findDirectRemote(name: string, className: string)
    if not FishingSystemFolder then return nil end
    local found = FishingSystemFolder:FindFirstChild(name, true)
    if found and found:IsA(className) then
        return found
    end
    return nil
end

local FishRemotes = {
    Charge = findDirectRemote("ChargeFishingRod", "RemoteFunction") or findDirectRemote("ChargeRod", "RemoteFunction"),
    Cast = findDirectRemote("RequestFishingMinigameStarted", "RemoteFunction") or findDirectRemote("CastRod", "RemoteFunction"),
    Complete = findDirectRemote("CatchFishCompleted", "RemoteEvent") or findDirectRemote("FishingCompleted", "RemoteEvent"),
    Caught = findDirectRemote("FishCaught", "RemoteEvent"),
    Changed = findDirectRemote("FishingMinigameChanged", "RemoteEvent"),
    Stopped = findDirectRemote("FishingStopped", "RemoteEvent"),
    SellAll = findDirectRemote("SellAllItems", "RemoteFunction") or findDirectRemote("SellAll", "RemoteFunction")
}

if FishRemotes.Changed then
    FishRemotes.Changed.OnClientEvent:Connect(function(status)
        FishState.MinigameActive = (status ~= "Stop")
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
        if FishConfig.NoVisualFishing then
            fishSuppressVisuals()
        end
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
    end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- ANTI VISUAL (CELESTIAL / FROST / FISHING GUI & PROPS)
-- ═══════════════════════════════════════════════════════════════════════
local SYSTEM_VISUAL_NAMES = {
    CelestialCatchCutsceneGui = true,
    RareFishEffectGui = true,
    FishingGui = true,
    CelestialWaterFx = true,
    CelestialPillar = true,
    CelestialPillarHalo = true,
    CelestialCatchCutsceneModel = true,
    KepalaAura = true,
    BurungAura = true,
    Kristal = true,
    BatuObsidian = true,
    BasicHook = true,
    Bobber = true
}

local function isTargetFishingVisual(inst: Instance): boolean
    if not inst or inst.Name == "IkyyFishingEngineUI" then
        return false
    end
    if SYSTEM_VISUAL_NAMES[inst.Name] then
        return true
    end
    local n = string.lower(inst.Name)
    return string.find(n, "bobber", 1, true) ~= nil
        or string.find(n, "hook", 1, true) ~= nil
        or string.find(n, "celestial", 1, true) ~= nil
        or string.find(n, "frost", 1, true) ~= nil
        or string.find(n, "aura", 1, true) ~= nil
        or string.find(n, "fishing", 1, true) ~= nil
end

local function fishRememberAndHide(inst: Instance)
    if not inst or not inst.Parent or hiddenFishVisuals[inst] then
        return
    end
    if inst.Name == "IkyyFishingEngineUI" then
        return
    end

    local rec = { Parent = inst.Parent }
    if inst:IsA("ParticleEmitter")
        or inst:IsA("Trail")
        or inst:IsA("Beam")
        or inst:IsA("Fire")
        or inst:IsA("Smoke")
        or inst:IsA("Sparkles")
        or inst:IsA("Highlight")
        or inst:IsA("ScreenGui")
        or inst:IsA("BillboardGui") then
        rec.Enabled = inst.Enabled
        inst.Enabled = false
    elseif inst:IsA("BasePart") or inst:IsA("Decal") then
        rec.Transparency = inst.Transparency
        inst.Transparency = 1
    end

    if not inst:IsA("ScreenGui") and isTargetFishingVisual(inst) then
        pcall(function()
            inst.Parent = nil
        end)
    end

    hiddenFishVisuals[inst] = rec
end

local function fishRestoreVisuals()
    for inst, rec in pairs(hiddenFishVisuals) do
        pcall(function()
            if rec.Enabled ~= nil and (
                inst:IsA("ParticleEmitter")
                or inst:IsA("Trail")
                or inst:IsA("Beam")
                or inst:IsA("Fire")
                or inst:IsA("Smoke")
                or inst:IsA("Sparkles")
                or inst:IsA("Highlight")
                or inst:IsA("ScreenGui")
                or inst:IsA("BillboardGui")
            ) then
                inst.Enabled = rec.Enabled
            end
            if rec.Transparency ~= nil and (inst:IsA("BasePart") or inst:IsA("Decal")) then
                inst.Transparency = rec.Transparency
            end
            if rec.Parent and rec.Parent.Parent and inst.Parent == nil then
                inst.Parent = rec.Parent
            end
        end)
        hiddenFishVisuals[inst] = nil
    end
end

local function clearVisualWatchers()
    for _, conn in ipairs(visualWatcherConnections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(visualWatcherConnections)
end

local function ensureVisualWatchers()
    if #visualWatcherConnections > 0 then return end

    table.insert(visualWatcherConnections, workspace.DescendantAdded:Connect(function(desc)
        if not FishConfig.NoVisualFishing then return end
        if isTargetFishingVisual(desc)
            or desc:IsA("ParticleEmitter")
            or desc:IsA("Trail")
            or desc:IsA("Beam")
            or desc:IsA("Highlight") then
            pcall(fishRememberAndHide, desc)
        end
    end))

    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then
        table.insert(visualWatcherConnections, pg.ChildAdded:Connect(function(child)
            if FishConfig.NoVisualFishing and FishConfig.HideFishingGui and child:IsA("ScreenGui") then
                if isTargetFishingVisual(child) then
                    pcall(fishRememberAndHide, child)
                end
            end
        end))
    end
end

function fishSuppressVisuals()
    if not FishConfig.NoVisualFishing then
        clearVisualWatchers()
        fishRestoreVisuals()
        return
    end

    ensureVisualWatchers()

    local char = LocalPlayer.Character
    if char then
        for _, desc in ipairs(char:GetDescendants()) do
            if desc:IsA("ParticleEmitter")
                or desc:IsA("Trail")
                or desc:IsA("Beam")
                or desc:IsA("Highlight")
                or isTargetFishingVisual(desc) then
                pcall(fishRememberAndHide, desc)
            end
        end
    end

    for _, obj in ipairs(workspace:GetChildren()) do
        if isTargetFishingVisual(obj) then
            for _, desc in ipairs(obj:GetDescendants()) do
                if desc:IsA("BasePart")
                    or desc:IsA("ParticleEmitter")
                    or desc:IsA("Trail")
                    or desc:IsA("Beam")
                    or desc:IsA("Highlight")
                    or desc:IsA("BillboardGui") then
                    pcall(fishRememberAndHide, desc)
                end
            end
            if obj:IsA("BasePart") or obj:IsA("Model") then
                pcall(fishRememberAndHide, obj)
            end
        end
    end

    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if FishConfig.HideFishingGui and pg then
        for _, gui in ipairs(pg:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Name ~= "IkyyFishingEngineUI" and gui.Enabled and isTargetFishingVisual(gui) then
                pcall(fishRememberAndHide, gui)
            end
        end
    end
end

-- ═══════════════════════════════════════════════════════════════════════
-- TELEMETRI CPS & ALUR FISHING SYSTEM (CHARGE -> CAST -> REEL/COMPLETE)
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
            "[IkyyFish-Perf] Mode=%s | Spam=%s | CPS: %.1f | Avg: %.2f ms | Done: %d/%d (%.1f%%) | Caught: %d | SpamSent: %d | Status: %s",
            isFastActive() and "FAST" or "SAFE",
            FishConfig.SpamEnabled and "ON" or "OFF",
            FishState.CyclesPerSecond,
            FishState.AvgCycleMs,
            FishState.CyclesCompleted,
            FishState.CyclesAttempted,
            rate,
            FishState.CaughtSignal,
            FishState.SpamSent,
            FishState.LastStatus
        ))
    end
end

local function isRodTool(item: Instance): boolean
    if not item or not item:IsA("Tool") then return false end
    if FishingConfigMod and FishingConfigMod.RodConfig and FishingConfigMod.RodConfig[item.Name] then
        return true
    end
    local n = string.lower(item.Name)
    return string.find(n, "rod", 1, true) ~= nil
        or string.find(n, "scythe", 1, true) ~= nil
        or string.find(n, "trident", 1, true) ~= nil
        or string.find(n, "sword", 1, true) ~= nil
end

local function getEquippedRod()
    if FishConfig.SkipRodCheck then return nil end
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, item in ipairs(char:GetChildren()) do
        if isRodTool(item) then
            return item
        end
    end
    return nil
end

local function ensureRodEquipped(): boolean
    if FishConfig.SkipRodCheck then return true end
    if getEquippedRod() ~= nil then return true end
    if not FishConfig.AutoEquipRod then return false end

    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (backpack and hum) then return false end

    for _, item in ipairs(backpack:GetChildren()) do
        if isRodTool(item) then
            pcall(function() hum:EquipTool(item) end)
            safeWait(isFastActive() and 0.015 or 0.1, true)
            if getEquippedRod() ~= nil then
                return true
            end
        end
    end
    return false
end

local function getRequiredTapsForRod(rodTool: Instance?): number
    local fallback = 4
    if not FishingConfigMod or type(FishingConfigMod.GetRequiredTaps) ~= "function" then
        return fallback
    end
    local rodName = (rodTool and rodTool.Name) or "Basic Rod"
    local ok, req = pcall(FishingConfigMod.GetRequiredTaps, rodName, false)
    if ok and type(req) == "number" and req > 0 then
        return math.clamp(math.floor(req), 1, 25)
    end
    return fallback
end

local function getNormalizedPower(): number
    local pwr = tonumber(FishConfig.Power) or 0.85
    if pwr > 1 then
        pwr = pwr / 100
    end
    return math.clamp(pwr, 0.05, 1.0)
end

local function getTargetWaterY(power: number): number
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return 0 end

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

-- Alur memancing sesuai FishingConfig / PowerBarSystem / MinigameSystem
local function runSingleFishCycle()
    local fast = isFastActive()
    local now = os.clock()

    if FishConfig.SafeMode or fast then
        local elapsedSinceAttempt = now - FishState.LastAttemptClock
        local baseMin = fast
            and (tonumber(FishConfig.FastMinCycleInterval) or 0.025)
            or (tonumber(FishConfig.MinCycleInterval) or 0.14)
        local minGap = math.max(baseMin, 0) + FishState.CurrentBackoff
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
        safeWait(fast and 0.04 or 0.25, true)
        return
    end

    if not ensureRodEquipped() then
        FishState.LastStatus = "NoRod"
        recordCycleOutcome(false)
        fishUpdateMetrics(false, os.clock() - cycleStart)
        safeWait(fast and 0.05 or 0.3, true)
        return
    end

    local equippedRod = getEquippedRod()
    local reqTaps = getRequiredTapsForRod(equippedRod)
    local power = getNormalizedPower()

    FishState.IsFishing = true
    FishState.MinigameActive = false
    local caughtBefore = FishState.CaughtSignal

    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    end

    -- Tahap 1: Charge rod (PowerBarSystem flow)
    if FishRemotes.Charge then
        if fast then
            task.spawn(function() safeInvoke(FishRemotes.Charge, power) end)
        else
            safeInvoke(FishRemotes.Charge, power)
        end
    end

    -- Tahap 2: Cast & start minigame (FishingSystem Cast flow)
    local targetY = getTargetWaterY(power)
    local castOk = false
    if FishRemotes.Cast then
        local okInvoke, res1, res2 = safeInvoke(
            FishRemotes.Cast,
            targetY,
            power,
            workspace:GetServerTimeNow()
        )
        if okInvoke then
            if typeof(res1) == "table" then
                castOk = res1.Success == true
                if not castOk and res1.Message and string.find(string.lower(tostring(res1.Message)), "full") and FishConfig.AutoSellWhenFull and FishRemotes.SellAll then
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
        safeWait(fast and 0.025 or math.max(tonumber(FishConfig.CycleDelay) or 0.08, 0.16), true)
        return
    end

    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    end

    local castDelay = tonumber(FishConfig.CastDelay) or 0
    if castDelay > 0 then
        safeWait(fast and math.min(castDelay, 0.015) or castDelay, true)
    end

    -- Tahap 3: Minigame pull/tap loop -> CatchFishCompleted
    local startClock = os.clock()
    local timeout = fast and math.max(tonumber(FishConfig.FastCycleTimeout) or 2.2, 0.4) or 6
    local reelWait = fast and math.min(tonumber(FishConfig.ReelInterval) or 0.01, 0.015) or (tonumber(FishConfig.ReelInterval) or 0.04)
    local tapsToSend = fast and math.max(1, math.ceil(reqTaps / 2)) or reqTaps
    local caughtInCycle = false

    while FishConfig.Enabled and FishState.IsFishing and (os.clock() - startClock) < timeout do
        if FishState.CaughtSignal > caughtBefore then
            caughtInCycle = true
            break
        end

        if FishRemotes.Complete then
            for _ = 1, tapsToSend do
                if not FishConfig.Enabled or FishState.CaughtSignal > caughtBefore then
                    break
                end
                safeFire(FishRemotes.Complete)
                if fast then
                    safeFire(FishRemotes.Complete)
                end
            end
        end

        safeWait(reelWait, true)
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

-- Loop utama Auto Fish
task.spawn(function()
    while true do
        if FishConfig.Enabled then
            local ok, err = pcall(runSingleFishCycle)
            if not ok then
                fishLog("Cycle error:", err)
                FishState.IsFishing = false
                FishState.LastStatus = "Error"
                recordCycleOutcome(false)
                safeWait(isFastActive() and 0.04 or 0.25, true)
            end
            local delayAfter = (tonumber(FishConfig.CycleDelay) or 0.08) + FishState.CurrentBackoff
            safeWait(isFastActive() and math.min(delayAfter, 0.025) or delayAfter, true)
        else
            if not FishConfig.NoVisualFishing then
                fishRestoreVisuals()
            end
            task.wait(0.2)
        end
    end
end)

-- Loop Spam ON/OFF terpisah
task.spawn(function()
    while true do
        if FishConfig.SpamEnabled then
            local burst = math.clamp(math.floor(tonumber(FishConfig.SpamBurstPerTick) or 4), 1, 15)
            local power = getNormalizedPower()
            local targetY = getTargetWaterY(power)

            for _ = 1, burst do
                if not FishConfig.SpamEnabled then break end
                if FishRemotes.Complete then
                    safeFire(FishRemotes.Complete)
                    FishState.SpamSent += 1
                end
                if FishRemotes.Cast then
                    task.spawn(function()
                        safeInvoke(FishRemotes.Cast, targetY, power, workspace:GetServerTimeNow())
                        FishState.SpamSent += 1
                    end)
                end
            end

            task.wait(isFastActive() and 0.01 or 0.03)
        else
            task.wait(0.15)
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

local GUI_W, GUI_H = 316, 352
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
TitleLbl.Text = "IKYY FISHING ENGINE  •  SYSTEM FLOW + FAST"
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
NoVisualBtn.Size = UDim2.new(0.5, -11, 0, 26)
NoVisualBtn.Position = UDim2.new(0, 8, 0, 205)
NoVisualBtn.BorderSizePixel = 0
NoVisualBtn.Font = Enum.Font.GothamBold
NoVisualBtn.TextSize = 8
addCorner(NoVisualBtn, 8)
addStroke(NoVisualBtn, COLORS.line, 1, 0.3)

local SpamToggleBtn = Instance.new("TextButton", Main)
SpamToggleBtn.Size = UDim2.new(0.5, -11, 0, 26)
SpamToggleBtn.Position = UDim2.new(0.5, 3, 0, 205)
SpamToggleBtn.BorderSizePixel = 0
SpamToggleBtn.Font = Enum.Font.GothamBold
SpamToggleBtn.TextSize = 8
addCorner(SpamToggleBtn, 8)
addStroke(SpamToggleBtn, COLORS.line, 1, 0.3)

local FastSpeedBtn = Instance.new("TextButton", Main)
FastSpeedBtn.Size = UDim2.new(1, -16, 0, 26)
FastSpeedBtn.Position = UDim2.new(0, 8, 0, 236)
FastSpeedBtn.BorderSizePixel = 0
FastSpeedBtn.Font = Enum.Font.GothamBold
FastSpeedBtn.TextSize = 8
addCorner(FastSpeedBtn, 8)
addStroke(FastSpeedBtn, COLORS.line, 1, 0.3)

local ToggleFishBtn = Instance.new("TextButton", Main)
ToggleFishBtn.Size = UDim2.new(1, -16, 0, 34)
ToggleFishBtn.Position = UDim2.new(0, 8, 0, 270)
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

    NoVisualBtn.Text = FishConfig.NoVisualFishing and "ANTI VISUAL: ON" or "ANTI VISUAL: OFF"
    NoVisualBtn.BackgroundColor3 = FishConfig.NoVisualFishing and COLORS.panelRaised or COLORS.panelSoft
    NoVisualBtn.TextColor3 = FishConfig.NoVisualFishing and COLORS.text or COLORS.muted

    SpamToggleBtn.Text = FishConfig.SpamEnabled and "SPAM: ON" or "SPAM: OFF"
    SpamToggleBtn.BackgroundColor3 = FishConfig.SpamEnabled and COLORS.panelRaised or COLORS.panelSoft
    SpamToggleBtn.TextColor3 = FishConfig.SpamEnabled and COLORS.text or COLORS.muted

    FastSpeedBtn.Text = FishConfig.FastSpeedMode and "FAST SPEED: ON (Mode Cepat)" or "FAST SPEED: OFF (Mode Normal)"
    FastSpeedBtn.BackgroundColor3 = FishConfig.FastSpeedMode and COLORS.panelRaised or COLORS.panelSoft
    FastSpeedBtn.TextColor3 = FishConfig.FastSpeedMode and COLORS.text or COLORS.muted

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
        clearVisualWatchers()
        fishRestoreVisuals()
    end
    refreshButtons()
end)

SpamToggleBtn.MouseButton1Click:Connect(function()
    FishConfig.SpamEnabled = not FishConfig.SpamEnabled
    refreshButtons()
end)

FastSpeedBtn.MouseButton1Click:Connect(function()
    FishConfig.FastSpeedMode = not FishConfig.FastSpeedMode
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

if FishConfig.NoVisualFishing then
    fishSuppressVisuals()
end

refreshButtons()

RunService.Heartbeat:Connect(function()
    if not UI.Parent or not Main.Visible then return end
    TelemetryLbl.Text = string.format(
        "Mode: %s | Spam: %s (%d)\nCPS: %.1f | Avg: %.2f ms | Caught: %d",
        isFastActive() and "FAST" or "SAFE",
        FishConfig.SpamEnabled and "ON" or "OFF",
        FishState.SpamSent,
        FishState.CyclesPerSecond,
        FishState.AvgCycleMs,
        FishState.CaughtSignal
    )
    if not boxCast:IsFocused() then boxCast.Text = tostring(FishConfig.CastDelay or 0) end
    if not boxReel:IsFocused() then boxReel.Text = tostring(FishConfig.ReelInterval or 0) end
    if not boxCycle:IsFocused() then boxCycle.Text = tostring(FishConfig.CycleDelay or 0) end
end)

print("IKYY FISHING ENGINE loaded (FishingSystem Flow + Fast Speed + Anti Visual + Spam)")
