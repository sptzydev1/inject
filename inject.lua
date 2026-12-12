--[[
    ╔══════════════════════════════════════════════════════════════════════╗
    ║   IKYY PROJECT IMPORTER v4.13 - FISHING ENGINE + EXPLORER & TOOLBAR  ║
    ║   1. Search List File Internal  |  2. Fishing Loop + CPS + NoVisual  ║
    ║   3. Auto Shift Red->Blue + Vertical Icon/Label Slot + SL GUI Sync   ║
    ║   © IKYY PROJECT — All Rights Reserved                               ║
    ╚══════════════════════════════════════════════════════════════════════╝
]]

if not game:IsLoaded() then game.Loaded:Wait() end

-- ═══════════════════════════════════════════════════════════════════════
-- SERVICES & UTILITIES
-- ═══════════════════════════════════════════════════════════════════════
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local CoreDest = pcall(function() return CoreGui.Name end) and CoreGui or LocalPlayer:WaitForChild("PlayerGui")

_G.IKYY_RAW_SOURCES = _G.IKYY_RAW_SOURCES or {}
_G.IKYY_EXPORT_TARGETS = _G.IKYY_EXPORT_TARGETS or {}

local ICONS = {
    CHEVRON_RIGHT  = "https://img.icons8.com/material-rounded/50/FFFFFF/chevron-right.png",
    CHEVRON_LEFT   = "https://img.icons8.com/material-rounded/50/FFFFFF/chevron-left.png",
    CODE_SLOT      = "https://img.icons8.com/material-rounded/50/FFFFFF/code-file.png"
}

local ICON_FALLBACKS = {
    CHEVRON_RIGHT  = "rbxassetid://10709782525",
    CHEVRON_LEFT   = "rbxassetid://10709782230",
    CODE_SLOT      = "rbxassetid://10709810948"
}

local function isPressInput(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function isMoveInput(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

local function httpRequest(url, method, headers, data)
    method = method or "GET"
    headers = headers or {}
    headers["User-Agent"] = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15"

    local requestFuncs = {
        function() if syn and syn.request then local r = syn.request({Url = url, Method = method, Headers = headers, Body = data}); return r.Body, r.StatusCode end end,
        function() if request then local r = request({Url = url, Method = method, Headers = headers, Body = data}); return r.Body, r.StatusCode end end,
        function() if http_request then local r = http_request({Url = url, Method = method, Headers = headers, Body = data}); return r.Body, r.StatusCode end end,
        function() if fluxus and fluxus.request then local r = fluxus.request({Url = url, Method = method, Headers = headers, Body = data}); return r.Body, r.StatusCode end end,
        function() return game:HttpGet(url, true), 200 end
    }
    for _, fn in ipairs(requestFuncs) do
        local ok, body, status = pcall(fn)
        if ok and body and type(body) == "string" and #body > 0 then
            return body, status or 200
        end
    end
    return nil, nil
end

local ICON_CACHE = {}
local function getIcon(name)
    if ICON_CACHE[name] then return ICON_CACHE[name] end

    local url = ICONS[name]
    if not url then return "" end

    local assetLoader = getcustomasset or getsynasset
    if writefile and assetLoader then
        local body = select(1, httpRequest(url))
        if body then
            local filePath = "ikyy_project_icon_" .. string.lower(name) .. ".png"
            local wrote = pcall(writefile, filePath, body)
            if wrote then
                local ok, asset = pcall(assetLoader, filePath)
                if ok and asset and type(asset) == "string" and #asset > 0 then
                    ICON_CACHE[name] = asset
                    return asset
                end
            end
        end
    end

    local fallback = ICON_FALLBACKS[name] or ""
    ICON_CACHE[name] = fallback
    return fallback
end

-- ═══════════════════════════════════════════════════════════════════════
-- RBXM FILE PARSER (LZ4 + Zstd + Binary Format)
-- ═══════════════════════════════════════════════════════════════════════
local function Buffer(str, allowOverflows)
    local Stream = { Offset = 0, Source = str, Length = string.len(str), AllowOverflows = (allowOverflows == nil and true) or allowOverflows }
    function Stream:read(len, shift)
        len = len or 1; shift = (shift == nil and true) or shift
        local dat = string.sub(self.Source, self.Offset + 1, self.Offset + len)
        if shift then self:seek(len) end
        return dat
    end
    function Stream:seek(len) self.Offset = math.clamp(self.Offset + len, 0, self.Length) end
    function Stream:readNumber(fmt, shift)
        fmt = fmt or "I1"; local chunk = self:read(string.packsize(fmt), shift); return string.unpack(fmt, chunk)
    end
    function Stream:append(s) self.Source = self.Source .. s; self.Length = #self.Source end
    function Stream:toEnd() self.Offset = self.Length end
    return Stream
end

local function transformInt(x) return (x % 2 == 0) and (x / 2) or (-(x + 1) / 2) end
local function rbxF32(x) x = bit32.rrotate(x, 1); return string.unpack(">f", string.pack(">I4", x)) end

local basicTypes = {}
function basicTypes.String(buffer) return buffer:read(buffer:readNumber("<I4")) end
function basicTypes.Int32(buffer) return transformInt(buffer:readNumber(">I4")) end
function basicTypes.Int64(buffer) return transformInt(buffer:readNumber(">I8")) end
function basicTypes.Float32(buffer) return rbxF32(buffer:readNumber(">I4")) end
function basicTypes.Float64(buffer) return buffer:readNumber("<d") end

function basicTypes.InterleaveArrayWithSize(buffer, count, sizeof)
    if count < 0 then return Buffer("", false) end
    local stream = buffer:read(count * sizeof); local out = table.create(count)
    for i = 1, count do
        local chunk = table.create(sizeof)
        for s = 0, sizeof - 1 do
            local bitPos = i + (count * s); chunk[s+1] = string.sub(stream, bitPos, bitPos)
        end
        out[i] = table.concat(chunk)
    end
    return Buffer(table.concat(out), false)
end

function basicTypes.Int32Array(buffer, count)
    if count < 1 then return {} end
    local o = table.create(count); local strings = basicTypes.InterleaveArrayWithSize(buffer, count, 4)
    for i = 1, count do o[i] = basicTypes.Int32(strings) end
    return o
end

function basicTypes.RbxF32Array(buffer, count)
    if count < 1 then return {} end
    local o = table.create(count); local strings = basicTypes.InterleaveArrayWithSize(buffer, count, 4)
    for i = 1, count do o[i] = basicTypes.Float32(strings) end
    return o
end

function basicTypes.RefArray(buffer, count)
    if count < 1 then return {} end
    local o = table.create(count); local refs = basicTypes.Int32Array(buffer, count); local last = 0
    for i = 1, count do local ref = last + refs[i]; o[i] = ref; last = ref end
    return o
end

local function lz4(lz4data)
    local inputStream = Buffer(lz4data)
    local compressedLen = string.unpack("<I4", inputStream:read(4))
    local decompressedLen = string.unpack("<I4", inputStream:read(4))
    local reserved = string.unpack("<I4", inputStream:read(4))
    if reserved ~= 0 then error("not lz4") end
    if compressedLen == 0 then return inputStream:read(decompressedLen) end
    local outputStream = Buffer("")
    repeat
        local token = string.byte(inputStream:read())
        local litLen = bit32.rshift(token, 4)
        local matLen = bit32.band(token, 15) + 4
        if litLen >= 15 then
            repeat local nextByte = string.byte(inputStream:read()); litLen = litLen + nextByte until nextByte ~= 0xFF
        end
        local literal = inputStream:read(litLen); outputStream:append(literal); outputStream:toEnd()
        if outputStream.Length < decompressedLen then
            local offset = string.unpack("<I2", inputStream:read(2))
            if matLen >= 19 then
                repeat local nextByte = string.byte(inputStream:read()); matLen = matLen + nextByte until nextByte ~= 0xFF
            end
            outputStream:seek(-offset)
            local pos = outputStream.Offset; local match = outputStream:read(matLen)
            local unreadBytes = outputStream.LastUnreadBytes or 0
            local extra
            if unreadBytes then
                repeat
                    outputStream.Offset = pos; extra = outputStream:read(unreadBytes)
                    unreadBytes = outputStream.LastUnreadBytes or 0; match = match .. extra
                until unreadBytes <= 0
            end
            outputStream:append(match); outputStream:toEnd()
        end
    until outputStream.Length >= decompressedLen
    return outputStream.Source
end

local function b64encode(str)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local out = {}
    for i = 1, #str, 3 do
        local b0, b1, b2 = string.byte(str, i, i+2)
        local b = bit32.lshift(b0, 16) + bit32.lshift(b1 or 0, 8) + (b2 or 0)
        table.insert(out, chars:sub(bit32.extract(b, 18, 6)+1, bit32.extract(b, 18, 6)+1))
        table.insert(out, chars:sub(bit32.extract(b, 12, 6)+1, bit32.extract(b, 12, 6)+1))
        table.insert(out, b1 and chars:sub(bit32.extract(b, 6, 6)+1, bit32.extract(b, 6, 6)+1) or "=")
        table.insert(out, b2 and chars:sub(bit32.band(b, 63)+1, bit32.band(b, 63)+1) or "=")
    end
    return table.concat(out)
end

local function zstd(stream)
    local zbase64 = b64encode(stream)
    local json = '{"m":null,"t":"buffer","zbase64":"' .. zbase64 .. '"}'
    local x = HttpService:JSONDecode(json)
    return buffer.tostring(x)
end

local function parseRBXMForSources(data)
    local sources = {}
    local rbxmBuffer = Buffer(data, false)
    if rbxmBuffer:read(8) ~= "<roblox!" or rbxmBuffer:read(6) ~= "\x89\xff\x0d\x0a\x1a\x0a" then return sources, "Invalid header" end
    if rbxmBuffer:read(2) ~= "\0\0" then return sources, "Invalid version" end
    local _classCount = rbxmBuffer:readNumber("<i4")
    local _instCount = rbxmBuffer:readNumber("<i4")
    local classRefs, virtualInstances, strings, chunkInfo = {}, {}, {}, {}
    local valid = {["END\0"]=true, ["INST"]=true, ["META"]=true, ["PRNT"]=true, ["PROP"]=true, ["SIGN"]=true, ["SSTR"]=true}
    for k in pairs(valid) do chunkInfo[k] = {} end
    if rbxmBuffer:read(8) ~= "\0\0\0\0\0\0\0\0" then return sources, "Invalid header" end

    local index, last_chunk = 0, nil
    repeat
        index = index + 1
        local chunk = {InternalID = index, Header = rbxmBuffer:read(4)}
        if not valid[chunk.Header] then return sources, "Invalid chunk" end
        local lz4Header = rbxmBuffer:read(16, false)
        local compressed = string.unpack("<I4", string.sub(lz4Header, 1, 4))
        local decompressed = string.unpack("<I4", string.sub(lz4Header, 5, 8))
        local _reserved = string.sub(lz4Header, 9, 12)
        local zstd_check = string.sub(lz4Header, 13, 16)
        local dataChunk
        if compressed == 0 then
            dataChunk = rbxmBuffer:read(decompressed + 12)
        else
            if zstd_check == "\x28\xB5\x2F\xFD" then rbxmBuffer:seek(12); dataChunk = zstd(rbxmBuffer:read(compressed))
            else dataChunk = lz4(rbxmBuffer:read(compressed + 12)) end
        end
        chunk.Data = Buffer(dataChunk, false); table.insert(chunkInfo[chunk.Header], chunk); last_chunk = chunk
    until last_chunk and last_chunk.Header == "END\0"

    for _, chunk in ipairs(chunkInfo["SSTR"] or {}) do
        local buffer = chunk.Data
        if buffer:readNumber("<I4") == 0 then
            for i = 1, buffer:readNumber("<I4") do buffer:read(16); strings[i] = basicTypes.String(buffer) end
        end
    end

    for _, chunk in ipairs(chunkInfo["INST"] or {}) do
        local buffer = chunk.Data
        local classID = buffer:readNumber("<I4"); local className = basicTypes.String(buffer)
        if buffer:read() == "\1" then return sources, "Contains services" end
        local count = buffer:readNumber("<I4"); local refs = basicTypes.RefArray(buffer, count)
        classRefs[classID] = { Name = className, Sizeof = count, Refs = refs }
        for _, ref in ipairs(refs) do virtualInstances[ref] = { ClassId = classID, ClassName = className, Ref = ref, Properties = {}, Children = {} } end
    end

    for _, chunk in ipairs(chunkInfo["PROP"] or {}) do
        local buffer = chunk.Data
        local classID = buffer:readNumber("<I4"); local classref = classRefs[classID]
        if not classref then return sources, "Missing classref" end
        local refs = classref.Refs; local sizeof = classref.Sizeof; local name = basicTypes.String(buffer)
        if string.byte(buffer:read(1, false)) == 0x1E then buffer:seek(1) end
        local typeID = string.byte(buffer:read()); local props = {}
        if typeID == 0x01 or typeID == 0x1D then
            for i = 1, sizeof do props[i] = basicTypes.String(buffer) end
        elseif typeID == 0x02 then
            for i = 1, sizeof do props[i] = buffer:read() ~= "\0" end
        elseif typeID == 0x03 then props = basicTypes.Int32Array(buffer, sizeof)
        elseif typeID == 0x04 then props = basicTypes.RbxF32Array(buffer, sizeof)
        elseif typeID == 0x05 then
            for i = 1, sizeof do props[i] = basicTypes.Float64(buffer) end
        else
            for i = 1, sizeof do
                if typeID == 0x13 then props = basicTypes.RefArray(buffer, sizeof); break else buffer:read(4) end
            end
        end
        if name == "Source" or name == "ContentText" then
            for i, v in ipairs(refs) do
                if virtualInstances[v] and props[i] then virtualInstances[v].Properties[name] = props[i] end
            end
        end
    end

    local function buildSourceMap(node, path)
        local src = node.Properties["Source"] or node.Properties["ContentText"]
        if src and type(src) == "string" and #src > 0 then sources[path] = src end
        for _, child in ipairs(node.Children or {}) do buildSourceMap(child, path .. "." .. child.ClassName .. ":" .. (child.Properties["Name"] or "unnamed")) end
    end

    for _, chunk in ipairs(chunkInfo["PRNT"] or {}) do
        local buffer = chunk.Data
        if buffer:read() ~= "\0" then return sources, "Invalid PRNT" end
        local count = buffer:readNumber("<I4")
        local child_refs = basicTypes.RefArray(buffer, count); local parent_refs = basicTypes.RefArray(buffer, count)
        for i = 1, count do
            local child = virtualInstances[child_refs[i]]; local parent = virtualInstances[parent_refs[i]]
            if child and parent then table.insert(parent.Children, child) end
        end
    end

    local roots = {}
    for _, inst in pairs(virtualInstances) do
        local hasParent = false
        for _, other in pairs(virtualInstances) do
            for _, child in ipairs(other.Children or {}) do if child.Ref == inst.Ref then hasParent = true; break end end
            if hasParent then break end
        end
        if not hasParent then table.insert(roots, inst) end
    end
    for _, root in ipairs(roots) do buildSourceMap(root, root.ClassName .. ":" .. (root.Properties["Name"] or "root")) end

    return sources, nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- STUDIO LITE LUA SOURCE CONTAINER UI INJECTOR & EXPORTER
-- ═══════════════════════════════════════════════════════════════════════
local slFolder = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")

local function attachExportMeta(container, fileInfo)
    if not container or not fileInfo then return end
    _G.IKYY_EXPORT_TARGETS[container] = {
        path = fileInfo.path,
        name = fileInfo.name,
        ftype = fileInfo.ftype
    }
end

local function getLatestContainerSource(scr)
    if not scr then return nil end

    local tb = scr:FindFirstChild("SL_CodeTextBox", true)
    if tb and type(tb.Text) == "string" and #tb.Text > 0 then
        if not tb.Text:match("^%-%- %[IKYY WARNING%] Source terlalu panjang") then
            return tb.Text:gsub("%z+$", "")
        end
    end

    local ro = scr:FindFirstChild("SL_1ReadOnly", true)
    if ro then
        local roText = ro.Text or ro.ContentText
        if type(roText) == "string" and #roText > 0 then
            return roText:gsub("%z+$", "")
        end
    end

    if _G.IKYY_RAW_SOURCES[scr] and #_G.IKYY_RAW_SOURCES[scr] > 0 then
        return _G.IKYY_RAW_SOURCES[scr]:gsub("%z+$", "")
    end

    local propSrc = nil
    pcall(function() propSrc = scr.Source end)
    if type(propSrc) == "string" and #propSrc > 0 then
        return propSrc:gsub("%z+$", "")
    end

    return nil
end

local function syncSourceToContainers(targetPath, content)
    local cleanContent = tostring(content or ""):gsub("%z+$", "")
    for inst, meta in pairs(_G.IKYY_EXPORT_TARGETS) do
        if typeof(inst) == "Instance" and inst.Parent and meta and meta.path == targetPath then
            _G.IKYY_RAW_SOURCES[inst] = cleanContent
            pcall(function() inst.Source = cleanContent end)
            local tb = inst:FindFirstChild("SL_CodeTextBox", true)
            if tb then tb.Text = cleanContent end
            local ro = inst:FindFirstChild("SL_1ReadOnly", true)
            if ro then
                pcall(function() ro.Text = cleanContent end)
                pcall(function() ro.ContentText = cleanContent end)
            end
        end
    end
end

local function syncStudioLiteFileName(scr, fileName)
    if not scr or not fileName or fileName == "" then return end
    pcall(function() scr.Name = fileName end)
    for _, desc in ipairs(scr:GetDescendants()) do
        if desc:IsA("TextLabel") or desc:IsA("TextButton") then
            local lname = string.lower(desc.Name)
            if lname:find("title", 1, true) or lname:find("name", 1, true) or lname:find("header", 1, true) or lname:find("file", 1, true) then
                pcall(function() desc.Text = fileName end)
            end
        end
    end
end

local function writeFileSafe(path, content)
    if not writefile then
        return false, "Executor tidak mendukung writefile"
    end
    if type(path) ~= "string" or path:gsub("%s+", "") == "" then
        return false, "Path file tujuan kosong"
    end
    local ok, err = pcall(writefile, path, content)
    if not ok then
        return false, tostring(err)
    end
    syncSourceToContainers(path, content)
    return true, "Tersimpan ke " .. path
end

local function collectExportableContainers()
    local items = {}
    local seen = {}

    local function tryAdd(inst)
        if not inst or seen[inst] then return end
        local hasSL = inst:FindFirstChild("SL_CodeTextBox", true) ~= nil or inst:FindFirstChild("SL_1ReadOnly", true) ~= nil
        local hasMeta = _G.IKYY_EXPORT_TARGETS[inst] ~= nil
        local hasRaw = _G.IKYY_RAW_SOURCES[inst] ~= nil
        if inst:IsA("LuaSourceContainer") and (hasSL or hasMeta or hasRaw) then
            seen[inst] = true
            local meta = _G.IKYY_EXPORT_TARGETS[inst]
            local defaultPath = (meta and meta.path) or ("Delta/Delta/Workspace/ikyy/exported_" .. inst.Name)
            table.insert(items, {
                container = inst,
                name = inst.Name,
                className = inst.ClassName,
                hasSL = hasSL,
                defaultPath = defaultPath,
                fullPath = inst:GetFullName()
            })
        end
    end

    for inst in pairs(_G.IKYY_EXPORT_TARGETS) do
        if typeof(inst) == "Instance" and inst.Parent then
            tryAdd(inst)
        end
    end

    for inst in pairs(_G.IKYY_RAW_SOURCES) do
        if typeof(inst) == "Instance" and inst.Parent then
            tryAdd(inst)
        end
    end

    for _, d in ipairs(workspace:GetDescendants()) do
        tryAdd(d)
    end

    return items
end

local SL_CACHE = {}
local function injectStudioLiteUI(scr, sourceMap, forceRefresh, displayFileName)
    if not scr:IsA("LuaSourceContainer") then return false end
    local targetLabelName = (displayFileName and #displayFileName > 0) and displayFileName or scr.Name
    syncStudioLiteFileName(scr, targetLabelName)

    local path = scr.ClassName .. ":" .. scr.Name
    local realSource = sourceMap and sourceMap[path]
    if not realSource or forceRefresh then
        local latest = getLatestContainerSource(scr)
        if latest and #latest > 0 then
            realSource = latest
        else
            pcall(function() realSource = scr.Source end)
        end
    end
    if realSource and #realSource > 0 then
        realSource = realSource:gsub("%z+$", "")
    else
        realSource = "-- [IKYY PROJECT] Source tidak ditemukan."
    end

    _G.IKYY_RAW_SOURCES[scr] = realSource
    pcall(function() scr.Source = realSource end)

    local UI_TEXT = realSource
    if #UI_TEXT > 150000 then
        UI_TEXT = "-- [IKYY WARNING] Source terlalu panjang.\n\n" .. string.sub(UI_TEXT, 1, 150000) .. "\n\n... [TERPOTONG]"
    end

    local existingTB = scr:FindFirstChild("SL_CodeTextBox", true)
    if existingTB then
        existingTB.Text = UI_TEXT
        local ro = scr:FindFirstChild("SL_1ReadOnly", true)
        if ro then
            pcall(function() ro.ContentText = UI_TEXT end)
            pcall(function() ro.Text = UI_TEXT end)
        end
        syncStudioLiteFileName(scr, targetLabelName)
        if not forceRefresh then
            return true
        end
    end

    if not serverFuncs then return existingTB ~= nil end
    local map = {
        Script = "InsertScriptScript",
        LocalScript = "InsertLocalScriptLocalScript",
        ModuleScript = "InsertModuleScriptModuleScript"
    }
    local assetName = map[scr.ClassName]
    if not assetName then return existingTB ~= nil end

    if not SL_CACHE[assetName] then
        pcall(function()
            serverFuncs:InvokeServer("LoadAssetToPlayerGui", assetName)
            local guiF = LocalPlayer:WaitForChild("PlayerGui"):WaitForChild(assetName, 3)
            if guiF then
                SL_CACHE[assetName] = {}
                for _, c in ipairs(guiF:GetChildren()) do table.insert(SL_CACHE[assetName], c:Clone()) end
                serverFuncs:InvokeServer("ClearAssetFromPlayerGui", assetName)
            end
        end)
    end
    if not SL_CACHE[assetName] then return existingTB ~= nil end

    local injected = false
    pcall(function()
        if not existingTB then
            for _, c in ipairs(SL_CACHE[assetName]) do c:Clone().Parent = scr end
        end
        local tb = scr:FindFirstChild("SL_CodeTextBox", true)
        if tb then
            tb.Text = UI_TEXT
            local ro = scr:FindFirstChild("SL_1ReadOnly", true)
            if ro then
                pcall(function() ro.ContentText = UI_TEXT end)
                pcall(function() ro.Text = UI_TEXT end)
            end
        end
        syncStudioLiteFileName(scr, targetLabelName)
        injected = true
    end)
    return injected
end

local function createContainerWithSource(containerClass, baseName, srcText)
    local validClasses = {
        Script = true,
        LocalScript = true,
        ModuleScript = true
    }
    local targetClass = validClasses[containerClass] and containerClass or "LocalScript"
    local container = Instance.new(targetClass)
    container.Name = baseName
    pcall(function() container.Source = srcText end)
    _G.IKYY_RAW_SOURCES[container] = srcText
    return container
end

local function normalizePath(p)
    p = tostring(p or ""):gsub("\\", "/")
    p = p:gsub("^%./", "")
    p = p:gsub("^/+", "")
    p = p:gsub("/+$", "")
    return p
end

local function safeReadFile(p)
    if not readfile then return nil end
    local clean = normalizePath(p)
    local baseName = tostring(p or ""):match("([^/\\]+)$") or tostring(p or "")
    local candidates = {
        p,
        clean,
        "/" .. clean,
        "Delta/Delta/Workspace/ikyy/" .. baseName,
        "Delta/Workspace/ikyy/" .. baseName,
        "ikyy/" .. baseName
    }
    local tried = {}
    for _, cand in ipairs(candidates) do
        if cand and #cand > 0 and not tried[cand] then
            tried[cand] = true
            local ok, d = pcall(readfile, cand)
            if ok and type(d) == "string" then
                return d
            end
        end
    end
    return nil
end

local function stripExtension(fileName)
    local base = fileName:match("^(.-)%.[^%.]+$")
    return (base and #base > 0) and base or fileName
end

-- ═══════════════════════════════════════════════════════════════════════
-- TOOLBAR SHIFT (RED CIRCLE -> BLUE CIRCLE) + VERTICAL SLOT ("icon / label")
-- ═══════════════════════════════════════════════════════════════════════
local ToolbarShiftState = {
    shiftedGuiObjs = {},
    slotContainer = nil,
    slotIcon = nil,
    slotLabel = nil
}

local function findRedToBlueShiftDelta()
    local redCandidates = {}
    local insertPartAnchor = nil
    local explorerLeftX = nil

    local rootsToCheck = {}
    if CoreDest then table.insert(rootsToCheck, CoreDest) end
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if pg and pg ~= CoreDest then table.insert(rootsToCheck, pg) end

    for _, root in ipairs(rootsToCheck) do
        local ok, desc = pcall(function() return root:GetDescendants() end)
        if ok and desc then
            for _, obj in ipairs(desc) do
                if typeof(obj) == "Instance" then
                    if obj.Name == "IkyyProjectImporterUI" or obj.Name == "IkyyExecutedToolbarSlot" then
                        continue
                    end
                    if obj:IsA("GuiObject") and obj.Visible then
                        local pos = obj.AbsolutePosition
                        local size = obj.AbsoluteSize
                        if size.X > 0 and size.Y > 0 and pos.Y >= 15 and pos.Y <= 125 then
                            local txt = ""
                            if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                                txt = string.lower(tostring(obj.Text or ""))
                            end
                            if txt:find("putar", 1, true) or txt:find("pindahkan", 1, true) or txt == "5" or txt == "1" then
                                table.insert(redCandidates, obj)
                            elseif txt:find("sisipan", 1, true) or txt:find("bagian", 1, true) then
                                insertPartAnchor = obj
                            elseif txt:find("penjelajah", 1, true) or txt:find("explorer", 1, true) then
                                if not explorerLeftX or pos.X < explorerLeftX then
                                    explorerLeftX = pos.X
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if #redCandidates > 0 then
        local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
        for _, g in ipairs(redCandidates) do
            local p, s = g.AbsolutePosition, g.AbsoluteSize
            minX = math.min(minX, p.X)
            maxX = math.max(maxX, p.X + s.X)
            minY = math.min(minY, p.Y)
            maxY = math.max(maxY, p.Y + s.Y)
        end
        local spanX = math.max(maxX - minX, 56)
        local shiftX = spanX + 14
        if explorerLeftX and (maxX + shiftX + 64) > explorerLeftX then
            shiftX = math.max(0, explorerLeftX - maxX - 68)
        end
        return {
            targets = redCandidates,
            shiftX = shiftX,
            slotX = minX,
            slotY = minY,
            slotW = spanX,
            slotH = math.max(maxY - minY, 44)
        }
    end

    if insertPartAnchor then
        local p, s = insertPartAnchor.AbsolutePosition, insertPartAnchor.AbsoluteSize
        local slotX = p.X + s.X + 8
        local shiftX = 76
        if explorerLeftX and (slotX + shiftX + 64) > explorerLeftX then
            shiftX = math.max(0, explorerLeftX - slotX - 68)
        end
        return {
            targets = {},
            shiftX = shiftX,
            slotX = slotX,
            slotY = p.Y,
            slotW = 64,
            slotH = math.max(s.Y, 44)
        }
    end

    return {
        targets = {},
        shiftX = 76,
        slotX = 435,
        slotY = 34,
        slotW = 64,
        slotH = 44
    }
end

local function ensureVerticalExecutedSlot(slotX, slotY, slotW, slotH, labelText)
    local slotGui = CoreDest:FindFirstChild("IkyyExecutedToolbarSlot")
    if not slotGui then
        slotGui = Instance.new("ScreenGui")
        slotGui.Name = "IkyyExecutedToolbarSlot"
        slotGui.ResetOnSpawn = false
        slotGui.DisplayOrder = 95
        slotGui.IgnoreGuiInset = true
        slotGui.Parent = CoreDest
    end

    if not ToolbarShiftState.slotContainer or not ToolbarShiftState.slotContainer.Parent then
        local holder = Instance.new("Frame")
        holder.Name = "ExecutedFeatureVerticalSlot"
        holder.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
        holder.BackgroundTransparency = 0.08
        holder.BorderSizePixel = 0
        holder.ClipsDescendants = true
        holder.Parent = slotGui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = holder

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(220, 220, 228)
        stroke.Thickness = 1
        stroke.Transparency = 0.35
        stroke.Parent = holder

        local iconImg = Instance.new("ImageLabel")
        iconImg.Name = "FeatureIcon"
        iconImg.Size = UDim2.new(0, 18, 0, 18)
        iconImg.Position = UDim2.new(0.5, -9, 0, 5)
        iconImg.BackgroundTransparency = 1
        iconImg.Image = getIcon("CODE_SLOT")
        iconImg.ImageColor3 = Color3.fromRGB(255, 255, 255)
        iconImg.Parent = holder

        local lbl = Instance.new("TextLabel")
        lbl.Name = "FeatureLabel"
        lbl.Size = UDim2.new(1, -4, 0, 18)
        lbl.Position = UDim2.new(0, 2, 0, 24)
        lbl.BackgroundTransparency = 1
        lbl.Text = "Sisipan Bagian"
        lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        lbl.Font = Enum.Font.GothamMedium
        lbl.TextSize = 8
        lbl.TextWrapped = true
        lbl.TextYAlignment = Enum.TextYAlignment.Top
        lbl.Parent = holder

        ToolbarShiftState.slotContainer = holder
        ToolbarShiftState.slotIcon = iconImg
        ToolbarShiftState.slotLabel = lbl
    end

    ToolbarShiftState.slotContainer.Position = UDim2.new(0, math.floor(slotX), 0, math.floor(slotY))
    ToolbarShiftState.slotContainer.Size = UDim2.new(0, math.floor(slotW), 0, math.floor(slotH))
    ToolbarShiftState.slotIcon.Image = getIcon("CODE_SLOT")
    ToolbarShiftState.slotLabel.Text = tostring(labelText or "Sisipan Bagian")
    ToolbarShiftState.slotContainer.Visible = true
end

local function applyRedToBlueShiftAndSlot(featureName)
    local info = findRedToBlueShiftDelta()
    for _, obj in ipairs(info.targets) do
        if typeof(obj) == "Instance" and obj.Parent and obj:IsA("GuiObject") then
            if not ToolbarShiftState.shiftedGuiObjs[obj] then
                ToolbarShiftState.shiftedGuiObjs[obj] = obj.Position
            end
            local basePos = ToolbarShiftState.shiftedGuiObjs[obj]
            obj.Position = UDim2.new(
                basePos.X.Scale,
                basePos.X.Offset + info.shiftX,
                basePos.Y.Scale,
                basePos.Y.Offset
            )
        end
    end

    local cleanFeature = tostring(featureName or ""):gsub("%s+", " ")
    if cleanFeature == "" then cleanFeature = "Sisipan Bagian" end
    ensureVerticalExecutedSlot(info.slotX, info.slotY, info.slotW, info.slotH, cleanFeature)
end

local function loadFileAsType(fileInfo, targetClass)
    local data = safeReadFile(fileInfo.path)
    if not data or #data == 0 then return false, "readfile gagal" end

    local sourceMap = {}
    local okSrc, sources = pcall(parseRBXMForSources, data)
    if okSrc and sources then sourceMap = sources end

    local rawSrc = data:gsub("%z+$", "")
    if #rawSrc == 0 then rawSrc = "-- [IKYY PROJECT] File kosong: " .. fileInfo.name end
    local baseName = stripExtension(fileInfo.name)
    local container = createContainerWithSource(targetClass, baseName, rawSrc)
    attachExportMeta(container, fileInfo)
    container.Parent = workspace

    injectStudioLiteUI(container, sourceMap, true, baseName)
    applyRedToBlueShiftAndSlot(baseName)

    return true, string.format("%s (%s) UI injected & synced", targetClass, baseName)
end

-- ═══════════════════════════════════════════════════════════════════════
-- DELTA -> DELTA -> WORKSPACE -> IKYY SCANNER (iOS + ALL FILES)
-- ═══════════════════════════════════════════════════════════════════════
local function safeListFiles(p)
    if not listfiles then return nil end
    local ok, f = pcall(listfiles, p)
    if ok and type(f) == "table" then
        return f
    end
    return nil
end

local function getFileName(p)
    return tostring(p or ""):gsub("/+$", ""):match("([^/\\]+)$") or tostring(p or "")
end

local function getFileType(n)
    local ext = n:match("%.([%w_]+)$")
    if ext and #ext > 0 then return string.upper(ext) end
    return "ALL"
end

local function looksFolder(p)
    local sub = safeListFiles(p)
    if sub and #sub > 0 then
        return true
    end
    local clean = normalizePath(p)
    if clean ~= p and #clean > 0 then
        local subClean = safeListFiles(clean)
        if subClean and #subClean > 0 then
            return true
        end
    end
    return not getFileName(p):match("%.[%a%d]+$")
end

local SCAN_PATHS = {
    "Delta/Delta/Workspace/ikyy",
    "Delta/Delta/workspace/ikyy",
    "delta/delta/Workspace/ikyy",
    "delta/delta/workspace/ikyy",
    "Delta/Workspace/ikyy",
    "Workspace/ikyy",
    "ikyy",
    "workspace/Delta/Delta/Workspace/ikyy",
    "workspace/Delta/Delta/workspace/ikyy",
    "Android/Delta/Delta/Workspace/ikyy",
    "/sdcard/Delta/Delta/Workspace/ikyy",
    "/sdcard/Android/Delta/Delta/Workspace/ikyy"
}

local function scanDeep(folder, depth, results, seen)
    local normFolder = string.lower(normalizePath(folder))
    if depth > 4 or seen[folder] or (normFolder ~= "" and seen[normFolder]) then return end
    seen[folder] = true
    if normFolder ~= "" then seen[normFolder] = true end

    local list = safeListFiles(folder)
    if not list then return end
    for _, path in ipairs(list) do
        local name = getFileName(path)
        local normPath = string.lower(normalizePath(path))
        if not seen[path] and not seen[normPath] then
            if looksFolder(path) then
                scanDeep(path, depth + 1, results, seen)
            else
                seen[path] = true
                seen[normPath] = true
                table.insert(results, {
                    name = name,
                    path = path,
                    ftype = getFileType(name),
                    folder = folder
                })
            end
        end
    end
end

local activeScanSource = "None"
local scannedAllFiles = {}

local function scanIkyyAllFiles()
    local results, seen = {}, {}
    local matchedPaths = {}

    for _, p in ipairs(SCAN_PATHS) do
        local list = safeListFiles(p)
        if list then
            table.insert(matchedPaths, p)
            scanDeep(p, 0, results, seen)
        end
    end

    if #results == 0 then
        local rootList = safeListFiles("")
        if rootList then
            for _, item in ipairs(rootList) do
                local lowerName = string.lower(getFileName(item))
                if lowerName == "delta" or lowerName == "ikyy" then
                    table.insert(matchedPaths, item)
                    scanDeep(item, 0, results, seen)
                end
            end
        end
    end

    activeScanSource = (#matchedPaths > 0) and matchedPaths[1] or "PathNotFound"
    return results
end

-- ═══════════════════════════════════════════════════════════════════════
-- FISHING ENGINE (CHARGE -> CAST -> COMPLETE + CPS + NO VISUAL)
-- ═══════════════════════════════════════════════════════════════════════
local FishConfig = {
    Enabled = false,
    NoVisualFishing = true,
    HideFishingGui = true,
    CastDelay = 0.08,
    ReelInterval = 0.03,
    CycleDelay = 0.05,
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
    LastStatus = "Ready"
}

local fishCompletionTimestamps: { number } = {}
local fishLastPerfClock = os.clock()
local fishSmoothedCycleSec = 0
local hiddenFishVisuals: { [Instance]: { Parent: Instance?, Enabled: boolean?, Transparency: number? } } = {}

local function fishLog(...)
    if FishConfig.VerboseLog then
        print("[IkyyFish]", ...)
    end
end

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
                if gui:IsA("ScreenGui") and gui.Name ~= "IkyyProjectImporterUI" and gui.Name ~= "IkyyExecutedToolbarSlot" and gui.Enabled then
                    local gn = string.lower(gui.Name)
                    if string.find(gn, "fish") or string.find(gn, "minigame") or string.find(gn, "reel") then
                        pcall(fishRememberAndHide, gui)
                    end
                end
            end
        end
    end
end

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
            "[IkyyFish-Perf] CPS: %.1f | Avg: %.2f ms | Done: %d/%d (%.1f%%) | Caught: %d | Status: %s",
            FishState.CyclesPerSecond,
            FishState.AvgCycleMs,
            FishState.CyclesCompleted,
            FishState.CyclesAttempted,
            rate,
            FishState.CaughtSignal,
            FishState.LastStatus
        ))
    end
end

local function getFishRemote(name, isFunction)
    local okNet, NetMod = pcall(function()
        return require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Net"))
    end)
    if okNet and NetMod then
        local okCall, rem = pcall(function()
            if isFunction then
                return NetMod:RemoteFunction(name)
            end
            return NetMod:RemoteEvent(name)
        end)
        if okCall and rem then
            return rem
        end
    end

    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj.Name == name then
            if isFunction and obj:IsA("RemoteFunction") then
                return obj
            elseif not isFunction and obj:IsA("RemoteEvent") then
                return obj
            end
        end
    end
    return nil
end

local FishRemotes = {
    Changed = getFishRemote("FishingMinigameChanged", false),
    Stopped = getFishRemote("FishingStopped", false),
    Caught = getFishRemote("FishCaught", false),
    Complete = getFishRemote("CatchFishCompleted", false),
    Charge = getFishRemote("ChargeFishingRod", true),
    Cast = getFishRemote("RequestFishingMinigameStarted", true),
    SellAll = getFishRemote("SellAllItems", true)
}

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

local function getEquippedRod()
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") then
            local n = string.lower(item.Name)
            if string.find(n, "rod") or string.find(n, "pancing") or item:GetAttribute("ItemType") == "Fishing Rods" then
                return item
            end
        end
    end
    return nil
end

local function ensureRodEquipped()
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
        if item:IsA("Tool") then
            local n = string.lower(item.Name)
            if string.find(n, "rod") or string.find(n, "pancing") or item:GetAttribute("ItemType") == "Fishing Rods" then
                pcall(function() hum:EquipTool(item) end)
                task.wait(0.1)
                return getEquippedRod() ~= nil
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

local function waitFishDelay(val)
    local sec = tonumber(val) or 0
    if sec > 0 then
        task.wait(sec)
    else
        RunService.Heartbeat:Wait()
    end
end

local function runSingleFishCycle()
    local cycleStart = os.clock()
    FishState.CyclesAttempted += 1

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        FishState.LastStatus = "NoHRP"
        fishUpdateMetrics(false, os.clock() - cycleStart)
        task.wait(0.25)
        return
    end

    if not ensureRodEquipped() then
        FishState.LastStatus = "NoRod"
        fishUpdateMetrics(false, os.clock() - cycleStart)
        task.wait(0.3)
        return
    end

    FishState.IsFishing = true
    FishState.MinigameActive = false
    local caughtBefore = FishState.CaughtSignal

    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    end

    if FishRemotes.Charge then
        pcall(function() FishRemotes.Charge:InvokeServer() end)
    end

    local targetY = getTargetWaterY()
    local castOk = false
    if FishRemotes.Cast then
        local okInvoke, res1, res2 = pcall(function()
            return FishRemotes.Cast:InvokeServer(targetY, tonumber(FishConfig.Power) or 0.85, workspace:GetServerTimeNow())
        end)
        if okInvoke then
            if typeof(res1) == "table" then
                castOk = res1.Success == true
                if not castOk and res1.Message and string.find(string.lower(tostring(res1.Message)), "space") and FishConfig.AutoSellWhenFull and FishRemotes.SellAll then
                    pcall(function() FishRemotes.SellAll:InvokeServer() end)
                end
            else
                castOk = res1 == true or res2 ~= nil
            end
        end
    end

    if not castOk then
        FishState.IsFishing = false
        FishState.LastStatus = "CastFail"
        fishUpdateMetrics(false, os.clock() - cycleStart)
        task.wait(math.max(tonumber(FishConfig.CycleDelay) or 0, 0.15))
        return
    end

    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    end

    if (tonumber(FishConfig.CastDelay) or 0) > 0 then
        task.wait(tonumber(FishConfig.CastDelay))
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
            pcall(function() FishRemotes.Complete:FireServer() end)
        end
        waitFishDelay(FishConfig.ReelInterval)
    end

    FishState.IsFishing = false
    FishState.MinigameActive = false

    if FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    end

    if caughtInCycle then
        FishState.CyclesCompleted += 1
        FishState.LastStatus = "Caught"
        fishUpdateMetrics(true, os.clock() - cycleStart)
    else
        FishState.LastStatus = "Timeout"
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
                task.wait(0.2)
            end
            if (tonumber(FishConfig.CycleDelay) or 0) > 0 then
                task.wait(tonumber(FishConfig.CycleDelay))
            else
                RunService.Heartbeat:Wait()
            end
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
-- THEME: DARK WHITE & COMPACT ROUNDED CENTER UI
-- ═══════════════════════════════════════════════════════════════════════
if CoreDest:FindFirstChild("IkyyProjectImporterUI") then CoreDest:FindFirstChild("IkyyProjectImporterUI"):Destroy() end

local UI = Instance.new("ScreenGui", CoreDest)
UI.Name = "IkyyProjectImporterUI"; UI.ResetOnSpawn = false; UI.DisplayOrder = 100; UI.IgnoreGuiInset = true

local COLORS = {
    ink = Color3.fromRGB(0, 0, 0),
    shell = Color3.fromRGB(10, 10, 12),
    panel = Color3.fromRGB(18, 18, 22),
    panelSoft = Color3.fromRGB(28, 28, 34),
    panelRaised = Color3.fromRGB(40, 40, 48),
    line = Color3.fromRGB(220, 220, 228),
    text = Color3.fromRGB(255, 255, 255),
    muted = Color3.fromRGB(200, 200, 210),
    dim = Color3.fromRGB(145, 145, 158),
    accent = Color3.fromRGB(255, 255, 255),
    accentInk = Color3.fromRGB(10, 10, 12),
    success = Color3.fromRGB(235, 235, 242),
    danger = Color3.fromRGB(255, 110, 125),
    warn = Color3.fromRGB(240, 240, 248),
    overlay = Color3.fromRGB(0, 0, 0),
    overlayTrans = 0.65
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

-- ICON DI TENGAH SUDUT KIRI SEBAGAI OPEN / CLOSE GUI (SATU-SATUNYA ICON)
local ToggleFrame = Instance.new("Frame", UI)
ToggleFrame.Name = "ToggleFrame"
ToggleFrame.Size = UDim2.new(0, 42, 0, 42)
ToggleFrame.Position = UDim2.new(0, 14, 0.5, -21)
ToggleFrame.BackgroundColor3 = COLORS.panel
ToggleFrame.BorderSizePixel = 0
ToggleFrame.ClipsDescendants = true
ToggleFrame.Active = true
addCorner(ToggleFrame, 14)
addStroke(ToggleFrame, COLORS.line, 1.4, 0.15)

local ToggleIcon = Instance.new("ImageLabel", ToggleFrame)
ToggleIcon.Size = UDim2.new(0, 18, 0, 18)
ToggleIcon.Position = UDim2.new(0.5, -9, 0.5, -9)
ToggleIcon.BackgroundTransparency = 1
ToggleIcon.Image = getIcon("CHEVRON_LEFT")
ToggleIcon.ImageColor3 = COLORS.text

local ToggleBtn = Instance.new("TextButton", ToggleFrame)
ToggleBtn.Size = UDim2.new(1, 0, 1, 0)
ToggleBtn.BackgroundTransparency = 1
ToggleBtn.Text = ""

local tDragToggle, tDragStart, tStartPos, tMoved
ToggleFrame.InputBegan:Connect(function(input)
    if isPressInput(input) then
        tDragToggle = true; tMoved = false; tDragStart = input.Position; tStartPos = ToggleFrame.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if tDragToggle and isMoveInput(input) then
        local delta = input.Position - tDragStart
        if delta.Magnitude > 5 then tMoved = true end
        ToggleFrame.Position = UDim2.new(tStartPos.X.Scale, tStartPos.X.Offset + delta.X, tStartPos.Y.Scale, tStartPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if isPressInput(input) then tDragToggle = false end
end)

-- MAIN CONTAINER COMPACT & MELENGKUNG RAPI (356 x 356)
local GUI_SIZE = 356
local Main = Instance.new("Frame", UI)
Main.Name = "MainFrame"
Main.Size = UDim2.new(0, GUI_SIZE, 0, GUI_SIZE)
Main.Position = UDim2.new(0.5, -GUI_SIZE / 2, 0.5, -GUI_SIZE / 2)
Main.BackgroundColor3 = COLORS.shell
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Visible = true
addCorner(Main, 18)
addStroke(Main, COLORS.line, 1.4, 0.14)

ToggleBtn.MouseButton1Click:Connect(function()
    if tMoved then return end
    Main.Visible = not Main.Visible
    ToggleIcon.Image = Main.Visible and getIcon("CHEVRON_LEFT") or getIcon("CHEVRON_RIGHT")
end)

-- HEADER BAR (TANPA ICON)
local TitleBar = Instance.new("Frame", Main)
TitleBar.Size = UDim2.new(1, 0, 0, 44)
TitleBar.BackgroundColor3 = COLORS.panel
TitleBar.BorderSizePixel = 0
TitleBar.ClipsDescendants = true

local HeaderLine = Instance.new("Frame", TitleBar)
HeaderLine.Size = UDim2.new(1, 0, 0, 1)
HeaderLine.Position = UDim2.new(0, 0, 1, -1)
HeaderLine.BackgroundColor3 = COLORS.line
HeaderLine.BackgroundTransparency = 0.5
HeaderLine.BorderSizePixel = 0

local TitleText = Instance.new("TextLabel", TitleBar)
TitleText.Size = UDim2.new(1, -24, 0, 15)
TitleText.Position = UDim2.new(0, 12, 0, 7)
TitleText.BackgroundTransparency = 1
TitleText.Text = "IKYY PROJECT  •  DARK WHITE"
TitleText.TextColor3 = COLORS.text
TitleText.Font = Enum.Font.GothamBold
TitleText.TextSize = 10
TitleText.TextXAlignment = Enum.TextXAlignment.Left
TitleText.TextTruncate = Enum.TextTruncate.AtEnd

local TitleSubtitle = Instance.new("TextLabel", TitleBar)
TitleSubtitle.Size = UDim2.new(1, -24, 0, 12)
TitleSubtitle.Position = UDim2.new(0, 12, 0, 23)
TitleSubtitle.BackgroundTransparency = 1
TitleSubtitle.Text = "1. FILE LIST SEARCH  •  2. AUTO FISHING + NO VISUAL"
TitleSubtitle.TextColor3 = COLORS.muted
TitleSubtitle.Font = Enum.Font.GothamMedium
TitleSubtitle.TextSize = 7
TitleSubtitle.TextXAlignment = Enum.TextXAlignment.Left
TitleSubtitle.TextTruncate = Enum.TextTruncate.AtEnd

-- TAB BAR (FILES | FISHING)
local TabBar = Instance.new("Frame", Main)
TabBar.Size = UDim2.new(1, -18, 0, 25)
TabBar.Position = UDim2.new(0, 9, 0, 48)
TabBar.BackgroundColor3 = COLORS.panel
TabBar.BorderSizePixel = 0
TabBar.ClipsDescendants = true
addCorner(TabBar, 10)
addStroke(TabBar, COLORS.line, 1, 0.35)

local FilesTabBtn = Instance.new("TextButton", TabBar)
FilesTabBtn.Size = UDim2.new(0.5, -3, 1, -4)
FilesTabBtn.Position = UDim2.new(0, 2, 0, 2)
FilesTabBtn.BackgroundColor3 = COLORS.accent
FilesTabBtn.BorderSizePixel = 0
FilesTabBtn.Text = "FILES (INTERNAL)"
FilesTabBtn.TextColor3 = COLORS.accentInk
FilesTabBtn.Font = Enum.Font.GothamBold
FilesTabBtn.TextSize = 7
FilesTabBtn.TextTruncate = Enum.TextTruncate.AtEnd
addCorner(FilesTabBtn, 8)

local FishingTabBtn = Instance.new("TextButton", TabBar)
FishingTabBtn.Size = UDim2.new(0.5, -3, 1, -4)
FishingTabBtn.Position = UDim2.new(0.5, 1, 0, 2)
FishingTabBtn.BackgroundColor3 = COLORS.panelSoft
FishingTabBtn.BorderSizePixel = 0
FishingTabBtn.Text = "FISHING (AUTO + CPS)"
FishingTabBtn.TextColor3 = COLORS.text
FishingTabBtn.Font = Enum.Font.GothamBold
FishingTabBtn.TextSize = 7
FishingTabBtn.TextTruncate = Enum.TextTruncate.AtEnd
addCorner(FishingTabBtn, 8)

-- Dragging System Main UI
local dragToggle, dragStart, startPos
TitleBar.InputBegan:Connect(function(input)
    if isPressInput(input) then
        dragToggle = true; dragStart = input.Position; startPos = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragToggle and isMoveInput(input) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, tStartPos and startPos.Y.Scale or 0, startPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if isPressInput(input) then dragToggle = false end
end)

-- MAIN CONTENT AREA (FILES TAB)
local Content = Instance.new("Frame", Main)
Content.Name = "ImportFilePage"
Content.Size = UDim2.new(1, -18, 1, -110)
Content.Position = UDim2.new(0, 9, 0, 77)
Content.BackgroundColor3 = COLORS.panel
Content.BorderSizePixel = 0
Content.ClipsDescendants = true
Content.Visible = true
addCorner(Content, 14)
addStroke(Content, COLORS.line, 1, 0.35)

-- REFRESH ALL FILES & EXPORT BUTTONS
local ScanBtn = Instance.new("Frame", Content)
ScanBtn.Size = UDim2.new(0.62, -11, 0, 28)
ScanBtn.Position = UDim2.new(0, 8, 0, 7)
ScanBtn.BackgroundColor3 = COLORS.accent
ScanBtn.BorderSizePixel = 0
ScanBtn.ClipsDescendants = true
addCorner(ScanBtn, 10)

local ScanText = Instance.new("TextLabel", ScanBtn)
ScanText.Size = UDim2.new(1, -12, 1, 0)
ScanText.Position = UDim2.new(0, 6, 0, 0)
ScanText.BackgroundTransparency = 1
ScanText.Text = "REFRESH ALL FILES"
ScanText.TextColor3 = COLORS.accentInk
ScanText.Font = Enum.Font.GothamBold
ScanText.TextSize = 8
ScanText.TextTruncate = Enum.TextTruncate.AtEnd

local ScanClick = Instance.new("TextButton", ScanBtn)
ScanClick.Size = UDim2.new(1, 0, 1, 0)
ScanClick.BackgroundTransparency = 1
ScanClick.Text = ""

local ExportOpenBtn = Instance.new("Frame", Content)
ExportOpenBtn.Size = UDim2.new(0.38, -8, 0, 28)
ExportOpenBtn.Position = UDim2.new(0.62, 0, 0, 7)
ExportOpenBtn.BackgroundColor3 = COLORS.panelSoft
ExportOpenBtn.BorderSizePixel = 0
ExportOpenBtn.ClipsDescendants = true
addCorner(ExportOpenBtn, 10)
addStroke(ExportOpenBtn, COLORS.line, 1, 0.3)

local ExportOpenText = Instance.new("TextLabel", ExportOpenBtn)
ExportOpenText.Size = UDim2.new(1, -6, 1, 0)
ExportOpenText.Position = UDim2.new(0, 3, 0, 0)
ExportOpenText.BackgroundTransparency = 1
ExportOpenText.Text = "EXPORT SL"
ExportOpenText.TextColor3 = COLORS.text
ExportOpenText.Font = Enum.Font.GothamBold
ExportOpenText.TextSize = 8
ExportOpenText.TextTruncate = Enum.TextTruncate.AtEnd

local ExportOpenClick = Instance.new("TextButton", ExportOpenBtn)
ExportOpenClick.Size = UDim2.new(1, 0, 1, 0)
ExportOpenClick.BackgroundTransparency = 1
ExportOpenClick.Text = ""

-- SEARCH 1: SEARCH LIST FILE PADA INTERNAL
local SearchBoxFrame = Instance.new("Frame", Content)
SearchBoxFrame.Size = UDim2.new(1, -16, 0, 24)
SearchBoxFrame.Position = UDim2.new(0, 8, 0, 40)
SearchBoxFrame.BackgroundColor3 = COLORS.panelSoft
SearchBoxFrame.BorderSizePixel = 0
SearchBoxFrame.ClipsDescendants = true
addCorner(SearchBoxFrame, 9)
addStroke(SearchBoxFrame, COLORS.line, 1, 0.4)

local SearchInput = Instance.new("TextBox", SearchBoxFrame)
SearchInput.Size = UDim2.new(1, -30, 1, 0)
SearchInput.Position = UDim2.new(0, 8, 0, 0)
SearchInput.BackgroundTransparency = 1
SearchInput.ClearTextOnFocus = false
SearchInput.Text = ""
SearchInput.PlaceholderText = "[1] Cari list file internal (ikyy)..."
SearchInput.TextColor3 = COLORS.text
SearchInput.PlaceholderColor3 = COLORS.dim
SearchInput.Font = Enum.Font.GothamMedium
SearchInput.TextSize = 8
SearchInput.TextXAlignment = Enum.TextXAlignment.Left

local ClearSearchBtn = Instance.new("TextButton", SearchBoxFrame)
ClearSearchBtn.Size = UDim2.new(0, 18, 0, 16)
ClearSearchBtn.Position = UDim2.new(1, -21, 0.5, -8)
ClearSearchBtn.BackgroundColor3 = COLORS.panelRaised
ClearSearchBtn.BorderSizePixel = 0
ClearSearchBtn.Text = "X"
ClearSearchBtn.TextColor3 = COLORS.text
ClearSearchBtn.Font = Enum.Font.GothamBold
ClearSearchBtn.TextSize = 8
addCorner(ClearSearchBtn, 6)

-- SCROLL LIST (FILES TAB)
local Scroll = Instance.new("ScrollingFrame", Content)
Scroll.Size = UDim2.new(1, -16, 1, -74)
Scroll.Position = UDim2.new(0, 8, 0, 69)
Scroll.BackgroundTransparency = 1
Scroll.BorderSizePixel = 0
Scroll.ScrollBarThickness = 3
Scroll.ScrollBarImageColor3 = COLORS.text
Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
Scroll.ScrollingDirection = Enum.ScrollingDirection.Y
Scroll.ElasticBehavior = Enum.ElasticBehavior.Always

local Layout = Instance.new("UIListLayout", Scroll)
Layout.Padding = UDim.new(0, 6)
Layout.SortOrder = Enum.SortOrder.LayoutOrder

-- EMPTY STATE FRAME (FILES TAB)
local EmptyFrame = Instance.new("Frame", Scroll)
EmptyFrame.Size = UDim2.new(1, 0, 0, 126)
EmptyFrame.BackgroundColor3 = COLORS.panelSoft
EmptyFrame.BorderSizePixel = 0
EmptyFrame.ClipsDescendants = true
addCorner(EmptyFrame, 12)
addStroke(EmptyFrame, COLORS.line, 1, 0.4)

local EmptyLabel = Instance.new("TextLabel", EmptyFrame)
EmptyLabel.Size = UDim2.new(1, -20, 0, 48)
EmptyLabel.Position = UDim2.new(0, 10, 0, 26)
EmptyLabel.BackgroundTransparency = 1
EmptyLabel.Text = "Belum ada file ditemukan di folder ikyy.\nTekan 'REFRESH ALL FILES' untuk memuat ulang."
EmptyLabel.TextColor3 = COLORS.muted
EmptyLabel.Font = Enum.Font.GothamMedium
EmptyLabel.TextSize = 8
EmptyLabel.TextWrapped = true

local EmptyCaption = Instance.new("TextLabel", EmptyFrame)
EmptyCaption.Size = UDim2.new(1, -20, 0, 14)
EmptyCaption.Position = UDim2.new(0, 10, 1, -19)
EmptyCaption.BackgroundTransparency = 1
EmptyCaption.Text = "DELTA -> DELTA -> WORKSPACE -> IKYY  /  iOS ALL FILES"
EmptyCaption.TextColor3 = COLORS.dim
EmptyCaption.Font = Enum.Font.GothamBold
EmptyCaption.TextSize = 7
EmptyCaption.TextXAlignment = Enum.TextXAlignment.Center
EmptyCaption.TextTruncate = Enum.TextTruncate.AtEnd

-- TAB 2: FISHING ENGINE (AUTO FISH + SPEED + CPS + NO VISUAL)
local FishingPage = Instance.new("Frame", Main)
FishingPage.Name = "FishingEnginePage"
FishingPage.Size = UDim2.new(1, -18, 1, -110)
FishingPage.Position = UDim2.new(0, 9, 0, 77)
FishingPage.BackgroundColor3 = COLORS.panel
FishingPage.BorderSizePixel = 0
FishingPage.ClipsDescendants = true
FishingPage.Visible = false
addCorner(FishingPage, 14)
addStroke(FishingPage, COLORS.line, 1, 0.35)

local FishTelemetryCard = Instance.new("Frame", FishingPage)
FishTelemetryCard.Size = UDim2.new(1, -16, 0, 42)
FishTelemetryCard.Position = UDim2.new(0, 8, 0, 7)
FishTelemetryCard.BackgroundColor3 = COLORS.panelSoft
FishTelemetryCard.BorderSizePixel = 0
FishTelemetryCard.ClipsDescendants = true
addCorner(FishTelemetryCard, 10)
addStroke(FishTelemetryCard, COLORS.line, 1, 0.35)

local FishTelemetryLabel = Instance.new("TextLabel", FishTelemetryCard)
FishTelemetryLabel.Size = UDim2.new(1, -12, 1, -6)
FishTelemetryLabel.Position = UDim2.new(0, 6, 0, 3)
FishTelemetryLabel.BackgroundTransparency = 1
FishTelemetryLabel.Font = Enum.Font.Code
FishTelemetryLabel.Text = "CPS: 0.0 | Avg: 0.00 ms\nCaught: 0 | Status: Ready"
FishTelemetryLabel.TextColor3 = COLORS.text
FishTelemetryLabel.TextSize = 8
FishTelemetryLabel.TextWrapped = true
FishTelemetryLabel.TextXAlignment = Enum.TextXAlignment.Left
FishTelemetryLabel.TextYAlignment = Enum.TextYAlignment.Center

local function createFishDelayField(yPos: number, labelStr: string, cfgKey: string)
    local row = Instance.new("Frame", FishingPage)
    row.Size = UDim2.new(1, -16, 0, 25)
    row.Position = UDim2.new(0, 8, 0, yPos)
    row.BackgroundColor3 = COLORS.panelSoft
    row.BorderSizePixel = 0
    row.ClipsDescendants = true
    addCorner(row, 8)
    addStroke(row, COLORS.line, 1, 0.35)

    local lbl = Instance.new("TextLabel", row)
    lbl.Size = UDim2.new(0.52, -6, 1, 0)
    lbl.Position = UDim2.new(0, 8, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.Text = labelStr
    lbl.TextColor3 = COLORS.muted
    lbl.TextSize = 8
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local box = Instance.new("TextBox", row)
    box.Size = UDim2.new(0.46, -6, 1, -6)
    box.Position = UDim2.new(0.53, 0, 0, 3)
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

local fishBoxCast = createFishDelayField(54, "CastDelay (s)", "CastDelay")
local fishBoxReel = createFishDelayField(83, "ReelInterval (s)", "ReelInterval")
local fishBoxCycle = createFishDelayField(112, "CycleDelay (s)", "CycleDelay")

local FishNoVisualBtn = Instance.new("TextButton", FishingPage)
FishNoVisualBtn.Size = UDim2.new(1, -16, 0, 26)
FishNoVisualBtn.Position = UDim2.new(0, 8, 0, 142)
FishNoVisualBtn.BorderSizePixel = 0
FishNoVisualBtn.Font = Enum.Font.GothamBold
FishNoVisualBtn.TextSize = 8
addCorner(FishNoVisualBtn, 9)
addStroke(FishNoVisualBtn, COLORS.line, 1, 0.3)

local FishToggleBtn = Instance.new("TextButton", FishingPage)
FishToggleBtn.Size = UDim2.new(1, -16, 0, 30)
FishToggleBtn.Position = UDim2.new(0, 8, 0, 173)
FishToggleBtn.BorderSizePixel = 0
FishToggleBtn.Font = Enum.Font.GothamBold
FishToggleBtn.TextSize = 9
addCorner(FishToggleBtn, 10)

local function refreshFishingButtons()
    if FishConfig.NoVisualFishing then
        FishNoVisualBtn.Text = "NO VISUAL: ON (Sembunyi Efek & School)"
        FishNoVisualBtn.BackgroundColor3 = COLORS.panelRaised
        FishNoVisualBtn.TextColor3 = COLORS.text
    else
        FishNoVisualBtn.Text = "NO VISUAL: OFF (Tampilkan Efek)"
        FishNoVisualBtn.BackgroundColor3 = COLORS.panelSoft
        FishNoVisualBtn.TextColor3 = COLORS.muted
    end

    if FishConfig.Enabled then
        FishToggleBtn.Text = "AUTO FISH: RUNNING (KLIK UNTUK STOP)"
        FishToggleBtn.BackgroundColor3 = COLORS.accent
        FishToggleBtn.TextColor3 = COLORS.accentInk
    else
        FishToggleBtn.Text = "AUTO FISH: OFF (KLIK UNTUK START)"
        FishToggleBtn.BackgroundColor3 = COLORS.panelRaised
        FishToggleBtn.TextColor3 = COLORS.text
    end
end

FishNoVisualBtn.MouseButton1Click:Connect(function()
    FishConfig.NoVisualFishing = not FishConfig.NoVisualFishing
    if not FishConfig.NoVisualFishing then
        fishRestoreVisuals()
    else
        fishSuppressVisuals()
    end
    refreshFishingButtons()
end)

FishToggleBtn.MouseButton1Click:Connect(function()
    FishConfig.Enabled = not FishConfig.Enabled
    if FishConfig.Enabled and FishConfig.NoVisualFishing then
        fishSuppressVisuals()
    elseif not FishConfig.Enabled then
        FishState.IsFishing = false
        FishState.MinigameActive = false
    end
    refreshFishingButtons()
end)

refreshFishingButtons()

-- STATS BAR
local StatsBar = Instance.new("Frame", Main)
StatsBar.Size = UDim2.new(1, -18, 0, 24)
StatsBar.Position = UDim2.new(0, 9, 1, -30)
StatsBar.BackgroundColor3 = COLORS.panelSoft
StatsBar.BorderSizePixel = 0
StatsBar.ClipsDescendants = true
addCorner(StatsBar, 10)
addStroke(StatsBar, COLORS.line, 1, 0.4)

local StatsDot = Instance.new("Frame", StatsBar)
StatsDot.Size = UDim2.new(0, 6, 0, 6)
StatsDot.Position = UDim2.new(0, 9, 0.5, -3)
StatsDot.BackgroundColor3 = COLORS.text
StatsDot.BorderSizePixel = 0
addCorner(StatsDot, 3)

local StatsText = Instance.new("TextLabel", StatsBar)
StatsText.Size = UDim2.new(1, -24, 1, 0)
StatsText.Position = UDim2.new(0, 20, 0, 0)
StatsText.BackgroundTransparency = 1
StatsText.Text = "DARK WHITE  |  iOS Auto Scan: Ready  |  Files: 0"
StatsText.TextColor3 = COLORS.muted
StatsText.Font = Enum.Font.GothamMedium
StatsText.TextSize = 8
StatsText.TextXAlignment = Enum.TextXAlignment.Left
StatsText.TextTruncate = Enum.TextTruncate.AtEnd

-- NOTIFICATION POP-UP
local function notify(title, msg, color)
    color = color or COLORS.text
    local notif = Instance.new("Frame", UI)
    notif.Size = UDim2.new(0, 260, 0, 52)
    notif.Position = UDim2.new(1, -274, 1, -66)
    notif.BackgroundColor3 = COLORS.panelRaised
    notif.BorderSizePixel = 0
    notif.ClipsDescendants = true
    notif.ZIndex = 250
    addCorner(notif, 12)

    local notifStroke = addStroke(notif, color, 1.2, 0.15)

    local notifAccent = Instance.new("Frame", notif)
    notifAccent.Size = UDim2.new(0, 4, 1, -14)
    notifAccent.Position = UDim2.new(0, 8, 0, 7)
    notifAccent.BackgroundColor3 = color
    notifAccent.BorderSizePixel = 0
    notifAccent.ZIndex = 251
    addCorner(notifAccent, 2)

    local t = Instance.new("TextLabel", notif)
    t.Size = UDim2.new(1, -22, 0, 15); t.Position = UDim2.new(0, 18, 0, 7)
    t.BackgroundTransparency = 1; t.Text = title
    t.TextColor3 = COLORS.text; t.Font = Enum.Font.GothamBold
    t.TextSize = 9; t.TextXAlignment = Enum.TextXAlignment.Left
    t.TextTruncate = Enum.TextTruncate.AtEnd; t.ZIndex = 251

    local d = Instance.new("TextLabel", notif)
    d.Size = UDim2.new(1, -22, 0, 22); d.Position = UDim2.new(0, 18, 0, 23)
    d.BackgroundTransparency = 1; d.Text = msg
    d.TextColor3 = COLORS.muted; d.Font = Enum.Font.GothamMedium
    d.TextSize = 8; d.TextXAlignment = Enum.TextXAlignment.Left
    d.TextWrapped = true; d.ZIndex = 251

    task.spawn(function()
        task.wait(2.4)
        for i = 1, 10 do
            notif.BackgroundTransparency = i / 10
            notifStroke.Transparency = 0.15 + (i / 10 * 0.85)
            notifAccent.BackgroundTransparency = i / 10
            t.TextTransparency = i / 10
            d.TextTransparency = i / 10
            task.wait(0.02)
        end
        notif:Destroy()
    end)
end

-- POP-UP PILIHAN TIPE CONTAINER
local PickerOverlay = Instance.new("Frame", UI)
PickerOverlay.Name = "ContainerTypePicker"
PickerOverlay.Size = UDim2.new(1, 0, 1, 0)
PickerOverlay.BackgroundColor3 = COLORS.overlay
PickerOverlay.BackgroundTransparency = COLORS.overlayTrans
PickerOverlay.BorderSizePixel = 0
PickerOverlay.ZIndex = 200
PickerOverlay.Visible = false

local PickerBox = Instance.new("Frame", PickerOverlay)
PickerBox.Size = UDim2.new(0, 286, 0, 206)
PickerBox.Position = UDim2.new(0.5, -143, 0.5, -103)
PickerBox.BackgroundColor3 = COLORS.panel
PickerBox.BorderSizePixel = 0
PickerBox.ClipsDescendants = true
PickerBox.ZIndex = 201
addCorner(PickerBox, 15)
addStroke(PickerBox, COLORS.line, 1.4, 0.15)

local PickerTitle = Instance.new("TextLabel", PickerBox)
PickerTitle.Size = UDim2.new(1, -22, 0, 17)
PickerTitle.Position = UDim2.new(0, 11, 0, 11)
PickerTitle.BackgroundTransparency = 1
PickerTitle.Text = "PILIH TIPE CONTAINER"
PickerTitle.TextColor3 = COLORS.text
PickerTitle.Font = Enum.Font.GothamBold
PickerTitle.TextSize = 10
PickerTitle.TextXAlignment = Enum.TextXAlignment.Left
PickerTitle.TextTruncate = Enum.TextTruncate.AtEnd
PickerTitle.ZIndex = 202

local PickerSub = Instance.new("TextLabel", PickerBox)
PickerSub.Size = UDim2.new(1, -22, 0, 14)
PickerSub.Position = UDim2.new(0, 11, 0, 29)
PickerSub.BackgroundTransparency = 1
PickerSub.Text = "File: -"
PickerSub.TextColor3 = COLORS.muted
PickerSub.Font = Enum.Font.GothamMedium
PickerSub.TextSize = 8
PickerSub.TextXAlignment = Enum.TextXAlignment.Left
PickerSub.TextTruncate = Enum.TextTruncate.AtEnd
PickerSub.ZIndex = 202

local activePickerCallback = nil

local function makePickerOption(labelText, yPos, chosenClass)
    local btn = Instance.new("TextButton", PickerBox)
    btn.Size = UDim2.new(1, -22, 0, 32)
    btn.Position = UDim2.new(0, 11, 0, yPos)
    btn.BackgroundColor3 = COLORS.panelSoft
    btn.BorderSizePixel = 0
    btn.Text = labelText
    btn.TextColor3 = COLORS.text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 8
    btn.TextTruncate = Enum.TextTruncate.AtEnd
    btn.ZIndex = 202
    addCorner(btn, 10)
    addStroke(btn, COLORS.line, 1, 0.25)

    btn.MouseButton1Click:Connect(function()
        local cb = activePickerCallback
        activePickerCallback = nil
        PickerOverlay.Visible = false
        if cb then cb(chosenClass) end
    end)
end

makePickerOption("Script  (Server / General)", 51, "Script")
makePickerOption("LocalScript  (Client)", 89, "LocalScript")
makePickerOption("ModuleScript  (Shared / Module)", 127, "ModuleScript")

local PickerCancel = Instance.new("TextButton", PickerBox)
PickerCancel.Size = UDim2.new(1, -22, 0, 26)
PickerCancel.Position = UDim2.new(0, 11, 1, -34)
PickerCancel.BackgroundColor3 = COLORS.panelRaised
PickerCancel.BorderSizePixel = 0
PickerCancel.Text = "BATAL"
PickerCancel.TextColor3 = COLORS.muted
PickerCancel.Font = Enum.Font.GothamBold
PickerCancel.TextSize = 8
PickerCancel.ZIndex = 202
addCorner(PickerCancel, 9)

PickerCancel.MouseButton1Click:Connect(function()
    local cb = activePickerCallback
    activePickerCallback = nil
    PickerOverlay.Visible = false
    if cb then cb(nil) end
end)

local function promptContainerType(fileInfo, onSelected)
    PickerSub.Text = "File: " .. tostring(fileInfo.name) .. " (" .. tostring(fileInfo.ftype) .. ")"
    activePickerCallback = onSelected
    PickerOverlay.Visible = true
end

-- POP-UP EDIT ISI FILE & SAVE
local EditorOverlay = Instance.new("Frame", UI)
EditorOverlay.Name = "FileEditorModal"
EditorOverlay.Size = UDim2.new(1, 0, 1, 0)
EditorOverlay.BackgroundColor3 = COLORS.overlay
EditorOverlay.BackgroundTransparency = COLORS.overlayTrans
EditorOverlay.BorderSizePixel = 0
EditorOverlay.ZIndex = 220
EditorOverlay.Visible = false

local EditorBox = Instance.new("Frame", EditorOverlay)
EditorBox.Size = UDim2.new(0, 326, 0, 316)
EditorBox.Position = UDim2.new(0.5, -163, 0.5, -158)
EditorBox.BackgroundColor3 = COLORS.panel
EditorBox.BorderSizePixel = 0
EditorBox.ClipsDescendants = true
EditorBox.ZIndex = 221
addCorner(EditorBox, 16)
addStroke(EditorBox, COLORS.line, 1.4, 0.14)

local EditorTitle = Instance.new("TextLabel", EditorBox)
EditorTitle.Size = UDim2.new(1, -20, 0, 16)
EditorTitle.Position = UDim2.new(0, 10, 0, 9)
EditorTitle.BackgroundTransparency = 1
EditorTitle.Text = "EDIT & SAVE FILE"
EditorTitle.TextColor3 = COLORS.text
EditorTitle.Font = Enum.Font.GothamBold
EditorTitle.TextSize = 10
EditorTitle.TextXAlignment = Enum.TextXAlignment.Left
EditorTitle.TextTruncate = Enum.TextTruncate.AtEnd
EditorTitle.ZIndex = 222

local EditorPathInput = Instance.new("TextBox", EditorBox)
EditorPathInput.Size = UDim2.new(1, -20, 0, 24)
EditorPathInput.Position = UDim2.new(0, 10, 0, 28)
EditorPathInput.BackgroundColor3 = COLORS.panelSoft
EditorPathInput.BorderSizePixel = 0
EditorPathInput.ClearTextOnFocus = false
EditorPathInput.Text = ""
EditorPathInput.PlaceholderText = "Path save file..."
EditorPathInput.TextColor3 = COLORS.muted
EditorPathInput.PlaceholderColor3 = COLORS.dim
EditorPathInput.Font = Enum.Font.GothamMedium
EditorPathInput.TextSize = 8
EditorPathInput.TextXAlignment = Enum.TextXAlignment.Left
EditorPathInput.ZIndex = 222
addCorner(EditorPathInput, 9)
addStroke(EditorPathInput, COLORS.line, 1, 0.35)

local EditorScroll = Instance.new("ScrollingFrame", EditorBox)
EditorScroll.Size = UDim2.new(1, -20, 1, -98)
EditorScroll.Position = UDim2.new(0, 10, 0, 57)
EditorScroll.BackgroundColor3 = COLORS.panelSoft
EditorScroll.BorderSizePixel = 0
EditorScroll.ScrollBarThickness = 4
EditorScroll.ScrollBarImageColor3 = COLORS.text
EditorScroll.AutomaticCanvasSize = Enum.AutomaticSize.XY
EditorScroll.ScrollingDirection = Enum.ScrollingDirection.XY
EditorScroll.ElasticBehavior = Enum.ElasticBehavior.Always
EditorScroll.ZIndex = 222
addCorner(EditorScroll, 10)
addStroke(EditorScroll, COLORS.line, 1, 0.35)

local EditorTextBox = Instance.new("TextBox", EditorScroll)
EditorTextBox.Size = UDim2.new(0, 620, 0, 420)
EditorTextBox.AutomaticSize = Enum.AutomaticSize.XY
EditorTextBox.BackgroundTransparency = 1
EditorTextBox.BorderSizePixel = 0
EditorTextBox.ClearTextOnFocus = false
EditorTextBox.MultiLine = true
EditorTextBox.TextWrapped = false
EditorTextBox.Text = ""
EditorTextBox.PlaceholderText = "Tulis atau edit isi file di sini..."
EditorTextBox.TextColor3 = COLORS.text
EditorTextBox.PlaceholderColor3 = COLORS.dim
EditorTextBox.Font = Enum.Font.Code
EditorTextBox.TextSize = 9
EditorTextBox.TextXAlignment = Enum.TextXAlignment.Left
EditorTextBox.TextYAlignment = Enum.TextYAlignment.Top
EditorTextBox.ZIndex = 223

local EditorPad = Instance.new("UIPadding", EditorTextBox)
EditorPad.PaddingTop = UDim.new(0, 8)
EditorPad.PaddingBottom = UDim.new(0, 8)
EditorPad.PaddingLeft = UDim.new(0, 8)
EditorPad.PaddingRight = UDim.new(0, 12)

local EditorSaveBtn = Instance.new("TextButton", EditorBox)
EditorSaveBtn.Size = UDim2.new(0.62, -14, 0, 28)
EditorSaveBtn.Position = UDim2.new(0, 10, 1, -36)
EditorSaveBtn.BackgroundColor3 = COLORS.accent
EditorSaveBtn.BorderSizePixel = 0
EditorSaveBtn.Text = "SAVE FILE"
EditorSaveBtn.TextColor3 = COLORS.accentInk
EditorSaveBtn.Font = Enum.Font.GothamBold
EditorSaveBtn.TextSize = 9
EditorSaveBtn.TextTruncate = Enum.TextTruncate.AtEnd
EditorSaveBtn.ZIndex = 222
addCorner(EditorSaveBtn, 10)

local EditorCloseBtn = Instance.new("TextButton", EditorBox)
EditorCloseBtn.Size = UDim2.new(0.38, -10, 0, 28)
EditorCloseBtn.Position = UDim2.new(0.62, 4, 1, -36)
EditorCloseBtn.BackgroundColor3 = COLORS.panelRaised
EditorCloseBtn.BorderSizePixel = 0
EditorCloseBtn.Text = "TUTUP"
EditorCloseBtn.TextColor3 = COLORS.muted
EditorCloseBtn.Font = Enum.Font.GothamBold
EditorCloseBtn.TextSize = 8
EditorCloseBtn.TextTruncate = Enum.TextTruncate.AtEnd
EditorCloseBtn.ZIndex = 222
addCorner(EditorCloseBtn, 10)

local activeEditingFile = nil

local function openFileEditor(fileInfo, fallbackSource)
    if not fileInfo then return end
    activeEditingFile = fileInfo
    local raw = safeReadFile(fileInfo.path)
    if type(raw) ~= "string" then
        raw = fallbackSource or ""
    end
    raw = raw:gsub("%z+$", "")
    EditorTitle.Text = "EDIT: " .. tostring(fileInfo.name)
    EditorPathInput.Text = tostring(fileInfo.path)
    EditorTextBox.Text = raw
    EditorScroll.CanvasPosition = Vector2.new(0, 0)
    EditorOverlay.Visible = true
end

EditorCloseBtn.MouseButton1Click:Connect(function()
    activeEditingFile = nil
    EditorOverlay.Visible = false
end)

EditorSaveBtn.MouseButton1Click:Connect(function()
    local targetPath = EditorPathInput.Text
    if (not targetPath or targetPath:gsub("%s+", "") == "") and activeEditingFile then
        targetPath = activeEditingFile.path
    end
    local ok, msg = writeFileSafe(targetPath, EditorTextBox.Text)
    if ok then
        if activeEditingFile then
            activeEditingFile.path = targetPath
            activeEditingFile.name = getFileName(targetPath)
            activeEditingFile.ftype = getFileType(activeEditingFile.name)
        end
        notify("SAVE BERHASIL", msg, COLORS.success)
    else
        notify("SAVE GAGAL", msg, COLORS.danger)
    end
end)

-- POP-UP EXPORT STUDIO LITE TO FILE
local ExportOverlay = Instance.new("Frame", UI)
ExportOverlay.Name = "StudioLiteExportModal"
ExportOverlay.Size = UDim2.new(1, 0, 1, 0)
ExportOverlay.BackgroundColor3 = COLORS.overlay
ExportOverlay.BackgroundTransparency = COLORS.overlayTrans
ExportOverlay.BorderSizePixel = 0
ExportOverlay.ZIndex = 210
ExportOverlay.Visible = false

local ExportBox = Instance.new("Frame", ExportOverlay)
ExportBox.Size = UDim2.new(0, 304, 0, 286)
ExportBox.Position = UDim2.new(0.5, -152, 0.5, -143)
ExportBox.BackgroundColor3 = COLORS.panel
ExportBox.BorderSizePixel = 0
ExportBox.ClipsDescendants = true
ExportBox.ZIndex = 211
addCorner(ExportBox, 15)
addStroke(ExportBox, COLORS.line, 1.4, 0.14)

local ExportTitle = Instance.new("TextLabel", ExportBox)
ExportTitle.Size = UDim2.new(1, -20, 0, 16)
ExportTitle.Position = UDim2.new(0, 10, 0, 10)
ExportTitle.BackgroundTransparency = 1
ExportTitle.Text = "EXPORT STUDIO LITE -> FILE"
ExportTitle.TextColor3 = COLORS.text
ExportTitle.Font = Enum.Font.GothamBold
ExportTitle.TextSize = 9
ExportTitle.TextXAlignment = Enum.TextXAlignment.Left
ExportTitle.TextTruncate = Enum.TextTruncate.AtEnd
ExportTitle.ZIndex = 212

local ExportPathInput = Instance.new("TextBox", ExportBox)
ExportPathInput.Size = UDim2.new(1, -20, 0, 26)
ExportPathInput.Position = UDim2.new(0, 10, 0, 30)
ExportPathInput.BackgroundColor3 = COLORS.panelSoft
ExportPathInput.BorderSizePixel = 0
ExportPathInput.ClearTextOnFocus = false
ExportPathInput.Text = ""
ExportPathInput.PlaceholderText = "Path file tujuan..."
ExportPathInput.TextColor3 = COLORS.text
ExportPathInput.PlaceholderColor3 = COLORS.dim
ExportPathInput.Font = Enum.Font.GothamMedium
ExportPathInput.TextSize = 8
ExportPathInput.TextXAlignment = Enum.TextXAlignment.Left
ExportPathInput.ZIndex = 212
addCorner(ExportPathInput, 9)
addStroke(ExportPathInput, COLORS.line, 1, 0.35)

local ExportList = Instance.new("ScrollingFrame", ExportBox)
ExportList.Size = UDim2.new(1, -20, 0, 160)
ExportList.Position = UDim2.new(0, 10, 0, 62)
ExportList.BackgroundColor3 = COLORS.panelSoft
ExportList.BorderSizePixel = 0
ExportList.ScrollBarThickness = 3
ExportList.AutomaticCanvasSize = Enum.AutomaticSize.Y
ExportList.ZIndex = 212
addCorner(ExportList, 10)

local ExportListLayout = Instance.new("UIListLayout", ExportList)
ExportListLayout.Padding = UDim.new(0, 5)
ExportListLayout.SortOrder = Enum.SortOrder.LayoutOrder

local selectedExportContainer = nil

local ExportSaveBtn = Instance.new("TextButton", ExportBox)
ExportSaveBtn.Size = UDim2.new(0.62, -14, 0, 28)
ExportSaveBtn.Position = UDim2.new(0, 10, 1, -36)
ExportSaveBtn.BackgroundColor3 = COLORS.accent
ExportSaveBtn.BorderSizePixel = 0
ExportSaveBtn.Text = "SAVE TO FILE"
ExportSaveBtn.TextColor3 = COLORS.accentInk
ExportSaveBtn.Font = Enum.Font.GothamBold
ExportSaveBtn.TextSize = 8
ExportSaveBtn.TextTruncate = Enum.TextTruncate.AtEnd
ExportSaveBtn.ZIndex = 212
addCorner(ExportSaveBtn, 10)

local ExportCloseBtn = Instance.new("TextButton", ExportBox)
ExportCloseBtn.Size = UDim2.new(0.38, -10, 0, 28)
ExportCloseBtn.Position = UDim2.new(0.62, 4, 1, -36)
ExportCloseBtn.BackgroundColor3 = COLORS.panelRaised
ExportCloseBtn.BorderSizePixel = 0
ExportCloseBtn.Text = "TUTUP"
ExportCloseBtn.TextColor3 = COLORS.muted
ExportCloseBtn.Font = Enum.Font.GothamBold
ExportCloseBtn.TextSize = 8
ExportCloseBtn.TextTruncate = Enum.TextTruncate.AtEnd
ExportCloseBtn.ZIndex = 212
addCorner(ExportCloseBtn, 10)

local function refreshExportModal()
    for _, c in ipairs(ExportList:GetChildren()) do
        if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
    end
    selectedExportContainer = nil
    ExportPathInput.Text = ""

    local items = collectExportableContainers()
    if #items == 0 then
        local emptyMsg = Instance.new("TextLabel", ExportList)
        emptyMsg.Size = UDim2.new(1, -10, 0, 40)
        emptyMsg.BackgroundTransparency = 1
        emptyMsg.Text = "Belum ada container Studio Lite / riwayat source."
        emptyMsg.TextColor3 = COLORS.muted
        emptyMsg.Font = Enum.Font.GothamMedium
        emptyMsg.TextSize = 8
        emptyMsg.TextWrapped = true
        emptyMsg.ZIndex = 213
        return
    end

    for idx, entry in ipairs(items) do
        local rowBtn = Instance.new("TextButton", ExportList)
        rowBtn.Size = UDim2.new(1, -8, 0, 30)
        rowBtn.BackgroundColor3 = COLORS.panelRaised
        rowBtn.BorderSizePixel = 0
        rowBtn.Text = string.format("[%s] %s", entry.className, entry.name)
        rowBtn.TextColor3 = COLORS.text
        rowBtn.Font = Enum.Font.GothamBold
        rowBtn.TextSize = 8
        rowBtn.TextXAlignment = Enum.TextXAlignment.Left
        rowBtn.TextTruncate = Enum.TextTruncate.AtEnd
        rowBtn.ZIndex = 213
        addCorner(rowBtn, 9)
        addStroke(rowBtn, COLORS.line, 1, 0.35)

        local pad = Instance.new("UIPadding", rowBtn)
        pad.PaddingLeft = UDim.new(0, 8)
        pad.PaddingRight = UDim.new(0, 8)

        rowBtn.MouseButton1Click:Connect(function()
            selectedExportContainer = entry.container
            ExportPathInput.Text = entry.defaultPath
            for _, sib in ipairs(ExportList:GetChildren()) do
                if sib:IsA("TextButton") then
                    sib.BackgroundColor3 = COLORS.panelRaised
                    sib.TextColor3 = COLORS.text
                end
            end
            rowBtn.BackgroundColor3 = COLORS.accent
            rowBtn.TextColor3 = COLORS.accentInk
        end)

        if idx == 1 then
            selectedExportContainer = entry.container
            ExportPathInput.Text = entry.defaultPath
            rowBtn.BackgroundColor3 = COLORS.accent
            rowBtn.TextColor3 = COLORS.accentInk
        end
    end
end

ExportOpenClick.MouseButton1Click:Connect(function()
    refreshExportModal()
    ExportOverlay.Visible = true
end)

ExportCloseBtn.MouseButton1Click:Connect(function()
    ExportOverlay.Visible = false
end)

ExportSaveBtn.MouseButton1Click:Connect(function()
    if not selectedExportContainer or not selectedExportContainer.Parent then
        notify("EXPORT GAGAL", "Pilih container yang masih aktif di game.", COLORS.danger)
        return
    end

    local latestSrc = getLatestContainerSource(selectedExportContainer)
    if not latestSrc then
        notify("EXPORT GAGAL", "Kode Studio Lite tidak ditemukan.", COLORS.danger)
        return
    end

    _G.IKYY_RAW_SOURCES[selectedExportContainer] = latestSrc
    pcall(function() selectedExportContainer.Source = latestSrc end)
    injectStudioLiteUI(selectedExportContainer, nil, true, selectedExportContainer.Name)

    local targetPath = ExportPathInput.Text
    local ok, msg = writeFileSafe(targetPath, latestSrc)
    if ok then
        _G.IKYY_EXPORT_TARGETS[selectedExportContainer] = {
            path = targetPath,
            name = getFileName(targetPath),
            ftype = getFileType(getFileName(targetPath))
        }
        notify("EXPORT BERHASIL", msg, COLORS.success)
    else
        notify("EXPORT GAGAL", msg, COLORS.danger)
    end
end)

-- CARD BUILDER + EDIT + INSERT + SEARCH 1 (LIST FILE INTERNAL)
local totalLoaded = 0
local visibleCardCount = 0

local function buildFileCard(fileInfo)
    local card = Instance.new("Frame", Scroll)
    card.Name = "FileCard"
    card.Size = UDim2.new(1, 0, 0, 50)
    card.BackgroundColor3 = COLORS.panelSoft
    card.BorderSizePixel = 0
    card.ClipsDescendants = true
    addCorner(card, 11)
    addStroke(card, COLORS.line, 1, 0.35)

    local typeBadge = Instance.new("Frame", card)
    typeBadge.Size = UDim2.new(0, 34, 0, 17); typeBadge.Position = UDim2.new(0, 8, 0, 7)
    typeBadge.BackgroundColor3 = COLORS.panelRaised
    typeBadge.BorderSizePixel = 0
    typeBadge.ClipsDescendants = true
    addCorner(typeBadge, 7)
    addStroke(typeBadge, COLORS.line, 1, 0.35)

    local typeText = Instance.new("TextLabel", typeBadge)
    typeText.Size = UDim2.new(1, -4, 1, 0)
    typeText.Position = UDim2.new(0, 2, 0, 0)
    typeText.BackgroundTransparency = 1
    typeText.Text = fileInfo.ftype
    typeText.TextColor3 = COLORS.text
    typeText.Font = Enum.Font.GothamBold; typeText.TextSize = 7
    typeText.TextTruncate = Enum.TextTruncate.AtEnd

    local nameLbl = Instance.new("TextLabel", card)
    nameLbl.Size = UDim2.new(1, -148, 0, 15); nameLbl.Position = UDim2.new(0, 47, 0, 6)
    nameLbl.BackgroundTransparency = 1; nameLbl.Text = fileInfo.name
    nameLbl.TextColor3 = COLORS.text; nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 9; nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

    local pathLbl = Instance.new("TextLabel", card)
    pathLbl.Size = UDim2.new(1, -148, 0, 14); pathLbl.Position = UDim2.new(0, 47, 0, 24)
    pathLbl.BackgroundTransparency = 1; pathLbl.Text = fileInfo.path
    pathLbl.TextColor3 = COLORS.dim; pathLbl.Font = Enum.Font.GothamMedium
    pathLbl.TextSize = 7; pathLbl.TextXAlignment = Enum.TextXAlignment.Left
    pathLbl.TextTruncate = Enum.TextTruncate.AtEnd

    local editFrame = Instance.new("Frame", card)
    editFrame.Size = UDim2.new(0, 40, 0, 26); editFrame.Position = UDim2.new(1, -100, 0.5, -13)
    editFrame.BackgroundColor3 = COLORS.panelRaised
    editFrame.BorderSizePixel = 0
    editFrame.ClipsDescendants = true
    addCorner(editFrame, 9)
    addStroke(editFrame, COLORS.line, 1, 0.35)

    local editBtn = Instance.new("TextButton", editFrame)
    editBtn.Size = UDim2.new(1, 0, 1, 0)
    editBtn.BackgroundTransparency = 1
    editBtn.Text = "EDIT"
    editBtn.TextColor3 = COLORS.text
    editBtn.Font = Enum.Font.GothamBold
    editBtn.TextSize = 8
    editBtn.TextTruncate = Enum.TextTruncate.AtEnd

    editBtn.MouseButton1Click:Connect(function()
        openFileEditor(fileInfo)
    end)

    local insertFrame = Instance.new("Frame", card)
    insertFrame.Size = UDim2.new(0, 50, 0, 26); insertFrame.Position = UDim2.new(1, -56, 0.5, -13)
    insertFrame.BackgroundColor3 = COLORS.accent
    insertFrame.BorderSizePixel = 0
    insertFrame.ClipsDescendants = true
    addCorner(insertFrame, 9)

    local insertText = Instance.new("TextLabel", insertFrame)
    insertText.Size = UDim2.new(1, -4, 1, 0)
    insertText.Position = UDim2.new(0, 2, 0, 0)
    insertText.BackgroundTransparency = 1; insertText.Text = "INSERT"
    insertText.TextColor3 = COLORS.accentInk
    insertText.Font = Enum.Font.GothamBold; insertText.TextSize = 8
    insertText.TextTruncate = Enum.TextTruncate.AtEnd

    local insertBtn = Instance.new("TextButton", insertFrame)
    insertBtn.Size = UDim2.new(1, 0, 1, 0)
    insertBtn.BackgroundTransparency = 1
    insertBtn.Text = ""

    insertBtn.MouseButton1Click:Connect(function()
        if insertText.Text == "LOADING" then return end
        promptContainerType(fileInfo, function(chosenClass)
            if not chosenClass then return end

            insertText.Text = "LOADING"
            insertFrame.BackgroundColor3 = COLORS.panelRaised
            insertText.TextColor3 = COLORS.text

            task.spawn(function()
                local ok, msg = loadFileAsType(fileInfo, chosenClass)
                if ok then
                    insertText.Text = "DONE"
                    insertFrame.BackgroundColor3 = COLORS.success
                    insertText.TextColor3 = COLORS.accentInk
                    totalLoaded = totalLoaded + 1
                    StatsText.Text = string.format("DARK WHITE  |  Shown: %d/%d  |  Loaded: %d", visibleCardCount, #scannedAllFiles, totalLoaded)
                    notify("IMPORT BERHASIL", stripExtension(fileInfo.name) .. " -> " .. msg, COLORS.success)
                else
                    insertText.Text = "FAIL"
                    insertFrame.BackgroundColor3 = COLORS.panelRaised
                    insertText.TextColor3 = COLORS.danger
                    notify("IMPORT GAGAL", msg, COLORS.danger)
                end
                task.wait(2)
                insertText.Text = "INSERT"
                insertFrame.BackgroundColor3 = COLORS.accent
                insertText.TextColor3 = COLORS.accentInk
            end)
        end)
    end)
end

local function renderFilteredList()
    for _, c in ipairs(Scroll:GetChildren()) do
        if c:IsA("Frame") and c ~= EmptyFrame then c:Destroy() end
    end

    local query = string.lower((SearchInput.Text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    local matched = {}
    for _, f in ipairs(scannedAllFiles) do
        if query == ""
            or string.find(string.lower(f.name), query, 1, true)
            or string.find(string.lower(f.path), query, 1, true)
            or string.find(string.lower(f.ftype), query, 1, true) then
            table.insert(matched, f)
        end
    end

    visibleCardCount = #matched
    for _, f in ipairs(matched) do
        buildFileCard(f)
    end

    if #matched == 0 then
        EmptyFrame.Visible = true
        if #scannedAllFiles == 0 then
            EmptyLabel.Text = "Belum ada file ditemukan di folder ikyy.\nTekan 'REFRESH ALL FILES' untuk memuat ulang."
            EmptyCaption.Text = "DELTA -> DELTA -> WORKSPACE -> IKYY  /  iOS ALL FILES"
        else
            EmptyLabel.Text = "Tidak ada file cocok dengan pencarian:\n'" .. SearchInput.Text .. "'"
            EmptyCaption.Text = "INTERNAL FILE SEARCH  /  0 MATCHES"
        end
    else
        EmptyFrame.Visible = false
    end

    if Content.Visible then
        StatsText.Text = string.format("DARK WHITE  |  %s  |  Files: %d", activeScanSource, #scannedAllFiles)
    end
end

-- SWITCH TABS
local function switchTab(tabName)
    local isFiles = (tabName == "FILES")
    Content.Visible = isFiles
    FishingPage.Visible = not isFiles

    FilesTabBtn.BackgroundColor3 = isFiles and COLORS.accent or COLORS.panelSoft
    FilesTabBtn.TextColor3 = isFiles and COLORS.accentInk or COLORS.text

    FishingTabBtn.BackgroundColor3 = (not isFiles) and COLORS.accent or COLORS.panelSoft
    FishingTabBtn.TextColor3 = (not isFiles) and COLORS.accentInk or COLORS.text

    if isFiles then
        renderFilteredList()
    else
        refreshFishingButtons()
        StatsText.Text = string.format("FISHING  |  CPS: %.1f  |  Caught: %d", FishState.CyclesPerSecond, FishState.CaughtSignal)
    end
end

FilesTabBtn.MouseButton1Click:Connect(function() switchTab("FILES") end)
FishingTabBtn.MouseButton1Click:Connect(function() switchTab("FISHING") end)

RunService.Heartbeat:Connect(function()
    if not UI.Parent then return end
    if FishingPage.Visible then
        FishTelemetryLabel.Text = string.format(
            "CPS: %.1f | Avg: %.2f ms\nCaught: %d | Status: %s",
            FishState.CyclesPerSecond,
            FishState.AvgCycleMs,
            FishState.CaughtSignal,
            FishState.LastStatus
        )
        if not fishBoxCast:IsFocused() then
            fishBoxCast.Text = tostring(FishConfig.CastDelay or 0)
        end
        if not fishBoxReel:IsFocused() then
            fishBoxReel.Text = tostring(FishConfig.ReelInterval or 0)
        end
        if not fishBoxCycle:IsFocused() then
            fishBoxCycle.Text = tostring(FishConfig.CycleDelay or 0)
        end
        StatsText.Text = string.format(
            "FISHING  |  CPS: %.1f  |  Caught: %d",
            FishState.CyclesPerSecond,
            FishState.CaughtSignal
        )
    end
end)

SearchInput:GetPropertyChangedSignal("Text"):Connect(renderFilteredList)

ClearSearchBtn.MouseButton1Click:Connect(function()
    SearchInput.Text = ""
    renderFilteredList()
end)

local isScanning = false
local function runScan(showToast)
    if isScanning then return end
    isScanning = true
    ScanText.Text = "SCANNING..."

    task.spawn(function()
        scannedAllFiles = scanIkyyAllFiles()
        renderFilteredList()

        ScanText.Text = "REFRESH ALL FILES"
        isScanning = false

        if showToast then
            if #scannedAllFiles == 0 then
                notify("SCAN KOSONG", "Tidak ada file ditemukan (" .. activeScanSource .. ").", COLORS.warn)
            else
                notify("SCAN SELESAI", #scannedAllFiles .. " file ditemukan", COLORS.text)
            end
        end
    end)
end

ScanClick.MouseButton1Click:Connect(function()
    totalLoaded = 0
    runScan(true)
end)

-- AUTO SCAN OTOMATIS SAAT DIMUAT (TANPA KLIK SCAN)
runScan(false)
print("⚡ IKYY PROJECT IMPORTER v4.13 loaded | Fishing Engine + CPS + NoVisual")
