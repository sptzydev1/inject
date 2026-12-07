--[[
    ╔══════════════════════════════════════════════════════════════════════╗
    ║   BY ZAA PROJECT IMPORTER v4.1 - All Format + Type Picker + SL UI  ║
    ║   Added: Export / Save Back from Studio Lite Editor to File          ║
    ║   © BY ZAA PROJECT — All Rights Reserved                           ║
    ╚══════════════════════════════════════════════════════════════════════╝
]]

if not game:IsLoaded() then game.Loaded:Wait() end

-- ═══════════════════════════════════════════════════════════════════════
-- SERVICES & UTILITIES
-- ═══════════════════════════════════════════════════════════════════════
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local CoreDest = pcall(function() return CoreGui.Name end) and CoreGui or LocalPlayer:WaitForChild("PlayerGui")

_G.ZAA_RAW_SOURCES = _G.ZAA_RAW_SOURCES or {}
_G.ZAA_EXPORT_TARGETS = _G.ZAA_EXPORT_TARGETS or {}

local ICONS = {
    PACKAGE        = "https://img.icons8.com/material-rounded/50/FFFFFF/package.png",
    SEARCH         = "https://img.icons8.com/material-rounded/50/FFFFFF/search.png",
    CLOSE          = "https://img.icons8.com/ios-filled/50/FFFFFF/x.png",
    MINIMIZE       = "https://img.icons8.com/material-rounded/50/FFFFFF/minus.png",
    CHEVRON_RIGHT  = "https://img.icons8.com/material-rounded/50/FFFFFF/chevron-right.png",
    CHEVRON_LEFT   = "https://img.icons8.com/material-rounded/50/FFFFFF/chevron-left.png",
    BELL           = "https://img.icons8.com/ios-filled/50/FFFFFF/bell.png",
    FILE           = "https://img.icons8.com/material-rounded/50/FFFFFF/file.png",
    DOWNLOAD       = "https://img.icons8.com/material-rounded/50/FFFFFF/download.png",
    CHECK          = "https://img.icons8.com/material-rounded/50/FFFFFF/checkmark.png",
    ALERT          = "https://img.icons8.com/material-rounded/50/FFFFFF/error.png",
    FOLDER         = "https://img.icons8.com/material-rounded/50/FFFFFF/opened-folder.png",
    REFRESH        = "https://img.icons8.com/material-rounded/50/FFFFFF/synchronize.png"
}

local ICON_FALLBACKS = {
    PACKAGE        = "rbxassetid://10709791437",
    SEARCH         = "rbxassetid://10709796118",
    CLOSE          = "rbxassetid://10709790644",
    MINIMIZE       = "rbxassetid://10709790387",
    CHEVRON_RIGHT  = "rbxassetid://10709782525",
    CHEVRON_LEFT   = "rbxassetid://10709782230",
    BELL           = "rbxassetid://10709791160",
    FILE           = "rbxassetid://10709790948",
    DOWNLOAD       = "rbxassetid://10709791283",
    CHECK          = "rbxassetid://10709790240",
    ALERT          = "rbxassetid://10709790520",
    FOLDER         = "rbxassetid://10709790172",
    REFRESH        = "rbxassetid://10709793382"
}

local function httpRequest(url, method, headers, data)
    method = method or "GET"
    headers = headers or {}
    headers["User-Agent"] = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"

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
            local filePath = "zaa_project_icon_" .. string.lower(name) .. ".png"
            local wrote = pcall(writefile, filePath, body)
            if wrote then
                local ok, asset = pcall(assetLoader, filePath)
                if ok and asset then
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
    _G.ZAA_EXPORT_TARGETS[container] = {
        path = fileInfo.path,
        name = fileInfo.name,
        ftype = fileInfo.ftype
    }
end

local function propagateExportMeta(root, fileInfo)
    if not root or not fileInfo then return end
    if root:IsA("LuaSourceContainer") then
        attachExportMeta(root, fileInfo)
    end
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("LuaSourceContainer") then
            attachExportMeta(d, fileInfo)
        end
    end
end

local function getLatestContainerSource(scr)
    if not scr then return nil end

    local tb = scr:FindFirstChild("SL_CodeTextBox", true)
    if tb and type(tb.Text) == "string" and #tb.Text > 0 then
        if not tb.Text:match("^%-%- %[ZAA WARNING%] Source terlalu panjang") then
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

    if _G.ZAA_RAW_SOURCES[scr] and #_G.ZAA_RAW_SOURCES[scr] > 0 then
        return _G.ZAA_RAW_SOURCES[scr]:gsub("%z+$", "")
    end

    local propSrc = nil
    pcall(function() propSrc = scr.Source end)
    if type(propSrc) == "string" and #propSrc > 0 then
        return propSrc:gsub("%z+$", "")
    end

    return nil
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
    return true, "Tersimpan ke " .. path
end

local function collectExportableContainers()
    local items = {}
    local seen = {}

    local function tryAdd(inst)
        if not inst or seen[inst] then return end
        local hasSL = inst:FindFirstChild("SL_CodeTextBox", true) ~= nil or inst:FindFirstChild("SL_1ReadOnly", true) ~= nil
        local hasMeta = _G.ZAA_EXPORT_TARGETS[inst] ~= nil
        local hasRaw = _G.ZAA_RAW_SOURCES[inst] ~= nil
        if inst:IsA("LuaSourceContainer") and (hasSL or hasMeta or hasRaw) then
            seen[inst] = true
            local meta = _G.ZAA_EXPORT_TARGETS[inst]
            local defaultPath = (meta and meta.path) or ("workspace/exported_" .. inst.Name .. ".lua")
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

    for inst in pairs(_G.ZAA_EXPORT_TARGETS) do
        if typeof(inst) == "Instance" and inst.Parent then
            tryAdd(inst)
        end
    end

    for inst in pairs(_G.ZAA_RAW_SOURCES) do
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
local function injectStudioLiteUI(scr, sourceMap)
    if not scr:IsA("LuaSourceContainer") then return false end
    local path = scr.ClassName .. ":" .. scr.Name
    local realSource = sourceMap and sourceMap[path]
    if not realSource then pcall(function() realSource = scr.Source end) end
    if realSource and #realSource > 0 then
        realSource = realSource:gsub("%z+$", "")
    else
        realSource = "-- [ZAA PROJECT] Source tidak ditemukan."
    end

    _G.ZAA_RAW_SOURCES[scr] = realSource

    local UI_TEXT = realSource
    if #UI_TEXT > 150000 then
        UI_TEXT = "-- [ZAA WARNING] Source terlalu panjang.\n\n" .. string.sub(UI_TEXT, 1, 150000) .. "\n\n... [TERPOTONG]"
    end

    local existingTB = scr:FindFirstChild("SL_CodeTextBox")
    if existingTB then
        existingTB.Text = UI_TEXT
        if scr.ClassName == "ModuleScript" then
            local ro = scr:FindFirstChild("SL_1ReadOnly")
            if ro then ro.ContentText = UI_TEXT; ro.Text = UI_TEXT end
        end
        return true
    end

    if not serverFuncs then return false end
    local map = {
        Script = "InsertScriptScript",
        LocalScript = "InsertLocalScriptLocalScript",
        ModuleScript = "InsertModuleScriptModuleScript"
    }
    local assetName = map[scr.ClassName]
    if not assetName then return false end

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
    if not SL_CACHE[assetName] then return false end

    local injected = false
    pcall(function()
        for _, c in ipairs(SL_CACHE[assetName]) do c:Clone().Parent = scr end
        local tb = scr:FindFirstChild("SL_CodeTextBox")
        if tb then
            tb.Text = UI_TEXT
            if scr.ClassName == "ModuleScript" then
                local ro = scr:FindFirstChild("SL_1ReadOnly")
                if ro then ro.ContentText = UI_TEXT; ro.Text = UI_TEXT end
            end
        end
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
    _G.ZAA_RAW_SOURCES[container] = srcText
    return container
end

local function convertContainerType(oldScr, targetClass, sourceMap)
    local srcText = getLatestContainerSource(oldScr)
    srcText = (srcText and #srcText > 0) and srcText:gsub("%z+$", "") or "-- [ZAA PROJECT] Source kosong."
    local meta = _G.ZAA_EXPORT_TARGETS[oldScr]

    if oldScr.ClassName == targetClass then
        injectStudioLiteUI(oldScr, sourceMap)
        return oldScr
    end

    local parent = oldScr.Parent
    local name = oldScr.Name
    local newScr = createContainerWithSource(targetClass, name, srcText)
    if meta then
        _G.ZAA_EXPORT_TARGETS[newScr] = meta
    end
    newScr.Parent = parent
    oldScr:Destroy()
    injectStudioLiteUI(newScr, sourceMap)
    return newScr
end

local function convertAndInjectHierarchy(root, targetClass, sourceMap, fileInfo)
    if not root then return 0 end
    local containers = {}
    if root:IsA("LuaSourceContainer") then table.insert(containers, root) end
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("LuaSourceContainer") then table.insert(containers, d) end
    end

    local count = 0
    for _, scr in ipairs(containers) do
        if scr.Parent then
            if fileInfo then attachExportMeta(scr, fileInfo) end
            convertContainerType(scr, targetClass, sourceMap)
            count = count + 1
            task.wait(0.02)
        end
    end
    return count
end

local function safeReadFile(p)
    if not readfile then return nil end
    local ok, d = pcall(readfile, p)
    return ok and d or nil
end

local function stripExtension(fileName)
    local base = fileName:match("^(.-)%.[^%.]+$")
    return (base and #base > 0) and base or fileName
end

local function loadFileAsType(fileInfo, targetClass)
    local data = safeReadFile(fileInfo.path)
    if not data or #data == 0 then return false, "readfile gagal" end

    local sourceMap = {}
    local okSrc, sources = pcall(parseRBXMForSources, data)
    if okSrc and sources then sourceMap = sources end

    local loadedObjects = nil
    if getcustomasset then
        local ok1, aid = pcall(getcustomasset, fileInfo.path)
        if ok1 and aid then
            local ok2, objs = pcall(function() return game:GetObjects(aid) end)
            if ok2 and objs and #objs > 0 then loadedObjects = objs end
        end
    end
    if not loadedObjects then
        local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
        if ok3 and o3 and #o3 > 0 then loadedObjects = o3 end
    end

    local totalContainers = 0
    if loadedObjects then
        for _, obj in ipairs(loadedObjects) do
            pcall(function()
                obj.Parent = workspace
                propagateExportMeta(obj, fileInfo)
                totalContainers = totalContainers + convertAndInjectHierarchy(obj, targetClass, sourceMap, fileInfo)
            end)
        end
        if totalContainers == 0 then
            local fallbackSrc = data:gsub("%z+$", "")
            local scr = createContainerWithSource(targetClass, stripExtension(fileInfo.name), fallbackSrc)
            attachExportMeta(scr, fileInfo)
            scr.Parent = workspace
            injectStudioLiteUI(scr, sourceMap)
            totalContainers = 1
        end
        return true, string.format("%s (%d LuaSourceContainer UI injected)", targetClass, totalContainers)
    end

    local rawSrc = data:gsub("%z+$", "")
    if #rawSrc == 0 then rawSrc = "-- [ZAA PROJECT] File kosong: " .. fileInfo.name end
    local container = createContainerWithSource(targetClass, stripExtension(fileInfo.name), rawSrc)
    attachExportMeta(container, fileInfo)
    container.Parent = workspace
    injectStudioLiteUI(container, sourceMap)
    return true, string.format("%s UI injected", targetClass)
end

-- ═══════════════════════════════════════════════════════════════════════
-- ALL FORMAT FILE SCANNER
-- ═══════════════════════════════════════════════════════════════════════
local function safeListFiles(p)
    if not listfiles then return nil end
    local ok, f = pcall(listfiles, p)
    return ok and f or nil
end

local function getFileName(p)
    return p:match("([^/\\]+)$") or p
end

local function getFileType(n)
    local ext = n:match("%.([%w_]+)$")
    if ext then return string.upper(ext) end
    return "FILE"
end

local function looksFolder(p)
    return not getFileName(p):match("%.[%a%d]+")
end

local SCAN_PATHS = {
    "workspace",
    "Delta/workspace",
    "delta/workspace",
    "Android/Delta/workspace",
    "/sdcard/Delta/workspace",
    "/sdcard/Android/Delta/workspace",
    "../workspace",
    ".",
    ""
}

local function scanDeep(folder, depth, results, seen)
    if depth > 4 or seen[folder] then return end
    seen[folder] = true
    local list = safeListFiles(folder)
    if not list then return end
    for _, path in ipairs(list) do
        local name = getFileName(path)
        if not seen[path] then
            if looksFolder(path) then
                scanDeep(path, depth + 1, results, seen)
            else
                seen[path] = true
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

local function scanAll()
    local results, seen = {}, {}
    for _, p in ipairs(SCAN_PATHS) do
        if safeListFiles(p) then scanDeep(p, 0, results, seen) end
    end
    return results
end

-- ═══════════════════════════════════════════════════════════════════════
-- UI CREATION (NEON GLASS + POLISHED IMPORTER WORKSPACE)
-- ═══════════════════════════════════════════════════════════════════════
if CoreDest:FindFirstChild("ZaaProjectImporterUI") then CoreDest:FindFirstChild("ZaaProjectImporterUI"):Destroy() end

local UI = Instance.new("ScreenGui", CoreDest)
UI.Name = "ZaaProjectImporterUI"; UI.ResetOnSpawn = false; UI.DisplayOrder = 100; UI.IgnoreGuiInset = true

local COLORS = {
    ink = Color3.fromRGB(6, 6, 10),
    shell = Color3.fromRGB(11, 11, 17),
    panel = Color3.fromRGB(16, 16, 26),
    panelSoft = Color3.fromRGB(24, 24, 38),
    panelRaised = Color3.fromRGB(36, 36, 56),
    line = Color3.fromRGB(60, 60, 100),
    text = Color3.fromRGB(240, 238, 255),
    muted = Color3.fromRGB(160, 155, 200),
    dim = Color3.fromRGB(100, 95, 145),
    cyan = Color3.fromRGB(100, 200, 255),
    blue = Color3.fromRGB(120, 100, 255),
    violet = Color3.fromRGB(180, 100, 255),
    green = Color3.fromRGB(80, 220, 140),
    red = Color3.fromRGB(255, 80, 100),
    amber = Color3.fromRGB(255, 190, 60)
}

local function addCorner(parent, radius)
    local corner = Instance.new("UICorner", parent)
    corner.CornerRadius = UDim.new(0, radius or 10)
    return corner
end

local function addStroke(parent, color, thickness, transparency)
    local stroke = Instance.new("UIStroke", parent)
    stroke.Color = color or COLORS.line
    stroke.Thickness = thickness or 1
    stroke.Transparency = transparency or 0
    return stroke
end

local function addGradient(parent, colors, rotation)
    local gradient = Instance.new("UIGradient", parent)
    gradient.Color = ColorSequence.new(colors)
    gradient.Rotation = rotation or 0
    return gradient
end

local AnimatedGradients = {}

local function registerGradientAnimation(gradient, speed, mode)
    table.insert(AnimatedGradients, {
        Gradient = gradient,
        Speed = speed or 60,
        Mode = mode or "rotate",
        Direction = 1
    })
end

RunService.RenderStepped:Connect(function(deltaTime)
    for _, anim in ipairs(AnimatedGradients) do
        if anim.Gradient and anim.Gradient.Parent then
            if anim.Mode == "rotate" then
                anim.Gradient.Rotation = (anim.Gradient.Rotation + (anim.Speed * deltaTime)) % 360
            elseif anim.Mode == "shift" then
                local currentX = anim.Gradient.Offset.X
                local newX = currentX + (anim.Speed * deltaTime * anim.Direction)
                if newX > 0.55 then
                    newX = 0.55
                    anim.Direction = -1
                elseif newX < -0.55 then
                    newX = -0.55
                    anim.Direction = 1
                end
                anim.Gradient.Offset = Vector2.new(newX, anim.Gradient.Offset.Y)
            end
        end
    end
end)

-- FLOATING TOGGLE BUTTON
local ToggleFrame = Instance.new("Frame", UI)
ToggleFrame.Name = "ToggleFrame"
ToggleFrame.Size = UDim2.new(0, 48, 0, 48)
ToggleFrame.Position = UDim2.new(0, 18, 0.5, -24)
ToggleFrame.BackgroundColor3 = COLORS.panel
ToggleFrame.BackgroundTransparency = 0.04
ToggleFrame.BorderSizePixel = 0
ToggleFrame.Active = true

addCorner(ToggleFrame, 18)

local ToggleGrad = addGradient(ToggleFrame, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 10, 80)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 40, 180)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 80, 200))
}, 45)
registerGradientAnimation(ToggleGrad, 25, "rotate")

addStroke(ToggleFrame, COLORS.cyan, 2, 0.05)

local ToggleIcon = Instance.new("ImageLabel", ToggleFrame)
ToggleIcon.Size = UDim2.new(0, 22, 0, 22)
ToggleIcon.Position = UDim2.new(0.5, -11, 0.5, -11)
ToggleIcon.BackgroundTransparency = 1
ToggleIcon.Image = getIcon("CHEVRON_RIGHT")
ToggleIcon.ImageColor3 = COLORS.text

local ToggleBtn = Instance.new("TextButton", ToggleFrame)
ToggleBtn.Size = UDim2.new(1, 0, 1, 0)
ToggleBtn.BackgroundTransparency = 1
ToggleBtn.Text = ""

local tDragToggle, tDragStart, tStartPos
ToggleFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tDragToggle = true; tDragStart = input.Position; tStartPos = ToggleFrame.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if tDragToggle and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - tDragStart
        ToggleFrame.Position = UDim2.new(tStartPos.X.Scale, tStartPos.X.Offset + delta.X, tStartPos.Y.Scale, tStartPos.Y.Offset + delta.Y)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tDragToggle = false
    end
end)

-- MAIN CONTAINER
local Main = Instance.new("Frame", UI)
Main.Name = "MainFrame"
Main.Size = UDim2.new(0, 400, 0, 488)
Main.Position = UDim2.new(0.5, -200, 0.5, -244)
Main.BackgroundColor3 = COLORS.shell
Main.BackgroundTransparency = 0.02
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Visible = true

addCorner(Main, 18)
addStroke(Main, COLORS.violet, 1.8, 0.1)

local MainGlow = addGradient(Main, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(12, 6, 35)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(8, 8, 18)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(4, 16, 32))
}, 135)
registerGradientAnimation(MainGlow, 0.18, "shift")

-- TITLE BAR
local TitleBar = Instance.new("Frame", Main)
TitleBar.Size = UDim2.new(1, 0, 0, 78)
TitleBar.BackgroundColor3 = COLORS.panel
TitleBar.BorderSizePixel = 0

local TitleGrad = addGradient(TitleBar, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(8, 5, 20)),
    ColorSequenceKeypoint.new(0.45, Color3.fromRGB(40, 20, 90)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 60, 120))
})
registerGradientAnimation(TitleGrad, 0.45, "shift")

local HeaderLine = Instance.new("Frame", TitleBar)
HeaderLine.Size = UDim2.new(1, 0, 0, 2)
HeaderLine.Position = UDim2.new(0, 0, 1, -2)
HeaderLine.BackgroundColor3 = COLORS.cyan
HeaderLine.BorderSizePixel = 0
addGradient(HeaderLine, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 0, 80)),
    ColorSequenceKeypoint.new(0.35, Color3.fromRGB(100, 200, 255)),
    ColorSequenceKeypoint.new(0.65, Color3.fromRGB(180, 80, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 0, 80))
})

local TitleIcon = Instance.new("ImageLabel", TitleBar)
TitleIcon.Size = UDim2.new(0, 24, 0, 24)
TitleIcon.Position = UDim2.new(0, 14, 0, 14)
TitleIcon.BackgroundColor3 = COLORS.blue
TitleIcon.BackgroundTransparency = 0.18
addCorner(TitleIcon, 8)
TitleIcon.Image = getIcon("PACKAGE")
TitleIcon.ImageColor3 = COLORS.text

local TitleText = Instance.new("TextLabel", TitleBar)
TitleText.Size = UDim2.new(1, -170, 0, 22)
TitleText.Position = UDim2.new(0, 48, 0, 10)
TitleText.BackgroundTransparency = 1
TitleText.Text = "BY ZAA PROJECT"
TitleText.TextColor3 = COLORS.text
TitleText.Font = Enum.Font.GothamBold
TitleText.TextSize = 16
TitleText.TextXAlignment = Enum.TextXAlignment.Left

local TitleSubtitle = Instance.new("TextLabel", TitleBar)
TitleSubtitle.Size = UDim2.new(1, -170, 0, 16)
TitleSubtitle.Position = UDim2.new(0, 48, 0, 35)
TitleSubtitle.BackgroundTransparency = 1
TitleSubtitle.Text = "ALL FORMAT  •  TYPE PICKER  •  EXPORT SL"
TitleSubtitle.TextColor3 = COLORS.muted
TitleSubtitle.Font = Enum.Font.GothamMedium
TitleSubtitle.TextSize = 9
TitleSubtitle.TextXAlignment = Enum.TextXAlignment.Left

-- AVATAR THUMBNAIL
local AvatarFrame = Instance.new("Frame", TitleBar)
AvatarFrame.Name = "AvatarFrame"
AvatarFrame.Size = UDim2.new(0, 38, 0, 38)
AvatarFrame.Position = UDim2.new(1, -204, 0, 20)
AvatarFrame.BackgroundColor3 = Color3.fromRGB(20, 14, 50)
AvatarFrame.BorderSizePixel = 0
addCorner(AvatarFrame, 19)
addStroke(AvatarFrame, COLORS.violet, 2, 0.05)

local AvatarImg = Instance.new("ImageLabel", AvatarFrame)
AvatarImg.Name = "AvatarImg"
AvatarImg.Size = UDim2.new(1, -4, 1, -4)
AvatarImg.Position = UDim2.new(0, 2, 0, 2)
AvatarImg.BackgroundTransparency = 1
AvatarImg.ScaleType = Enum.ScaleType.Crop
AvatarImg.Image = ""
addCorner(AvatarImg, 17)

local AvatarPlaceholder = Instance.new("ImageLabel", AvatarFrame)
AvatarPlaceholder.Name = "Placeholder"
AvatarPlaceholder.Size = UDim2.new(0, 18, 0, 18)
AvatarPlaceholder.Position = UDim2.new(0.5, -9, 0.5, -9)
AvatarPlaceholder.BackgroundTransparency = 1
AvatarPlaceholder.Image = getIcon("PACKAGE")
AvatarPlaceholder.ImageColor3 = COLORS.dim

task.spawn(function()
    local ok, userId = pcall(function()
        return Players:GetUserIdFromNameAsync(LocalPlayer.Name)
    end)
    if ok and userId then
        AvatarImg.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId) .. "&w=150&h=150"
        AvatarPlaceholder.Visible = false
    end
end)

-- USER CHIP
local UserChip = Instance.new("Frame", TitleBar)
UserChip.Size = UDim2.new(0, 110, 0, 26)
UserChip.Position = UDim2.new(1, -160, 0, 26)
UserChip.BackgroundColor3 = Color3.fromRGB(30, 20, 60)
UserChip.BorderSizePixel = 0
addCorner(UserChip, 9)
addStroke(UserChip, COLORS.cyan, 1, 0.3)

local UserDot = Instance.new("Frame", UserChip)
UserDot.Size = UDim2.new(0, 7, 0, 7)
UserDot.Position = UDim2.new(0, 9, 0.5, -3.5)
UserDot.BackgroundColor3 = COLORS.green
UserDot.BorderSizePixel = 0
addCorner(UserDot, 4)

local UserText = Instance.new("TextLabel", UserChip)
UserText.Size = UDim2.new(1, -22, 1, 0)
UserText.Position = UDim2.new(0, 20, 0, 0)
UserText.BackgroundTransparency = 1
UserText.Text = LocalPlayer.Name
UserText.TextColor3 = COLORS.text
UserText.Font = Enum.Font.GothamBold
UserText.TextSize = 9
UserText.TextXAlignment = Enum.TextXAlignment.Left

-- CLOSE BUTTON
local CloseBtn = Instance.new("Frame", TitleBar)
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.Position = UDim2.new(1, -34, 0, 38)
CloseBtn.BackgroundColor3 = Color3.fromRGB(54, 54, 60)
addCorner(CloseBtn, 8)
addStroke(CloseBtn, COLORS.red, 1, 0.45)

local CloseIcon = Instance.new("ImageLabel", CloseBtn)
CloseIcon.Size = UDim2.new(0, 13, 0, 13)
CloseIcon.Position = UDim2.new(0.5, -6.5, 0.5, -6.5)
CloseIcon.BackgroundTransparency = 1
CloseIcon.Image = getIcon("CLOSE")
CloseIcon.ImageColor3 = COLORS.text

local CloseClick = Instance.new("TextButton", CloseBtn)
CloseClick.Size = UDim2.new(1, 0, 1, 0)
CloseClick.BackgroundTransparency = 1
CloseClick.Text = ""

-- MINIMIZE BUTTON
local MinBtn = Instance.new("Frame", TitleBar)
MinBtn.Size = UDim2.new(0, 26, 0, 26)
MinBtn.Position = UDim2.new(1, -66, 0, 38)
MinBtn.BackgroundColor3 = Color3.fromRGB(42, 42, 48)
addCorner(MinBtn, 8)
addStroke(MinBtn, COLORS.cyan, 1, 0.5)

local MinIcon = Instance.new("ImageLabel", MinBtn)
MinIcon.Size = UDim2.new(0, 13, 0, 13)
MinIcon.Position = UDim2.new(0.5, -6.5, 0.5, -6.5)
MinIcon.BackgroundTransparency = 1
MinIcon.Image = getIcon("MINIMIZE")
MinIcon.ImageColor3 = COLORS.text

local MinClick = Instance.new("TextButton", MinBtn)
MinClick.Size = UDim2.new(1, 0, 1, 0)
MinClick.BackgroundTransparency = 1
MinClick.Text = ""

-- Dragging System Main UI
local dragToggle, dragStart, startPos
TitleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragToggle = true; dragStart = input.Position; startPos = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragToggle and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragToggle = false end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    Main.Visible = not Main.Visible
    ToggleIcon.Image = Main.Visible and getIcon("CHEVRON_RIGHT") or getIcon("CHEVRON_LEFT")
end)

-- IMPORT FILE CONTENT AREA
local Content = Instance.new("Frame", Main)
Content.Name = "ImportFilePage"
Content.Size = UDim2.new(1, -24, 1, -134)
Content.Position = UDim2.new(0, 12, 0, 88)
Content.BackgroundColor3 = COLORS.panel
Content.BorderSizePixel = 0
addCorner(Content, 13)
addStroke(Content, COLORS.line, 1, 0.25)

-- SCAN & EXPORT BUTTONS
local ScanBtn = Instance.new("Frame", Content)
ScanBtn.Size = UDim2.new(0.58, -14, 0, 44)
ScanBtn.Position = UDim2.new(0, 10, 0, 12)
ScanBtn.BackgroundColor3 = COLORS.blue
addCorner(ScanBtn, 11)

local ScanGrad = addGradient(ScanBtn, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 5, 60)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(70, 30, 180)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 120, 220))
})
registerGradientAnimation(ScanGrad, 20, "shift")
addStroke(ScanBtn, COLORS.cyan, 1, 0.25)

local ScanIcon = Instance.new("ImageLabel", ScanBtn)
ScanIcon.Size = UDim2.new(0, 16, 0, 16)
ScanIcon.Position = UDim2.new(0, 12, 0.5, -8)
ScanIcon.BackgroundTransparency = 1
ScanIcon.Image = getIcon("SEARCH")
ScanIcon.ImageColor3 = COLORS.text

local ScanText = Instance.new("TextLabel", ScanBtn)
ScanText.Size = UDim2.new(1, -34, 1, 0)
ScanText.Position = UDim2.new(0, 32, 0, 0)
ScanText.BackgroundTransparency = 1
ScanText.Text = "SCAN FILES"
ScanText.TextColor3 = COLORS.text
ScanText.Font = Enum.Font.GothamBold
ScanText.TextSize = 10
ScanText.TextXAlignment = Enum.TextXAlignment.Left

local ScanClick = Instance.new("TextButton", ScanBtn)
ScanClick.Size = UDim2.new(1, 0, 1, 0)
ScanClick.BackgroundTransparency = 1
ScanClick.Text = ""

local ExportOpenBtn = Instance.new("Frame", Content)
ExportOpenBtn.Size = UDim2.new(0.42, -10, 0, 44)
ExportOpenBtn.Position = UDim2.new(0.58, 0, 0, 12)
ExportOpenBtn.BackgroundColor3 = COLORS.panelSoft
addCorner(ExportOpenBtn, 11)
addStroke(ExportOpenBtn, COLORS.green, 1.2, 0.2)

local ExportOpenText = Instance.new("TextLabel", ExportOpenBtn)
ExportOpenText.Size = UDim2.new(1, -12, 1, 0)
ExportOpenText.Position = UDim2.new(0, 6, 0, 0)
ExportOpenText.BackgroundTransparency = 1
ExportOpenText.Text = "EXPORT SL"
ExportOpenText.TextColor3 = COLORS.green
ExportOpenText.Font = Enum.Font.GothamBold
ExportOpenText.TextSize = 10

local ExportOpenClick = Instance.new("TextButton", ExportOpenBtn)
ExportOpenClick.Size = UDim2.new(1, 0, 1, 0)
ExportOpenClick.BackgroundTransparency = 1
ExportOpenClick.Text = ""

local ScanHint = Instance.new("TextLabel", Content)
ScanHint.Size = UDim2.new(1, -20, 0, 14)
ScanHint.Position = UDim2.new(0, 10, 0, 60)
ScanHint.BackgroundTransparency = 1
ScanHint.Text = "Bebas format • Pilih tipe saat INSERT • Save balik dari Studio Lite"
ScanHint.TextColor3 = COLORS.dim
ScanHint.Font = Enum.Font.GothamMedium
ScanHint.TextSize = 8
ScanHint.TextXAlignment = Enum.TextXAlignment.Left

-- SCROLL LIST
local Scroll = Instance.new("ScrollingFrame", Content)
Scroll.Size = UDim2.new(1, -20, 1, -94)
Scroll.Position = UDim2.new(0, 10, 0, 86)
Scroll.BackgroundTransparency = 1
Scroll.ScrollBarThickness = 4
Scroll.ScrollBarImageColor3 = COLORS.violet
Scroll.ScrollBarImageTransparency = 0.2
Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

local Layout = Instance.new("UIListLayout", Scroll)
Layout.Padding = UDim.new(0, 8)
Layout.SortOrder = Enum.SortOrder.LayoutOrder

-- EMPTY STATE FRAME
local EmptyFrame = Instance.new("Frame", Scroll)
EmptyFrame.Size = UDim2.new(1, 0, 0, 150)
EmptyFrame.BackgroundColor3 = COLORS.panelSoft
EmptyFrame.BackgroundTransparency = 0.08
EmptyFrame.BorderSizePixel = 0
addCorner(EmptyFrame, 13)
addStroke(EmptyFrame, COLORS.line, 1, 0.35)

local EmptyIcon = Instance.new("ImageLabel", EmptyFrame)
EmptyIcon.Size = UDim2.new(0, 40, 0, 40)
EmptyIcon.Position = UDim2.new(0.5, -20, 0, 20)
EmptyIcon.BackgroundTransparency = 1
EmptyIcon.Image = getIcon("FOLDER")
EmptyIcon.ImageColor3 = COLORS.cyan

local EmptyLabel = Instance.new("TextLabel", EmptyFrame)
EmptyLabel.Size = UDim2.new(1, -28, 0, 42)
EmptyLabel.Position = UDim2.new(0, 14, 0, 70)
EmptyLabel.BackgroundTransparency = 1
EmptyLabel.Text = "Belum ada file terdeteksi.\nTekan 'SCAN FILES' untuk memindai semua format file."
EmptyLabel.TextColor3 = COLORS.muted
EmptyLabel.Font = Enum.Font.GothamMedium
EmptyLabel.TextSize = 10
EmptyLabel.TextWrapped = true

local EmptyCaption = Instance.new("TextLabel", EmptyFrame)
EmptyCaption.Size = UDim2.new(1, -28, 0, 16)
EmptyCaption.Position = UDim2.new(0, 14, 1, -23)
EmptyCaption.BackgroundTransparency = 1
EmptyCaption.Text = "ALL-FORMAT SCANNER  /  READY"
EmptyCaption.TextColor3 = COLORS.dim
EmptyCaption.Font = Enum.Font.GothamBold
EmptyCaption.TextSize = 8
EmptyCaption.TextXAlignment = Enum.TextXAlignment.Center

-- STATS BAR
local StatsBar = Instance.new("Frame", Main)
StatsBar.Size = UDim2.new(1, -24, 0, 34)
StatsBar.Position = UDim2.new(0, 12, 1, -46)
StatsBar.BackgroundColor3 = COLORS.panelSoft
StatsBar.BorderSizePixel = 0
addCorner(StatsBar, 10)
addStroke(StatsBar, COLORS.line, 1, 0.35)

local StatsDot = Instance.new("Frame", StatsBar)
StatsDot.Size = UDim2.new(0, 7, 0, 7)
StatsDot.Position = UDim2.new(0, 12, 0.5, -3.5)
StatsDot.BackgroundColor3 = COLORS.green
StatsDot.BorderSizePixel = 0
addCorner(StatsDot, 4)

local StatsText = Instance.new("TextLabel", StatsBar)
StatsText.Size = UDim2.new(1, -28, 1, 0)
StatsText.Position = UDim2.new(0, 26, 0, 0)
StatsText.BackgroundTransparency = 1
StatsText.Text = "Status: Ready  |  Files: 0"
StatsText.TextColor3 = COLORS.muted
StatsText.Font = Enum.Font.GothamMedium
StatsText.TextSize = 9
StatsText.TextXAlignment = Enum.TextXAlignment.Left

-- NOTIFICATION SYSTEM
local function notify(title, msg, color)
    color = color or COLORS.cyan
    local notif = Instance.new("Frame", UI)
    notif.Size = UDim2.new(0, 300, 0, 64)
    notif.Position = UDim2.new(1, -316, 1, -84)
    notif.BackgroundColor3 = COLORS.panelRaised
    notif.BorderSizePixel = 0
    addCorner(notif, 16)

    local notifStroke = addStroke(notif, color, 1, 0.18)

    local notifAccent = Instance.new("Frame", notif)
    notifAccent.Size = UDim2.new(0, 4, 1, -16)
    notifAccent.Position = UDim2.new(0, 8, 0, 8)
    notifAccent.BackgroundColor3 = color
    notifAccent.BorderSizePixel = 0
    addCorner(notifAccent, 2)

    local icon = Instance.new("ImageLabel", notif)
    icon.Size = UDim2.new(0, 18, 0, 18)
    icon.Position = UDim2.new(0, 22, 0, 10)
    icon.BackgroundTransparency = 1
    icon.Image = getIcon("BELL")
    icon.ImageColor3 = color

    local t = Instance.new("TextLabel", notif)
    t.Size = UDim2.new(1, -56, 0, 16); t.Position = UDim2.new(0, 50, 0, 8)
    t.BackgroundTransparency = 1; t.Text = title
    t.TextColor3 = COLORS.text; t.Font = Enum.Font.GothamBold
    t.TextSize = 11; t.TextXAlignment = Enum.TextXAlignment.Left

    local d = Instance.new("TextLabel", notif)
    d.Size = UDim2.new(1, -66, 0, 18); d.Position = UDim2.new(0, 50, 0, 27)
    d.BackgroundTransparency = 1; d.Text = msg
    d.TextColor3 = COLORS.muted; d.Font = Enum.Font.GothamMedium
    d.TextSize = 9; d.TextXAlignment = Enum.TextXAlignment.Left
    d.TextWrapped = true

    task.spawn(function()
        task.wait(2.5)
        for i = 1, 12 do
            notif.BackgroundTransparency = i / 12
            notifStroke.Transparency = 0.18 + (i / 12 * 0.82)
            notifAccent.BackgroundTransparency = i / 12
            icon.ImageTransparency = i / 12
            t.TextTransparency = i / 12
            d.TextTransparency = i / 12
            task.wait(0.02)
        end
        notif:Destroy()
    end)
end

-- LUA SOURCE CONTAINER TYPE PICKER MODAL
local PickerOverlay = Instance.new("Frame", UI)
PickerOverlay.Name = "ContainerTypePicker"
PickerOverlay.Size = UDim2.new(1, 0, 1, 0)
PickerOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
PickerOverlay.BackgroundTransparency = 0.55
PickerOverlay.BorderSizePixel = 0
PickerOverlay.ZIndex = 200
PickerOverlay.Visible = false

local PickerBox = Instance.new("Frame", PickerOverlay)
PickerBox.Size = UDim2.new(0, 310, 0, 210)
PickerBox.Position = UDim2.new(0.5, -155, 0.5, -105)
PickerBox.BackgroundColor3 = COLORS.panel
PickerBox.BorderSizePixel = 0
PickerBox.ZIndex = 201
addCorner(PickerBox, 14)
addStroke(PickerBox, COLORS.violet, 1.6, 0.1)

local PickerTitle = Instance.new("TextLabel", PickerBox)
PickerTitle.Size = UDim2.new(1, -24, 0, 22)
PickerTitle.Position = UDim2.new(0, 12, 0, 12)
PickerTitle.BackgroundTransparency = 1
PickerTitle.Text = "PILIH TIPE LUA SOURCE CONTAINER"
PickerTitle.TextColor3 = COLORS.text
PickerTitle.Font = Enum.Font.GothamBold
PickerTitle.TextSize = 11
PickerTitle.TextXAlignment = Enum.TextXAlignment.Left
PickerTitle.ZIndex = 202

local PickerSub = Instance.new("TextLabel", PickerBox)
PickerSub.Size = UDim2.new(1, -24, 0, 16)
PickerSub.Position = UDim2.new(0, 12, 0, 33)
PickerSub.BackgroundTransparency = 1
PickerSub.Text = "File: -"
PickerSub.TextColor3 = COLORS.muted
PickerSub.Font = Enum.Font.GothamMedium
PickerSub.TextSize = 9
PickerSub.TextXAlignment = Enum.TextXAlignment.Left
PickerSub.TextTruncate = Enum.TextTruncate.AtEnd
PickerSub.ZIndex = 202

local activePickerCallback = nil

local function makePickerOption(labelText, accentColor, yPos, chosenClass)
    local btn = Instance.new("TextButton", PickerBox)
    btn.Size = UDim2.new(1, -24, 0, 34)
    btn.Position = UDim2.new(0, 12, 0, yPos)
    btn.BackgroundColor3 = COLORS.panelSoft
    btn.BorderSizePixel = 0
    btn.Text = labelText
    btn.TextColor3 = COLORS.text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    btn.ZIndex = 202
    addCorner(btn, 8)
    addStroke(btn, accentColor, 1, 0.25)

    btn.MouseButton1Click:Connect(function()
        local cb = activePickerCallback
        activePickerCallback = nil
        PickerOverlay.Visible = false
        if cb then cb(chosenClass) end
    end)
end

makePickerOption("Script  (Server / General)", COLORS.amber, 56, "Script")
makePickerOption("LocalScript  (Client)", COLORS.cyan, 96, "LocalScript")
makePickerOption("ModuleScript  (Shared / Module)", COLORS.violet, 136, "ModuleScript")

local PickerCancel = Instance.new("TextButton", PickerBox)
PickerCancel.Size = UDim2.new(1, -24, 0, 26)
PickerCancel.Position = UDim2.new(0, 12, 1, -34)
PickerCancel.BackgroundColor3 = COLORS.panelRaised
PickerCancel.BorderSizePixel = 0
PickerCancel.Text = "BATAL"
PickerCancel.TextColor3 = COLORS.muted
PickerCancel.Font = Enum.Font.GothamBold
PickerCancel.TextSize = 9
PickerCancel.ZIndex = 202
addCorner(PickerCancel, 7)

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

-- EXPORT STUDIO LITE TO FILE MODAL
local ExportOverlay = Instance.new("Frame", UI)
ExportOverlay.Name = "StudioLiteExportModal"
ExportOverlay.Size = UDim2.new(1, 0, 1, 0)
ExportOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
ExportOverlay.BackgroundTransparency = 0.58
ExportOverlay.BorderSizePixel = 0
ExportOverlay.ZIndex = 210
ExportOverlay.Visible = false

local ExportBox = Instance.new("Frame", ExportOverlay)
ExportBox.Size = UDim2.new(0, 340, 0, 320)
ExportBox.Position = UDim2.new(0.5, -170, 0.5, -160)
ExportBox.BackgroundColor3 = COLORS.panel
ExportBox.BorderSizePixel = 0
ExportBox.ZIndex = 211
addCorner(ExportBox, 14)
addStroke(ExportBox, COLORS.green, 1.6, 0.1)

local ExportTitle = Instance.new("TextLabel", ExportBox)
ExportTitle.Size = UDim2.new(1, -24, 0, 20)
ExportTitle.Position = UDim2.new(0, 12, 0, 10)
ExportTitle.BackgroundTransparency = 1
ExportTitle.Text = "EXPORT STUDIO LITE -> FILE"
ExportTitle.TextColor3 = COLORS.text
ExportTitle.Font = Enum.Font.GothamBold
ExportTitle.TextSize = 11
ExportTitle.TextXAlignment = Enum.TextXAlignment.Left
ExportTitle.ZIndex = 212

local ExportPathInput = Instance.new("TextBox", ExportBox)
ExportPathInput.Size = UDim2.new(1, -24, 0, 30)
ExportPathInput.Position = UDim2.new(0, 12, 0, 34)
ExportPathInput.BackgroundColor3 = COLORS.panelSoft
ExportPathInput.BorderSizePixel = 0
ExportPathInput.ClearTextOnFocus = false
ExportPathInput.Text = ""
ExportPathInput.PlaceholderText = "Path file tujuan (contoh: workspace/script_edit.lua)"
ExportPathInput.TextColor3 = COLORS.text
ExportPathInput.PlaceholderColor3 = COLORS.dim
ExportPathInput.Font = Enum.Font.GothamMedium
ExportPathInput.TextSize = 9
ExportPathInput.TextXAlignment = Enum.TextXAlignment.Left
ExportPathInput.ZIndex = 212
addCorner(ExportPathInput, 8)
addStroke(ExportPathInput, COLORS.line, 1, 0.25)

local ExportList = Instance.new("ScrollingFrame", ExportBox)
ExportList.Size = UDim2.new(1, -24, 0, 184)
ExportList.Position = UDim2.new(0, 12, 0, 72)
ExportList.BackgroundColor3 = COLORS.shell
ExportList.BackgroundTransparency = 0.25
ExportList.BorderSizePixel = 0
ExportList.ScrollBarThickness = 3
ExportList.AutomaticCanvasSize = Enum.AutomaticSize.Y
ExportList.ZIndex = 212
addCorner(ExportList, 8)

local ExportListLayout = Instance.new("UIListLayout", ExportList)
ExportListLayout.Padding = UDim.new(0, 5)
ExportListLayout.SortOrder = Enum.SortOrder.LayoutOrder

local selectedExportContainer = nil

local ExportSaveBtn = Instance.new("TextButton", ExportBox)
ExportSaveBtn.Size = UDim2.new(0.62, -16, 0, 32)
ExportSaveBtn.Position = UDim2.new(0, 12, 1, -42)
ExportSaveBtn.BackgroundColor3 = COLORS.green
ExportSaveBtn.BorderSizePixel = 0
ExportSaveBtn.Text = "SAVE TO FILE"
ExportSaveBtn.TextColor3 = COLORS.ink
ExportSaveBtn.Font = Enum.Font.GothamBold
ExportSaveBtn.TextSize = 10
ExportSaveBtn.ZIndex = 212
addCorner(ExportSaveBtn, 8)

local ExportCloseBtn = Instance.new("TextButton", ExportBox)
ExportCloseBtn.Size = UDim2.new(0.38, -12, 0, 32)
ExportCloseBtn.Position = UDim2.new(0.62, 4, 1, -42)
ExportCloseBtn.BackgroundColor3 = COLORS.panelRaised
ExportCloseBtn.BorderSizePixel = 0
ExportCloseBtn.Text = "TUTUP"
ExportCloseBtn.TextColor3 = COLORS.muted
ExportCloseBtn.Font = Enum.Font.GothamBold
ExportCloseBtn.TextSize = 9
ExportCloseBtn.ZIndex = 212
addCorner(ExportCloseBtn, 8)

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
        emptyMsg.Text = "Belum ada LuaSourceContainer Studio Lite / riwayat source."
        emptyMsg.TextColor3 = COLORS.muted
        emptyMsg.Font = Enum.Font.GothamMedium
        emptyMsg.TextSize = 9
        emptyMsg.TextWrapped = true
        emptyMsg.ZIndex = 213
        return
    end

    for idx, entry in ipairs(items) do
        local rowBtn = Instance.new("TextButton", ExportList)
        rowBtn.Size = UDim2.new(1, -8, 0, 34)
        rowBtn.BackgroundColor3 = COLORS.panelSoft
        rowBtn.BorderSizePixel = 0
        rowBtn.Text = string.format("[%s] %s", entry.className, entry.name)
        rowBtn.TextColor3 = COLORS.text
        rowBtn.Font = Enum.Font.GothamBold
        rowBtn.TextSize = 9
        rowBtn.TextXAlignment = Enum.TextXAlignment.Left
        rowBtn.TextTruncate = Enum.TextTruncate.AtEnd
        rowBtn.ZIndex = 213
        addCorner(rowBtn, 6)
        addStroke(rowBtn, COLORS.line, 1, 0.35)

        local pad = Instance.new("UIPadding", rowBtn)
        pad.PaddingLeft = UDim.new(0, 8)
        pad.PaddingRight = UDim.new(0, 8)

        rowBtn.MouseButton1Click:Connect(function()
            selectedExportContainer = entry.container
            ExportPathInput.Text = entry.defaultPath
            for _, sib in ipairs(ExportList:GetChildren()) do
                if sib:IsA("TextButton") then
                    sib.BackgroundColor3 = COLORS.panelSoft
                end
            end
            rowBtn.BackgroundColor3 = COLORS.panelRaised
        end)

        if idx == 1 then
            selectedExportContainer = entry.container
            ExportPathInput.Text = entry.defaultPath
            rowBtn.BackgroundColor3 = COLORS.panelRaised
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
        notify("EXPORT GAGAL", "Pilih container yang masih aktif di game.", COLORS.red)
        return
    end

    local latestSrc = getLatestContainerSource(selectedExportContainer)
    if not latestSrc then
        notify("EXPORT GAGAL", "Kode Studio Lite tidak ditemukan.", COLORS.red)
        return
    end

    _G.ZAA_RAW_SOURCES[selectedExportContainer] = latestSrc
    pcall(function() selectedExportContainer.Source = latestSrc end)

    local targetPath = ExportPathInput.Text
    local ok, msg = writeFileSafe(targetPath, latestSrc)
    if ok then
        _G.ZAA_EXPORT_TARGETS[selectedExportContainer] = {
            path = targetPath,
            name = getFileName(targetPath),
            ftype = getFileType(getFileName(targetPath))
        }
        notify("EXPORT BERHASIL", msg, COLORS.green)
    else
        notify("EXPORT GAGAL", msg, COLORS.red)
    end
end)

-- CARD BUILDER
local totalLoaded = 0

local function buildFileCard(fileInfo)
    EmptyFrame.Visible = false

    local card = Instance.new("Frame", Scroll)
    card.Size = UDim2.new(1, 0, 0, 64)
    card.BackgroundColor3 = COLORS.panelSoft
    card.BorderSizePixel = 0
    addCorner(card, 12)

    local cardStroke = addStroke(card, COLORS.line, 1, 0.32)

    local cardAccent = Instance.new("Frame", card)
    cardAccent.Size = UDim2.new(0, 3, 1, -18)
    cardAccent.Position = UDim2.new(0, 8, 0, 9)
    cardAccent.BackgroundColor3 = COLORS.cyan
    cardAccent.BorderSizePixel = 0
    addCorner(cardAccent, 2)

    card.MouseEnter:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.18), {BackgroundColor3 = COLORS.panelRaised}):Play()
        TweenService:Create(cardStroke, TweenInfo.new(0.18), {Transparency = 0.06}):Play()
        TweenService:Create(cardAccent, TweenInfo.new(0.18), {BackgroundColor3 = COLORS.violet}):Play()
    end)
    card.MouseLeave:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.18), {BackgroundColor3 = COLORS.panelSoft}):Play()
        TweenService:Create(cardStroke, TweenInfo.new(0.18), {Transparency = 0.32}):Play()
        TweenService:Create(cardAccent, TweenInfo.new(0.18), {BackgroundColor3 = COLORS.cyan}):Play()
    end)

    local typeBadge = Instance.new("Frame", card)
    typeBadge.Size = UDim2.new(0, 58, 0, 20); typeBadge.Position = UDim2.new(0, 18, 0, 9)
    typeBadge.BackgroundColor3 = Color3.fromRGB(37, 37, 42)
    typeBadge.BorderSizePixel = 0
    addCorner(typeBadge, 6)
    addStroke(typeBadge, COLORS.violet, 1, 0.38)

    local badgeIcon = Instance.new("ImageLabel", typeBadge)
    badgeIcon.Size = UDim2.new(0, 12, 0, 12)
    badgeIcon.Position = UDim2.new(0, 5, 0.5, -6)
    badgeIcon.BackgroundTransparency = 1
    badgeIcon.Image = getIcon("FILE")
    badgeIcon.ImageColor3 = COLORS.text

    local typeText = Instance.new("TextLabel", typeBadge)
    typeText.Size = UDim2.new(1, -22, 1, 0); typeText.Position = UDim2.new(0, 21, 0, 0)
    typeText.BackgroundTransparency = 1
    typeText.Text = fileInfo.ftype
    typeText.TextColor3 = COLORS.text
    typeText.Font = Enum.Font.GothamBold; typeText.TextSize = 8
    typeText.TextTruncate = Enum.TextTruncate.AtEnd

    local nameLbl = Instance.new("TextLabel", card)
    nameLbl.Size = UDim2.new(1, -170, 0, 18); nameLbl.Position = UDim2.new(0, 84, 0, 8)
    nameLbl.BackgroundTransparency = 1; nameLbl.Text = fileInfo.name
    nameLbl.TextColor3 = COLORS.text; nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 11; nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

    local pathLbl = Instance.new("TextLabel", card)
    pathLbl.Size = UDim2.new(1, -170, 0, 14); pathLbl.Position = UDim2.new(0, 84, 0, 30)
    pathLbl.BackgroundTransparency = 1; pathLbl.Text = fileInfo.path
    pathLbl.TextColor3 = COLORS.dim; pathLbl.Font = Enum.Font.GothamMedium
    pathLbl.TextSize = 8; pathLbl.TextXAlignment = Enum.TextXAlignment.Left
    pathLbl.TextTruncate = Enum.TextTruncate.AtEnd

    local insertFrame = Instance.new("Frame", card)
    insertFrame.Size = UDim2.new(0, 78, 0, 30); insertFrame.Position = UDim2.new(1, -88, 0.5, -15)
    insertFrame.BackgroundColor3 = COLORS.blue
    addCorner(insertFrame, 8)

    addStroke(insertFrame, COLORS.cyan, 1, 0.38)

    local insertIcon = Instance.new("ImageLabel", insertFrame)
    insertIcon.Size = UDim2.new(0, 13, 0, 13)
    insertIcon.Position = UDim2.new(0, 8, 0.5, -6.5)
    insertIcon.BackgroundTransparency = 1
    insertIcon.Image = getIcon("DOWNLOAD")
    insertIcon.ImageColor3 = COLORS.text

    local insertText = Instance.new("TextLabel", insertFrame)
    insertText.Size = UDim2.new(1, -28, 1, 0); insertText.Position = UDim2.new(0, 28, 0, 0)
    insertText.BackgroundTransparency = 1; insertText.Text = "INSERT"
    insertText.TextColor3 = COLORS.text
    insertText.Font = Enum.Font.GothamBold; insertText.TextSize = 9

    local insertBtn = Instance.new("TextButton", insertFrame)
    insertBtn.Size = UDim2.new(1, 0, 1, 0)
    insertBtn.BackgroundTransparency = 1
    insertBtn.Text = ""

    insertBtn.MouseEnter:Connect(function()
        TweenService:Create(insertFrame, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(232, 232, 236)}):Play()
    end)
    insertBtn.MouseLeave:Connect(function()
        TweenService:Create(insertFrame, TweenInfo.new(0.2), {BackgroundColor3 = COLORS.blue}):Play()
    end)

    insertBtn.MouseButton1Click:Connect(function()
        if insertText.Text == "LOADING" then return end
        promptContainerType(fileInfo, function(chosenClass)
            if not chosenClass then return end

            insertText.Text = "LOADING"; insertIcon.Image = getIcon("REFRESH")
            insertFrame.BackgroundColor3 = COLORS.violet

            task.spawn(function()
                local ok, msg = loadFileAsType(fileInfo, chosenClass)
                if ok then
                    insertText.Text = "DONE"; insertIcon.Image = getIcon("CHECK")
                    insertFrame.BackgroundColor3 = COLORS.green
                    totalLoaded = totalLoaded + 1
                    StatsText.Text = string.format("Status: Ready  |  Files: %d  |  Loaded: %d", #Scroll:GetChildren() - 1, totalLoaded)
                    notify("IMPORT BERHASIL", fileInfo.name .. " -> " .. msg, COLORS.green)
                else
                    insertText.Text = "FAIL"; insertIcon.Image = getIcon("ALERT")
                    insertFrame.BackgroundColor3 = COLORS.red
                    notify("IMPORT GAGAL", msg, COLORS.red)
                end
                task.wait(2)
                insertText.Text = "INSERT"; insertIcon.Image = getIcon("DOWNLOAD")
                insertFrame.BackgroundColor3 = COLORS.blue
            end)
        end)
    end)
end

-- SCAN LOGIC
ScanClick.MouseButton1Click:Connect(function()
    ScanText.Text = "SCANNING..."
    ScanIcon.Image = getIcon("REFRESH")

    for _, c in ipairs(Scroll:GetChildren()) do
        if c:IsA("Frame") and c ~= EmptyFrame then c:Destroy() end
    end
    EmptyFrame.Visible = true
    totalLoaded = 0

    task.spawn(function()
        local foundFiles = scanAll()
        for _, f in ipairs(foundFiles) do buildFileCard(f) end

        StatsText.Text = string.format("Status: Ready  |  Files: %d", #foundFiles)
        ScanText.Text = "SCAN FILES"
        ScanIcon.Image = getIcon("SEARCH")

        if #foundFiles == 0 then
            EmptyLabel.Text = "Tidak ada file terdeteksi.\nPeriksa folder workspace executor."
            EmptyCaption.Text = "NO FILES FOUND"
        else
            EmptyCaption.Text = "SCAN COMPLETE  /  ALL FORMATS READY"
            notify("SCAN SELESAI", #foundFiles .. " file terdeteksi", COLORS.cyan)
        end
    end)
end)

-- MINIMIZE / CLOSE
CloseClick.MouseButton1Click:Connect(function() UI:Destroy() end)

local minimized = false
MinClick.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        Content.Visible  = false
        StatsBar.Visible = false
        Main.Size = UDim2.new(0, 382, 0, 72)
    else
        Content.Visible  = true
        StatsBar.Visible = true
        Main.Size = UDim2.new(0, 400, 0, 488)
    end
end)

print("⚡ BY ZAA PROJECT IMPORTER v4.1 loaded | All-Format + Type Picker + SL UI + Export")
