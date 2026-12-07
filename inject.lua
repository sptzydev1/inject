--[[
    ╔══════════════════════════════════════════════════════════════════════╗
    ║   BY ZAA PROJECT IMPORTER v4.2 - All File + Script Class Picker      ║
    ║   Flow: Scan All Files -> Choose Class -> Studio Lite UI Injector   ║
    ║   © BY ZAA PROJECT — All Rights Reserved                           ║
    ╚══════════════════════════════════════════════════════════════════════╝
]]

if not game:IsLoaded() then
    game.Loaded:Wait()
end

-- ═══════════════════════════════════════════════════════════════════════
-- SERVICES & UTILITIES
-- ═══════════════════════════════════════════════════════════════════════
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local function getGuiParent()
    local ok, cg = pcall(function()
        return gethui and gethui() or CoreGui
    end)
    if ok and cg then
        local testOk = pcall(function() return cg.Name end)
        if testOk then return cg end
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local CoreDest = getGuiParent()

_G.ZAA_RAW_SOURCES = _G.ZAA_RAW_SOURCES or {}
_G.ZAA_LOADED_OBJECTS = _G.ZAA_LOADED_OBJECTS or {}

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
    headers["User-Agent"] = headers["User-Agent"] or "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"

    local reqFn = (syn and syn.request) or request or http_request or (fluxus and fluxus.request)
    if type(reqFn) == "function" then
        local ok, res = pcall(reqFn, {
            Url = url,
            Method = method,
            Headers = headers,
            Body = data
        })
        if ok and type(res) == "table" and type(res.Body) == "string" and #res.Body > 0 then
            return res.Body, res.StatusCode or 200
        end
    end

    if method == "GET" then
        local ok, body = pcall(function()
            return game:HttpGet(url, true)
        end)
        if ok and type(body) == "string" and #body > 0 then
            return body, 200
        end
    end

    return nil, nil
end

local ICON_CACHE = {}
local function getIcon(name)
    if ICON_CACHE[name] then return ICON_CACHE[name] end
    local url = ICONS[name]
    local fallback = ICON_FALLBACKS[name] or ""
    if not url then
        ICON_CACHE[name] = fallback
        return fallback
    end

    local assetLoader = getcustomasset or getsynasset
    if type(writefile) == "function" and type(assetLoader) == "function" then
        local body = select(1, httpRequest(url))
        if body and #body > 64 then
            local filePath = "zaa_project_icon_" .. string.lower(name) .. ".png"
            if pcall(writefile, filePath, body) then
                local ok, asset = pcall(assetLoader, filePath)
                if ok and type(asset) == "string" and #asset > 0 then
                    ICON_CACHE[name] = asset
                    return asset
                end
            end
        end
    end

    ICON_CACHE[name] = fallback
    return fallback
end

-- ═══════════════════════════════════════════════════════════════════════
-- RBXM & RBXMX SOURCE EXTRACTOR (BINARY + LZ4 + XML FALLBACK)
-- ═══════════════════════════════════════════════════════════════════════
local function Buffer(str, allowOverflows)
    local Stream = {
        Offset = 0,
        Source = str or "",
        Length = #(str or ""),
        AllowOverflows = (allowOverflows == nil) and true or allowOverflows
    }

    function Stream:read(len, shift)
        len = len or 1
        shift = (shift == nil) and true or shift
        if len <= 0 then return "" end
        if not self.AllowOverflows and (self.Offset + len > self.Length) then return nil end
        local dat = string.sub(self.Source, self.Offset + 1, self.Offset + len)
        if shift then self:seek(len) end
        return dat
    end

    function Stream:seek(len)
        self.Offset = math.clamp(self.Offset + len, 0, self.Length)
    end

    function Stream:readNumber(fmt, shift)
        fmt = fmt or "I1"
        local sz = string.packsize(fmt)
        local chunk = self:read(sz, shift)
        if not chunk or #chunk < sz then return nil end
        return string.unpack(fmt, chunk)
    end

    return Stream
end

local function transformInt(x)
    return (x % 2 == 0) and (x / 2) or (-(x + 1) / 2)
end

local function rbxF32(x)
    x = bit32.rrotate(x, 1)
    return string.unpack(">f", string.pack(">I4", x))
end

local basicTypes = {}
function basicTypes.String(buf)
    local len = buf:readNumber("<I4")
    if not len or len < 0 then return "" end
    return buf:read(len) or ""
end

function basicTypes.Int32(buf)
    local v = buf:readNumber(">I4")
    return v and transformInt(v) or 0
end

function basicTypes.Int64(buf)
    local v = buf:readNumber(">I8")
    return v and transformInt(v) or 0
end

function basicTypes.Float32(buf)
    local v = buf:readNumber(">I4")
    return v and rbxF32(v) or 0
end

function basicTypes.Float64(buf)
    return buf:readNumber("<d") or 0
end

function basicTypes.InterleaveArrayWithSize(buf, count, sizeof)
    if not count or count < 1 then return Buffer("", false) end
    local stream = buf:read(count * sizeof)
    if not stream or #stream < count * sizeof then return Buffer("", false) end
    local out = table.create(count)
    for i = 1, count do
        local chunk = table.create(sizeof)
        for s = 0, sizeof - 1 do
            local bitPos = i + (count * s)
            chunk[s + 1] = string.sub(stream, bitPos, bitPos)
        end
        out[i] = table.concat(chunk)
    end
    return Buffer(table.concat(out), false)
end

function basicTypes.Int32Array(buf, count)
    if not count or count < 1 then return {} end
    local o = table.create(count)
    local strings = basicTypes.InterleaveArrayWithSize(buf, count, 4)
    for i = 1, count do o[i] = basicTypes.Int32(strings) end
    return o
end

function basicTypes.RbxF32Array(buf, count)
    if not count or count < 1 then return {} end
    local o = table.create(count)
    local strings = basicTypes.InterleaveArrayWithSize(buf, count, 4)
    for i = 1, count do o[i] = basicTypes.Float32(strings) end
    return o
end

function basicTypes.RefArray(buf, count)
    if not count or count < 1 then return {} end
    local o = table.create(count)
    local refs = basicTypes.Int32Array(buf, count)
    local last = 0
    for i = 1, count do
        local ref = last + (refs[i] or 0)
        o[i] = ref
        last = ref
    end
    return o
end

local function lz4Decompress(lz4data, expectedLen)
    local inputStream = Buffer(lz4data, true)
    local compressedLen = inputStream:readNumber("<I4")
    local decompressedLen = inputStream:readNumber("<I4")
    local reserved = inputStream:readNumber("<I4")
    if not compressedLen or not decompressedLen or reserved ~= 0 then return nil end

    local targetLen = expectedLen or decompressedLen
    if compressedLen == 0 then
        return inputStream:read(targetLen) or ""
    end

    local outParts = {}
    local currentLen = 0

    while currentLen < targetLen and inputStream.Offset < inputStream.Length do
        local tokenByte = inputStream:read(1)
        if not tokenByte or #tokenByte == 0 then break end
        local token = string.byte(tokenByte)
        local litLen = bit32.rshift(token, 4)
        local matLen = bit32.band(token, 15) + 4

        if litLen >= 15 then
            repeat
                local nb = inputStream:read(1)
                if not nb or #nb == 0 then break end
                local b = string.byte(nb)
                litLen = litLen + b
            until b ~= 0xFF
        end

        if litLen > 0 then
            local literal = inputStream:read(litLen) or ""
            table.insert(outParts, literal)
            currentLen = currentLen + #literal
        end

        if currentLen < targetLen and inputStream.Offset < inputStream.Length then
            local offset = inputStream:readNumber("<I2")
            if not offset or offset <= 0 then break end

            if matLen >= 19 then
                repeat
                    local nb = inputStream:read(1)
                    if not nb or #nb == 0 then break end
                    local b = string.byte(nb)
                    matLen = matLen + b
                until b ~= 0xFF
            end

            local currentBuf = table.concat(outParts)
            local startIdx = #currentBuf - offset + 1
            if startIdx >= 1 then
                local matchParts = table.create(matLen)
                for i = 0, matLen - 1 do
                    local idx = startIdx + (i % offset)
                    matchParts[i + 1] = string.sub(currentBuf, idx, idx)
                end
                local matchStr = table.concat(matchParts)
                table.insert(outParts, matchStr)
                currentLen = currentLen + #matchStr
            end
        end
    end

    local finalStr = table.concat(outParts)
    if #finalStr > targetLen then
        finalStr = string.sub(finalStr, 1, targetLen)
    end
    return finalStr
end

local function parseRBXMXSources(data)
    local list = {}
    if not string.find(data, "<roblox", 1, true) then
        return list
    end

    for attrName, body in string.gmatch(data, '<ProtectedString%s+name="([^"]+)"%s*>(.-)</ProtectedString>') do
        if attrName == "Source" or attrName == "ContentText" then
            local cleanCode = body:match("^%s*<!%[CDATA%[(.-)%]%]%s*$") or body
            cleanCode = cleanCode
                :gsub("&lt;", "<")
                :gsub("&gt;", ">")
                :gsub("&amp;", "&")
                :gsub("&quot;", '"')
                :gsub("&apos;", "'")
            if #cleanCode > 0 then
                table.insert(list, cleanCode)
            end
        end
    end
    return list
end

local function extractSourcesFromModelFile(data)
    local orderedSources = {}
    local keyedSources = {}

    if type(data) ~= "string" or #data < 24 then
        return orderedSources, keyedSources
    end

    local buf = Buffer(data, false)
    local magic = buf:read(8)
    local sig = buf:read(6)
    local ver = buf:read(2)

    if magic ~= "<roblox!" or sig ~= "\x89\xff\x0d\x0a\x1a\x0a" or ver ~= "\0\0" then
        local xmlList = parseRBXMXSources(data)
        for i, src in ipairs(xmlList) do
            table.insert(orderedSources, src)
            keyedSources["XML_" .. i] = src
        end
        return orderedSources, keyedSources
    end

    local _classCount = buf:readNumber("<i4")
    local _instCount = buf:readNumber("<i4")
    local pad = buf:read(8)
    if not pad or pad ~= "\0\0\0\0\0\0\0\0" then
        return orderedSources, keyedSources
    end

    local classRefs, virtualInstances, chunkInfo = {}, {}, {}
    local valid = {
        ["END\0"] = true, ["INST"] = true, ["META"] = true,
        ["PRNT"] = true, ["PROP"] = true, ["SIGN"] = true, ["SSTR"] = true
    }
    for k in pairs(valid) do chunkInfo[k] = {} end

    local guard = 0
    while buf.Offset < buf.Length and guard < 2000 do
        guard = guard + 1
        local header = buf:read(4)
        if not header or not valid[header] then break end
        local compressedLen = buf:readNumber("<I4")
        local decompressedLen = buf:readNumber("<I4")
        buf:read(4)
        if not compressedLen or not decompressedLen then break end

        local dataChunk
        if compressedLen == 0 then
            dataChunk = buf:read(decompressedLen) or ""
        else
            local rawBlock = buf:read(compressedLen) or ""
            if string.sub(rawBlock, 1, 4) ~= "\x28\xB5\x2F\xFD" then
                local framed = string.pack("<I4I4I4", compressedLen, decompressedLen, 0) .. rawBlock
                dataChunk = lz4Decompress(framed, decompressedLen)
            end
        end

        if dataChunk then
            table.insert(chunkInfo[header], { Header = header, Data = Buffer(dataChunk, false) })
        end
        if header == "END\0" then break end
    end

    for _, chunk in ipairs(chunkInfo["INST"] or {}) do
        local cb = chunk.Data
        local classID = cb:readNumber("<I4")
        local className = basicTypes.String(cb)
        if cb:read(1) ~= "\1" then
            local count = cb:readNumber("<I4")
            if count and count > 0 and count < 100000 then
                local refs = basicTypes.RefArray(cb, count)
                classRefs[classID] = { Name = className, Sizeof = count, Refs = refs }
                for _, ref in ipairs(refs) do
                    virtualInstances[ref] = {
                        ClassId = classID,
                        ClassName = className,
                        Name = className,
                        Ref = ref,
                        Properties = {},
                        Children = {}
                    }
                end
            end
        end
    end

    for _, chunk in ipairs(chunkInfo["PROP"] or {}) do
        local cb = chunk.Data
        local classID = cb:readNumber("<I4")
        local classref = classRefs[classID]
        if classref then
            local refs = classref.Refs
            local sizeof = classref.Sizeof
            local propName = basicTypes.String(cb)
            local peek = cb:read(1, false)
            if peek and string.byte(peek) == 0x1E then cb:seek(1) end
            local typeByte = cb:read(1)
            if typeByte and #typeByte > 0 then
                local typeID = string.byte(typeByte)
                local props = {}
                if typeID == 0x01 or typeID == 0x1D then
                    for i = 1, sizeof do props[i] = basicTypes.String(cb) end
                elseif typeID == 0x02 then
                    for i = 1, sizeof do props[i] = (cb:read(1) ~= "\0") end
                elseif typeID == 0x03 then
                    props = basicTypes.Int32Array(cb, sizeof)
                elseif typeID == 0x04 then
                    props = basicTypes.RbxF32Array(cb, sizeof)
                elseif typeID == 0x05 then
                    for i = 1, sizeof do props[i] = basicTypes.Float64(cb) end
                elseif typeID == 0x13 then
                    props = basicTypes.RefArray(cb, sizeof)
                end

                if propName == "Name" then
                    for i, ref in ipairs(refs) do
                        if virtualInstances[ref] and props[i] then
                            virtualInstances[ref].Name = tostring(props[i])
                        end
                    end
                elseif propName == "Source" or propName == "ContentText" then
                    for i, ref in ipairs(refs) do
                        if virtualInstances[ref] and type(props[i]) == "string" and #props[i] > 0 then
                            virtualInstances[ref].Properties[propName] = props[i]
                        end
                    end
                end
            end
        end
    end

    for _, chunk in ipairs(chunkInfo["PRNT"] or {}) do
        local cb = chunk.Data
        if cb:read(1) == "\0" then
            local count = cb:readNumber("<I4")
            if count and count > 0 and count < 100000 then
                local child_refs = basicTypes.RefArray(cb, count)
                local parent_refs = basicTypes.RefArray(cb, count)
                for i = 1, count do
                    local child = virtualInstances[child_refs[i]]
                    local parent = virtualInstances[parent_refs[i]]
                    if child and parent then
                        table.insert(parent.Children, child)
                    end
                end
            end
        end
    end

    for _, inst in pairs(virtualInstances) do
        local src = inst.Properties["Source"] or inst.Properties["ContentText"]
        if type(src) == "string" and #src > 0 then
            table.insert(orderedSources, src)
            keyedSources[inst.Name] = src
            keyedSources[inst.ClassName .. ":" .. inst.Name] = src
        end
    end

    return orderedSources, keyedSources
end

-- ═══════════════════════════════════════════════════════════════════════
-- STUDIO LITE UI INJECTOR (SCRIPT / LOCALSCRIPT / MODULESCRIPT)
-- ═══════════════════════════════════════════════════════════════════════
local SCRIPT_CLASS_ASSET_MAP = {
    Script = "InsertScriptScript",
    LocalScript = "InsertLocalScriptLocalScript",
    ModuleScript = "InsertModuleScriptModuleScript"
}

local function getStudioLiteServerFuncs()
    local slFolder = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
    if not slFolder then return nil end
    return slFolder:FindFirstChild("ServerFunctions")
end

local SL_TEMPLATE_CACHE = {}
local function getStudioLiteTemplate(className)
    local assetName = SCRIPT_CLASS_ASSET_MAP[className]
    if not assetName then return nil end
    if SL_TEMPLATE_CACHE[assetName] then
        return SL_TEMPLATE_CACHE[assetName]
    end

    local serverFuncs = getStudioLiteServerFuncs()
    if not serverFuncs then return nil end

    pcall(function()
        serverFuncs:InvokeServer("LoadAssetToPlayerGui", assetName)
        local guiF = LocalPlayer:WaitForChild("PlayerGui"):WaitForChild(assetName, 3)
        if guiF then
            local clones = {}
            for _, child in ipairs(guiF:GetChildren()) do
                table.insert(clones, child:Clone())
            end
            SL_TEMPLATE_CACHE[assetName] = clones
            pcall(function()
                serverFuncs:InvokeServer("ClearAssetFromPlayerGui", assetName)
            end)
        end
    end)

    return SL_TEMPLATE_CACHE[assetName]
end

local function injectIntoStudioLiteUI(scriptInstance, sourceText, chosenClass)
    if typeof(scriptInstance) ~= "Instance" or not scriptInstance:IsA("LuaSourceContainer") then
        return false
    end

    local targetClass = chosenClass or scriptInstance.ClassName
    local cleanSource = (type(sourceText) == "string" and #sourceText > 0)
        and sourceText:gsub("%z+$", "")
        or ("-- [ZAA PROJECT] Source kosong / tidak ditemukan untuk " .. scriptInstance.Name)

    _G.ZAA_RAW_SOURCES[scriptInstance] = cleanSource
    pcall(function()
        scriptInstance.Source = cleanSource
    end)

    local uiText = cleanSource
    if #uiText > 150000 then
        uiText = "-- [ZAA WARNING] Source melebihi 150.000 karakter, tampilan UI dipotong.\n\n"
            .. string.sub(uiText, 1, 150000)
            .. "\n\n... [TERPOTONG]"
    end

    local codeBox = scriptInstance:FindFirstChild("SL_CodeTextBox", true)
    if not codeBox then
        local templates = getStudioLiteTemplate(targetClass)
        if templates and #templates > 0 then
            pcall(function()
                for _, tpl in ipairs(templates) do
                    tpl:Clone().Parent = scriptInstance
                end
            end)
            codeBox = scriptInstance:FindFirstChild("SL_CodeTextBox", true)
        end
    end

    local injected = false
    if codeBox and (codeBox:IsA("TextBox") or codeBox:IsA("TextLabel")) then
        pcall(function()
            codeBox.Text = uiText
            injected = true
        end)
    end

    if targetClass == "ModuleScript" then
        local readOnlyNode = scriptInstance:FindFirstChild("SL_1ReadOnly", true)
        if readOnlyNode then
            pcall(function() readOnlyNode.ContentText = uiText end)
            pcall(function() readOnlyNode.Text = uiText end)
        end
    end

    return injected
end

local function createChosenScriptInstance(name, chosenClass, sourceText, parent)
    local inst
    if chosenClass == "LocalScript" then
        inst = Instance.new("LocalScript")
    elseif chosenClass == "ModuleScript" then
        inst = Instance.new("ModuleScript")
    else
        inst = Instance.new("Script")
    end

    inst.Name = name
    inst.Parent = parent
    local uiOk = injectIntoStudioLiteUI(inst, sourceText, chosenClass)
    return inst, uiOk
end

local function safeReadFile(path)
    if type(readfile) ~= "function" then
        return nil, "readfile tidak tersedia"
    end
    local ok, data = pcall(readfile, path)
    if not ok then
        return nil, tostring(data)
    end
    if type(data) ~= "string" then
        return nil, "Data file bukan string"
    end
    return data, nil
end

-- Pipeline utama: All File -> Pilih Class (Script / LocalScript / ModuleScript) -> Studio Lite UI Injector
local function importFileWithClass(fileInfo, chosenClass)
    local rawData, readErr = safeReadFile(fileInfo.path)
    if not rawData or #rawData == 0 then
        return false, "Gagal baca file: " .. tostring(readErr or "kosong")
    end

    local cleanData = rawData:gsub("^%z+", "")
    local orderedSources, keyedSources = extractSourcesFromModelFile(cleanData)

    local folder = Instance.new("Folder")
    folder.Name = "ZaaImport_" .. chosenClass .. "_" .. os.time()
    folder.Parent = workspace
    table.insert(_G.ZAA_LOADED_OBJECTS, folder)

    local injectedCount = 0
    local totalCreated = 0

    -- Jika file adalah RBXM/RBXMX dan memuat objek model, muat objeknya juga ke workspace
    if #orderedSources > 0 or string.find(cleanData, "<roblox", 1, true) then
        local modelObjs = nil
        if type(getcustomasset) == "function" and type(game.GetObjects) == "function" then
            local okAid, aid = pcall(getcustomasset, fileInfo.path)
            if okAid and type(aid) == "string" and #aid > 0 then
                local okObjs, objs = pcall(function() return game:GetObjects(aid) end)
                if okObjs and type(objs) == "table" and #objs > 0 then
                    modelObjs = objs
                end
            end
        end

        if not modelObjs and type(game.GetObjects) == "function" then
            local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
            if ok3 and type(o3) == "table" and #o3 > 0 then
                modelObjs = o3
            end
        end

        if modelObjs then
            local modelHolder = Instance.new("Folder")
            modelHolder.Name = "Model_" .. fileInfo.name
            modelHolder.Parent = folder
            for _, obj in ipairs(modelObjs) do
                pcall(function() obj.Parent = modelHolder end)
            end
        end
    end

    -- Jika ada banyak source di dalam RBXM/RBXMX, buat instance sesuai chosenClass untuk masing-masing
    if #orderedSources > 0 then
        for idx, src in ipairs(orderedSources) do
            local entryName = string.format("%s_%d", fileInfo.name, idx)
            local _, uiOk = createChosenScriptInstance(entryName, chosenClass, src, folder)
            totalCreated = totalCreated + 1
            if uiOk then injectedCount = injectedCount + 1 end
            task.wait(0.01)
        end
    else
        -- File raw (.lua, .luau, .txt, .json, dll.) atau RBXM tanpa source script
        local _, uiOk = createChosenScriptInstance(fileInfo.name, chosenClass, cleanData, folder)
        totalCreated = 1
        if uiOk then injectedCount = 1 end
    end

    local statusSummary = string.format(
        "%s (%d dibuat, %d Studio Lite UI)",
        chosenClass,
        totalCreated,
        injectedCount
    )
    return true, statusSummary, keyedSources
end

-- ═══════════════════════════════════════════════════════════════════════
-- ALL FORMAT FILE SCANNER
-- ═══════════════════════════════════════════════════════════════════════
local function safeListFiles(p)
    if type(listfiles) ~= "function" then return nil end
    local ok, f = pcall(listfiles, p)
    if ok and type(f) == "table" then return f end
    return nil
end

local function normalizeSlash(p)
    return tostring(p or ""):gsub("\\", "/")
end

local function getFileName(p)
    local norm = normalizeSlash(p)
    return norm:match("([^/]+)$") or norm
end

local function getFileType(n)
    local ext = n:match("%.([%w_]+)$")
    if ext then return string.upper(ext) end
    return "FILE"
end

local function isDirectoryEntry(path)
    local entries = safeListFiles(path)
    if type(entries) == "table" then
        if #entries == 1 and normalizeSlash(entries[1]) == normalizeSlash(path) then
            return false
        end
        return true
    end
    return false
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
    if depth > 5 then return end
    local key = normalizeSlash(folder)
    if seen[key] then return end
    seen[key] = true

    local list = safeListFiles(folder)
    if not list then return end

    for _, rawPath in ipairs(list) do
        local normPath = normalizeSlash(rawPath)
        if not seen[normPath] then
            if isDirectoryEntry(rawPath) then
                scanDeep(rawPath, depth + 1, results, seen)
            else
                seen[normPath] = true
                local fileName = getFileName(rawPath)
                if fileName ~= "" then
                    table.insert(results, {
                        name = fileName,
                        path = rawPath,
                        ftype = getFileType(fileName),
                        folder = folder
                    })
                end
            end
        end
    end
end

local function scanAll()
    local results, seen = {}, {}
    for _, p in ipairs(SCAN_PATHS) do
        if safeListFiles(p) then
            scanDeep(p, 0, results, seen)
        end
    end
    table.sort(results, function(a, b)
        return string.lower(a.name) < string.lower(b.name)
    end)
    return results
end

-- ═══════════════════════════════════════════════════════════════════════
-- UI CREATION (ALL FILE + SCRIPT CLASS PICKER + STUDIO LITE INJECTOR)
-- ═══════════════════════════════════════════════════════════════════════
local existingGui = CoreDest:FindFirstChild("ZaaProjectImporterUI")
if existingGui then
    existingGui:Destroy()
end

local UI = Instance.new("ScreenGui")
UI.Name = "ZaaProjectImporterUI"
UI.ResetOnSpawn = false
UI.DisplayOrder = 100
UI.IgnoreGuiInset = true
UI.Parent = CoreDest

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
    amber = Color3.fromRGB(255, 190, 75)
}

local function addCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 10)
    c.Parent = parent
    return c
end

local function addStroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or COLORS.line
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.Parent = parent
    return s
end

local function addGradient(parent, colors, rotation)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(colors)
    g.Rotation = rotation or 0
    g.Parent = parent
    return g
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

local animConn
animConn = RunService.RenderStepped:Connect(function(deltaTime)
    if not UI or not UI.Parent then
        if animConn then animConn:Disconnect() end
        return
    end
    for i = #AnimatedGradients, 1, -1 do
        local anim = AnimatedGradients[i]
        local grad = anim.Gradient
        if not grad or not grad.Parent then
            table.remove(AnimatedGradients, i)
        elseif anim.Mode == "rotate" then
            grad.Rotation = (grad.Rotation + (anim.Speed * deltaTime)) % 360
        elseif anim.Mode == "shift" then
            local x = grad.Offset.X + (anim.Speed * deltaTime * anim.Direction)
            if x > 0.55 then x = 0.55; anim.Direction = -1
            elseif x < -0.55 then x = -0.55; anim.Direction = 1 end
            grad.Offset = Vector2.new(x, grad.Offset.Y)
        end
    end
end)

-- FLOATING TOGGLE
local ToggleFrame = Instance.new("Frame")
ToggleFrame.Name = "ToggleFrame"
ToggleFrame.Size = UDim2.new(0, 48, 0, 48)
ToggleFrame.Position = UDim2.new(0, 18, 0.5, -24)
ToggleFrame.BackgroundColor3 = COLORS.panel
ToggleFrame.BackgroundTransparency = 0.04
ToggleFrame.BorderSizePixel = 0
ToggleFrame.Active = true
ToggleFrame.Parent = UI
addCorner(ToggleFrame, 18)
addStroke(ToggleFrame, COLORS.cyan, 2, 0.05)

local ToggleGrad = addGradient(ToggleFrame, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 10, 80)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 40, 180)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 80, 200))
}, 45)
registerGradientAnimation(ToggleGrad, 25, "rotate")

local ToggleIcon = Instance.new("ImageLabel")
ToggleIcon.Size = UDim2.new(0, 22, 0, 22)
ToggleIcon.Position = UDim2.new(0.5, -11, 0.5, -11)
ToggleIcon.BackgroundTransparency = 1
ToggleIcon.Image = getIcon("CHEVRON_RIGHT")
ToggleIcon.ImageColor3 = COLORS.text
ToggleIcon.Parent = ToggleFrame

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(1, 0, 1, 0)
ToggleBtn.BackgroundTransparency = 1
ToggleBtn.Text = ""
ToggleBtn.Parent = ToggleFrame

local tDragToggle, tDragStart, tStartPos, tMoved
ToggleFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tDragToggle = true
        tMoved = false
        tDragStart = input.Position
        tStartPos = ToggleFrame.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if tDragToggle and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - tDragStart
        if delta.Magnitude > 5 then tMoved = true end
        ToggleFrame.Position = UDim2.new(tStartPos.X.Scale, tStartPos.X.Offset + delta.X, tStartPos.Y.Scale, tStartPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tDragToggle = false
    end
end)

-- MAIN WINDOW
local Main = Instance.new("Frame")
Main.Name = "MainFrame"
Main.Size = UDim2.new(0, 404, 0, 496)
Main.Position = UDim2.new(0.5, -202, 0.5, -248)
Main.BackgroundColor3 = COLORS.shell
Main.BackgroundTransparency = 0.02
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Parent = UI
addCorner(Main, 18)
addStroke(Main, COLORS.violet, 1.8, 0.1)

local MainGlow = addGradient(Main, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(12, 6, 35)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(8, 8, 18)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(4, 16, 32))
}, 135)
registerGradientAnimation(MainGlow, 0.18, "shift")

-- TITLE BAR
local TitleBar = Instance.new("Frame")
TitleBar.Size = UDim2.new(1, 0, 0, 76)
TitleBar.BackgroundColor3 = COLORS.panel
TitleBar.BorderSizePixel = 0
TitleBar.Parent = Main

local TitleGrad = addGradient(TitleBar, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(8, 5, 20)),
    ColorSequenceKeypoint.new(0.45, Color3.fromRGB(40, 20, 90)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 60, 120))
})
registerGradientAnimation(TitleGrad, 0.45, "shift")

local TitleIcon = Instance.new("ImageLabel")
TitleIcon.Size = UDim2.new(0, 24, 0, 24)
TitleIcon.Position = UDim2.new(0, 14, 0, 14)
TitleIcon.BackgroundColor3 = COLORS.blue
TitleIcon.BackgroundTransparency = 0.18
TitleIcon.Image = getIcon("PACKAGE")
TitleIcon.ImageColor3 = COLORS.text
TitleIcon.Parent = TitleBar
addCorner(TitleIcon, 8)

local TitleText = Instance.new("TextLabel")
TitleText.Size = UDim2.new(1, -150, 0, 22)
TitleText.Position = UDim2.new(0, 48, 0, 10)
TitleText.BackgroundTransparency = 1
TitleText.Text = "BY ZAA PROJECT"
TitleText.TextColor3 = COLORS.text
TitleText.Font = Enum.Font.GothamBold
TitleText.TextSize = 16
TitleText.TextXAlignment = Enum.TextXAlignment.Left
TitleText.Parent = TitleBar

local TitleSubtitle = Instance.new("TextLabel")
TitleSubtitle.Size = UDim2.new(1, -150, 0, 16)
TitleSubtitle.Position = UDim2.new(0, 48, 0, 35)
TitleSubtitle.BackgroundTransparency = 1
TitleSubtitle.Text = "ALL FILE  •  CLASS PICKER  •  STUDIO LITE UI v4.2"
TitleSubtitle.TextColor3 = COLORS.muted
TitleSubtitle.Font = Enum.Font.GothamMedium
TitleSubtitle.TextSize = 9
TitleSubtitle.TextXAlignment = Enum.TextXAlignment.Left
TitleSubtitle.Parent = TitleBar

-- CLOSE & MINIMIZE
local CloseBtn = Instance.new("Frame")
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.Position = UDim2.new(1, -36, 0, 25)
CloseBtn.BackgroundColor3 = Color3.fromRGB(54, 54, 60)
CloseBtn.Parent = TitleBar
addCorner(CloseBtn, 8)
addStroke(CloseBtn, COLORS.red, 1, 0.45)

local CloseIcon = Instance.new("ImageLabel")
CloseIcon.Size = UDim2.new(0, 13, 0, 13)
CloseIcon.Position = UDim2.new(0.5, -6.5, 0.5, -6.5)
CloseIcon.BackgroundTransparency = 1
CloseIcon.Image = getIcon("CLOSE")
CloseIcon.ImageColor3 = COLORS.text
CloseIcon.Parent = CloseBtn

local CloseClick = Instance.new("TextButton")
CloseClick.Size = UDim2.new(1, 0, 1, 0)
CloseClick.BackgroundTransparency = 1
CloseClick.Text = ""
CloseClick.Parent = CloseBtn

local MinBtn = Instance.new("Frame")
MinBtn.Size = UDim2.new(0, 26, 0, 26)
MinBtn.Position = UDim2.new(1, -68, 0, 25)
MinBtn.BackgroundColor3 = Color3.fromRGB(42, 42, 48)
MinBtn.Parent = TitleBar
addCorner(MinBtn, 8)
addStroke(MinBtn, COLORS.cyan, 1, 0.5)

local MinIcon = Instance.new("ImageLabel")
MinIcon.Size = UDim2.new(0, 13, 0, 13)
MinIcon.Position = UDim2.new(0.5, -6.5, 0.5, -6.5)
MinIcon.BackgroundTransparency = 1
MinIcon.Image = getIcon("MINIMIZE")
MinIcon.ImageColor3 = COLORS.text
MinIcon.Parent = MinBtn

local MinClick = Instance.new("TextButton")
MinClick.Size = UDim2.new(1, 0, 1, 0)
MinClick.BackgroundTransparency = 1
MinClick.Text = ""
MinClick.Parent = MinBtn

-- DRAG MAIN
local dragToggle, dragStart, startPos
TitleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragToggle = true
        dragStart = input.Position
        startPos = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragToggle and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragToggle = false
    end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    if tMoved then return end
    Main.Visible = not Main.Visible
    ToggleIcon.Image = Main.Visible and getIcon("CHEVRON_RIGHT") or getIcon("CHEVRON_LEFT")
end)

-- CONTENT AREA
local Content = Instance.new("Frame")
Content.Name = "ImportFilePage"
Content.Size = UDim2.new(1, -24, 1, -132)
Content.Position = UDim2.new(0, 12, 0, 86)
Content.BackgroundColor3 = COLORS.panel
Content.BorderSizePixel = 0
Content.Parent = Main
addCorner(Content, 13)
addStroke(Content, COLORS.line, 1, 0.25)

-- SCAN BUTTON
local ScanBtn = Instance.new("Frame")
ScanBtn.Size = UDim2.new(1, -20, 0, 42)
ScanBtn.Position = UDim2.new(0, 10, 0, 10)
ScanBtn.BackgroundColor3 = COLORS.blue
ScanBtn.Parent = Content
addCorner(ScanBtn, 11)

local ScanGrad = addGradient(ScanBtn, {
    ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 5, 60)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(70, 30, 180)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 120, 220))
})
registerGradientAnimation(ScanGrad, 20, "shift")
addStroke(ScanBtn, COLORS.cyan, 1, 0.25)

local ScanIcon = Instance.new("ImageLabel")
ScanIcon.Size = UDim2.new(0, 18, 0, 18)
ScanIcon.Position = UDim2.new(0.5, -72, 0.5, -9)
ScanIcon.BackgroundTransparency = 1
ScanIcon.Image = getIcon("SEARCH")
ScanIcon.ImageColor3 = COLORS.text
ScanIcon.Parent = ScanBtn

local ScanText = Instance.new("TextLabel")
ScanText.Size = UDim2.new(0, 130, 1, 0)
ScanText.Position = UDim2.new(0.5, -46, 0, 0)
ScanText.BackgroundTransparency = 1
ScanText.Text = "SCAN ALL FILES"
ScanText.TextColor3 = COLORS.text
ScanText.Font = Enum.Font.GothamBold
ScanText.TextSize = 11
ScanText.TextXAlignment = Enum.TextXAlignment.Left
ScanText.Parent = ScanBtn

local ScanHint = Instance.new("TextLabel")
ScanHint.Size = UDim2.new(1, -20, 0, 14)
ScanHint.Position = UDim2.new(0, 10, 0, 56)
ScanHint.BackgroundTransparency = 1
ScanHint.Text = "Pilih file -> Pilih Script / LocalScript / ModuleScript -> Studio Lite UI"
ScanHint.TextColor3 = COLORS.dim
ScanHint.Font = Enum.Font.GothamMedium
ScanHint.TextSize = 8
ScanHint.TextXAlignment = Enum.TextXAlignment.Left
ScanHint.Parent = Content

local ScanClick = Instance.new("TextButton")
ScanClick.Size = UDim2.new(1, 0, 1, 0)
ScanClick.BackgroundTransparency = 1
ScanClick.Text = ""
ScanClick.Parent = ScanBtn

-- SCROLL LIST
local Scroll = Instance.new("ScrollingFrame")
Scroll.Size = UDim2.new(1, -20, 1, -86)
Scroll.Position = UDim2.new(0, 10, 0, 76)
Scroll.BackgroundTransparency = 1
Scroll.ScrollBarThickness = 4
Scroll.ScrollBarImageColor3 = COLORS.violet
Scroll.ScrollBarImageTransparency = 0.2
Scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
Scroll.Parent = Content

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 8)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Scroll

Layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    Scroll.CanvasSize = UDim2.new(0, 0, 0, Layout.AbsoluteContentSize.Y + 12)
end)

-- EMPTY STATE
local EmptyFrame = Instance.new("Frame")
EmptyFrame.Size = UDim2.new(1, 0, 0, 150)
EmptyFrame.BackgroundColor3 = COLORS.panelSoft
EmptyFrame.BackgroundTransparency = 0.08
EmptyFrame.BorderSizePixel = 0
EmptyFrame.Parent = Scroll
addCorner(EmptyFrame, 13)
addStroke(EmptyFrame, COLORS.line, 1, 0.35)

local EmptyIcon = Instance.new("ImageLabel")
EmptyIcon.Size = UDim2.new(0, 40, 0, 40)
EmptyIcon.Position = UDim2.new(0.5, -20, 0, 20)
EmptyIcon.BackgroundTransparency = 1
EmptyIcon.Image = getIcon("FOLDER")
EmptyIcon.ImageColor3 = COLORS.cyan
EmptyIcon.Parent = EmptyFrame

local EmptyLabel = Instance.new("TextLabel")
EmptyLabel.Size = UDim2.new(1, -28, 0, 42)
EmptyLabel.Position = UDim2.new(0, 14, 0, 70)
EmptyLabel.BackgroundTransparency = 1
EmptyLabel.Text = "Belum ada file terdeteksi.\nTekan 'SCAN ALL FILES' lalu pilih tipe script."
EmptyLabel.TextColor3 = COLORS.muted
EmptyLabel.Font = Enum.Font.GothamMedium
EmptyLabel.TextSize = 10
EmptyLabel.TextWrapped = true
EmptyLabel.Parent = EmptyFrame

local EmptyCaption = Instance.new("TextLabel")
EmptyCaption.Size = UDim2.new(1, -28, 0, 16)
EmptyCaption.Position = UDim2.new(0, 14, 1, -23)
EmptyCaption.BackgroundTransparency = 1
EmptyCaption.Text = "ALL-FILE SCANNER  /  READY"
EmptyCaption.TextColor3 = COLORS.dim
EmptyCaption.Font = Enum.Font.GothamBold
EmptyCaption.TextSize = 8
EmptyCaption.TextXAlignment = Enum.TextXAlignment.Center
EmptyCaption.Parent = EmptyFrame

-- STATS BAR
local StatsBar = Instance.new("Frame")
StatsBar.Size = UDim2.new(1, -24, 0, 34)
StatsBar.Position = UDim2.new(0, 12, 1, -46)
StatsBar.BackgroundColor3 = COLORS.panelSoft
StatsBar.BorderSizePixel = 0
StatsBar.Parent = Main
addCorner(StatsBar, 10)
addStroke(StatsBar, COLORS.line, 1, 0.35)

local StatsDot = Instance.new("Frame")
StatsDot.Size = UDim2.new(0, 7, 0, 7)
StatsDot.Position = UDim2.new(0, 12, 0.5, -3.5)
StatsDot.BackgroundColor3 = COLORS.green
StatsDot.BorderSizePixel = 0
StatsDot.Parent = StatsBar
addCorner(StatsDot, 4)

local StatsText = Instance.new("TextLabel")
StatsText.Size = UDim2.new(1, -28, 1, 0)
StatsText.Position = UDim2.new(0, 26, 0, 0)
StatsText.BackgroundTransparency = 1
StatsText.Text = "Status: Ready  |  Files: 0  |  Loaded: 0"
StatsText.TextColor3 = COLORS.muted
StatsText.Font = Enum.Font.GothamMedium
StatsText.TextSize = 9
StatsText.TextXAlignment = Enum.TextXAlignment.Left
StatsText.Parent = StatsBar

-- NOTIFICATION SYSTEM
local function notify(title, msg, color)
    color = color or COLORS.cyan
    local notif = Instance.new("Frame")
    notif.Size = UDim2.new(0, 300, 0, 64)
    notif.Position = UDim2.new(1, -316, 1, -84)
    notif.BackgroundColor3 = COLORS.panelRaised
    notif.BorderSizePixel = 0
    notif.Parent = UI
    addCorner(notif, 16)

    local notifStroke = addStroke(notif, color, 1, 0.18)

    local notifAccent = Instance.new("Frame")
    notifAccent.Size = UDim2.new(0, 4, 1, -16)
    notifAccent.Position = UDim2.new(0, 8, 0, 8)
    notifAccent.BackgroundColor3 = color
    notifAccent.BorderSizePixel = 0
    notifAccent.Parent = notif
    addCorner(notifAccent, 2)

    local icon = Instance.new("ImageLabel")
    icon.Size = UDim2.new(0, 18, 0, 18)
    icon.Position = UDim2.new(0, 22, 0, 10)
    icon.BackgroundTransparency = 1
    icon.Image = getIcon("BELL")
    icon.ImageColor3 = color
    icon.Parent = notif

    local t = Instance.new("TextLabel")
    t.Size = UDim2.new(1, -56, 0, 16)
    t.Position = UDim2.new(0, 50, 0, 8)
    t.BackgroundTransparency = 1
    t.Text = title
    t.TextColor3 = COLORS.text
    t.Font = Enum.Font.GothamBold
    t.TextSize = 11
    t.TextXAlignment = Enum.TextXAlignment.Left
    t.Parent = notif

    local d = Instance.new("TextLabel")
    d.Size = UDim2.new(1, -66, 0, 18)
    d.Position = UDim2.new(0, 50, 0, 27)
    d.BackgroundTransparency = 1
    d.Text = msg
    d.TextColor3 = COLORS.muted
    d.Font = Enum.Font.GothamMedium
    d.TextSize = 9
    d.TextXAlignment = Enum.TextXAlignment.Left
    d.TextWrapped = true
    d.Parent = notif

    task.spawn(function()
        task.wait(2.5)
        for i = 1, 12 do
            if not notif or not notif.Parent then break end
            notif.BackgroundTransparency = i / 12
            notifStroke.Transparency = 0.18 + (i / 12 * 0.82)
            notifAccent.BackgroundTransparency = i / 12
            icon.ImageTransparency = i / 12
            t.TextTransparency = i / 12
            d.TextTransparency = i / 12
            task.wait(0.02)
        end
        if notif and notif.Parent then notif:Destroy() end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════
-- SCRIPT CLASS PICKER MODAL (Script / LocalScript / ModuleScript)
-- ═══════════════════════════════════════════════════════════════════════
local activePickerOverlay = nil

local function openScriptClassPicker(fileInfo, onSelected)
    if activePickerOverlay and activePickerOverlay.Parent then
        activePickerOverlay:Destroy()
    end

    local overlay = Instance.new("Frame")
    overlay.Name = "ClassPickerOverlay"
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.fromRGB(4, 4, 8)
    overlay.BackgroundTransparency = 0.35
    overlay.BorderSizePixel = 0
    overlay.ZIndex = 20
    overlay.Parent = Main
    activePickerOverlay = overlay

    local modal = Instance.new("Frame")
    modal.Size = UDim2.new(1, -36, 0, 248)
    modal.Position = UDim2.new(0.5, 0, 0.5, 0)
    modal.AnchorPoint = Vector2.new(0.5, 0.5)
    modal.BackgroundColor3 = COLORS.panelRaised
    modal.BorderSizePixel = 0
    modal.ZIndex = 21
    modal.Parent = overlay
    addCorner(modal, 14)
    addStroke(modal, COLORS.cyan, 1.5, 0.15)

    local mTitle = Instance.new("TextLabel")
    mTitle.Size = UDim2.new(1, -24, 0, 22)
    mTitle.Position = UDim2.new(0, 12, 0, 12)
    mTitle.BackgroundTransparency = 1
    mTitle.Text = "PILIH TIPE SCRIPT TARGET"
    mTitle.TextColor3 = COLORS.text
    mTitle.Font = Enum.Font.GothamBold
    mTitle.TextSize = 12
    mTitle.TextXAlignment = Enum.TextXAlignment.Left
    mTitle.ZIndex = 22
    mTitle.Parent = modal

    local mFile = Instance.new("TextLabel")
    mFile.Size = UDim2.new(1, -24, 0, 16)
    mFile.Position = UDim2.new(0, 12, 0, 34)
    mFile.BackgroundTransparency = 1
    mFile.Text = "File: " .. fileInfo.name .. " (" .. fileInfo.ftype .. ")"
    mFile.TextColor3 = COLORS.muted
    mFile.Font = Enum.Font.GothamMedium
    mFile.TextSize = 9
    mFile.TextXAlignment = Enum.TextXAlignment.Left
    mFile.TextTruncate = Enum.TextTruncate.AtEnd
    mFile.ZIndex = 22
    mFile.Parent = modal

    local choices = {
        { label = "Script", desc = "Server / Standard Script -> Studio Lite UI", color = COLORS.blue, y = 60 },
        { label = "LocalScript", desc = "Client LocalScript -> Studio Lite UI", color = COLORS.cyan, y = 104 },
        { label = "ModuleScript", desc = "ModuleScript + SL_1ReadOnly -> Studio Lite UI", color = COLORS.violet, y = 148 }
    }

    for _, item in ipairs(choices) do
        local btnFrame = Instance.new("Frame")
        btnFrame.Size = UDim2.new(1, -24, 0, 38)
        btnFrame.Position = UDim2.new(0, 12, 0, item.y)
        btnFrame.BackgroundColor3 = COLORS.panelSoft
        btnFrame.BorderSizePixel = 0
        btnFrame.ZIndex = 22
        btnFrame.Parent = modal
        addCorner(btnFrame, 9)
        addStroke(btnFrame, item.color, 1, 0.25)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -16, 0, 16)
        lbl.Position = UDim2.new(0, 10, 0, 4)
        lbl.BackgroundTransparency = 1
        lbl.Text = item.label
        lbl.TextColor3 = COLORS.text
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 10
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.ZIndex = 23
        lbl.Parent = btnFrame

        local sub = Instance.new("TextLabel")
        sub.Size = UDim2.new(1, -16, 0, 14)
        sub.Position = UDim2.new(0, 10, 0, 20)
        sub.BackgroundTransparency = 1
        sub.Text = item.desc
        sub.TextColor3 = COLORS.muted
        sub.Font = Enum.Font.GothamMedium
        sub.TextSize = 8
        sub.TextXAlignment = Enum.TextXAlignment.Left
        sub.ZIndex = 23
        sub.Parent = btnFrame

        local click = Instance.new("TextButton")
        click.Size = UDim2.new(1, 0, 1, 0)
        click.BackgroundTransparency = 1
        click.Text = ""
        click.ZIndex = 24
        click.Parent = btnFrame

        click.MouseButton1Click:Connect(function()
            overlay:Destroy()
            activePickerOverlay = nil
            if onSelected then onSelected(item.label) end
        end)
    end

    local cancelBtn = Instance.new("TextButton")
    cancelBtn.Size = UDim2.new(1, -24, 0, 32)
    cancelBtn.Position = UDim2.new(0, 12, 0, 198)
    cancelBtn.BackgroundColor3 = Color3.fromRGB(55, 25, 35)
    cancelBtn.Text = "BATAL"
    cancelBtn.TextColor3 = COLORS.red
    cancelBtn.Font = Enum.Font.GothamBold
    cancelBtn.TextSize = 9
    cancelBtn.ZIndex = 22
    cancelBtn.Parent = modal
    addCorner(cancelBtn, 8)
    addStroke(cancelBtn, COLORS.red, 1, 0.35)

    cancelBtn.MouseButton1Click:Connect(function()
        overlay:Destroy()
        activePickerOverlay = nil
        if onSelected then onSelected(nil) end
    end)
end

-- CARD BUILDER
local totalLoaded = 0
local totalDetected = 0

local function buildFileCard(fileInfo)
    EmptyFrame.Visible = false

    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, 0, 0, 64)
    card.BackgroundColor3 = COLORS.panelSoft
    card.BorderSizePixel = 0
    card.Parent = Scroll
    addCorner(card, 12)

    local cardStroke = addStroke(card, COLORS.line, 1, 0.32)

    local cardAccent = Instance.new("Frame")
    cardAccent.Size = UDim2.new(0, 3, 1, -18)
    cardAccent.Position = UDim2.new(0, 8, 0, 9)
    cardAccent.BackgroundColor3 = COLORS.cyan
    cardAccent.BorderSizePixel = 0
    cardAccent.Parent = card
    addCorner(cardAccent, 2)

    card.MouseEnter:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.18), { BackgroundColor3 = COLORS.panelRaised }):Play()
        TweenService:Create(cardStroke, TweenInfo.new(0.18), { Transparency = 0.06 }):Play()
        TweenService:Create(cardAccent, TweenInfo.new(0.18), { BackgroundColor3 = COLORS.violet }):Play()
    end)
    card.MouseLeave:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.18), { BackgroundColor3 = COLORS.panelSoft }):Play()
        TweenService:Create(cardStroke, TweenInfo.new(0.18), { Transparency = 0.32 }):Play()
        TweenService:Create(cardAccent, TweenInfo.new(0.18), { BackgroundColor3 = COLORS.cyan }):Play()
    end)

    local typeBadge = Instance.new("Frame")
    typeBadge.Size = UDim2.new(0, 58, 0, 20)
    typeBadge.Position = UDim2.new(0, 18, 0, 9)
    typeBadge.BackgroundColor3 = Color3.fromRGB(37, 37, 42)
    typeBadge.BorderSizePixel = 0
    typeBadge.Parent = card
    addCorner(typeBadge, 6)
    addStroke(typeBadge, COLORS.violet, 1, 0.38)

    local badgeIcon = Instance.new("ImageLabel")
    badgeIcon.Size = UDim2.new(0, 12, 0, 12)
    badgeIcon.Position = UDim2.new(0, 5, 0.5, -6)
    badgeIcon.BackgroundTransparency = 1
    badgeIcon.Image = getIcon("FILE")
    badgeIcon.ImageColor3 = COLORS.text
    badgeIcon.Parent = typeBadge

    local typeText = Instance.new("TextLabel")
    typeText.Size = UDim2.new(1, -22, 1, 0)
    typeText.Position = UDim2.new(0, 21, 0, 0)
    typeText.BackgroundTransparency = 1
    typeText.Text = fileInfo.ftype
    typeText.TextColor3 = COLORS.text
    typeText.Font = Enum.Font.GothamBold
    typeText.TextSize = 8
    typeText.TextTruncate = Enum.TextTruncate.AtEnd
    typeText.Parent = typeBadge

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -172, 0, 18)
    nameLbl.Position = UDim2.new(0, 84, 0, 8)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Text = fileInfo.name
    nameLbl.TextColor3 = COLORS.text
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 11
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.Parent = card

    local pathLbl = Instance.new("TextLabel")
    pathLbl.Size = UDim2.new(1, -172, 0, 14)
    pathLbl.Position = UDim2.new(0, 84, 0, 30)
    pathLbl.BackgroundTransparency = 1
    pathLbl.Text = fileInfo.path
    pathLbl.TextColor3 = COLORS.dim
    pathLbl.Font = Enum.Font.GothamMedium
    pathLbl.TextSize = 8
    pathLbl.TextXAlignment = Enum.TextXAlignment.Left
    pathLbl.TextTruncate = Enum.TextTruncate.AtEnd
    pathLbl.Parent = card

    local insertFrame = Instance.new("Frame")
    insertFrame.Size = UDim2.new(0, 80, 0, 30)
    insertFrame.Position = UDim2.new(1, -90, 0.5, -15)
    insertFrame.BackgroundColor3 = COLORS.blue
    insertFrame.Parent = card
    addCorner(insertFrame, 8)
    addStroke(insertFrame, COLORS.cyan, 1, 0.38)

    local insertIcon = Instance.new("ImageLabel")
    insertIcon.Size = UDim2.new(0, 13, 0, 13)
    insertIcon.Position = UDim2.new(0, 7, 0.5, -6.5)
    insertIcon.BackgroundTransparency = 1
    insertIcon.Image = getIcon("DOWNLOAD")
    insertIcon.ImageColor3 = COLORS.text
    insertIcon.Parent = insertFrame

    local insertText = Instance.new("TextLabel")
    insertText.Size = UDim2.new(1, -25, 1, 0)
    insertText.Position = UDim2.new(0, 24, 0, 0)
    insertText.BackgroundTransparency = 1
    insertText.Text = "PILIH"
    insertText.TextColor3 = COLORS.text
    insertText.Font = Enum.Font.GothamBold
    insertText.TextSize = 9
    insertText.Parent = insertFrame

    local insertBtn = Instance.new("TextButton")
    insertBtn.Size = UDim2.new(1, 0, 1, 0)
    insertBtn.BackgroundTransparency = 1
    insertBtn.Text = ""
    insertBtn.Parent = insertFrame

    local busy = false
    insertBtn.MouseButton1Click:Connect(function()
        if busy then return end
        openScriptClassPicker(fileInfo, function(chosenClass)
            if not chosenClass then return end
            busy = true
            insertText.Text = "INJECT"
            insertIcon.Image = getIcon("REFRESH")
            insertFrame.BackgroundColor3 = COLORS.violet

            task.spawn(function()
                local ok, msg = importFileWithClass(fileInfo, chosenClass)
                if ok then
                    insertText.Text = "DONE"
                    insertIcon.Image = getIcon("CHECK")
                    insertFrame.BackgroundColor3 = COLORS.green
                    totalLoaded = totalLoaded + 1
                    StatsText.Text = string.format("Status: Ready  |  Files: %d  |  Loaded: %d", totalDetected, totalLoaded)
                    notify("STUDIO LITE INJECTED", fileInfo.name .. " -> " .. msg, COLORS.green)
                else
                    insertText.Text = "FAIL"
                    insertIcon.Image = getIcon("ALERT")
                    insertFrame.BackgroundColor3 = COLORS.red
                    notify("IMPORT GAGAL", msg, COLORS.red)
                end
                task.wait(2)
                insertText.Text = "PILIH"
                insertIcon.Image = getIcon("DOWNLOAD")
                insertFrame.BackgroundColor3 = COLORS.blue
                busy = false
            end)
        end)
    end)
end

-- SCAN LOGIC
local scanning = false
ScanClick.MouseButton1Click:Connect(function()
    if scanning then return end
    scanning = true
    ScanText.Text = "SCANNING..."
    ScanIcon.Image = getIcon("REFRESH")

    for _, c in ipairs(Scroll:GetChildren()) do
        if c:IsA("Frame") and c ~= EmptyFrame then
            c:Destroy()
        end
    end
    EmptyFrame.Visible = true
    totalLoaded = 0
    totalDetected = 0

    task.spawn(function()
        local foundFiles = scanAll()
        totalDetected = #foundFiles

        for _, f in ipairs(foundFiles) do
            buildFileCard(f)
        end

        StatsText.Text = string.format("Status: Ready  |  Files: %d  |  Loaded: %d", totalDetected, totalLoaded)
        ScanText.Text = "SCAN ALL FILES"
        ScanIcon.Image = getIcon("SEARCH")

        if #foundFiles == 0 then
            EmptyLabel.Text = "Tidak ada file terdeteksi.\nPeriksa folder workspace executor."
            EmptyCaption.Text = "NO FILES FOUND"
        else
            EmptyCaption.Text = "SCAN COMPLETE  /  ALL FILES READY"
            notify("SCAN SELESAI", #foundFiles .. " file terdeteksi", COLORS.cyan)
        end
        scanning = false
    end)
end)

-- MINIMIZE / CLOSE
CloseClick.MouseButton1Click:Connect(function()
    if animConn then animConn:Disconnect() end
    UI:Destroy()
end)

local minimized = false
MinClick.MouseButton1Click:Connect(function()
    minimized = not minimized
    Content.Visible = not minimized
    StatsBar.Visible = not minimized
    Main.Size = minimized and UDim2.new(0, 382, 0, 72) or UDim2.new(0, 404, 0, 496)
end)

print("⚡ BY ZAA PROJECT IMPORTER v4.2 loaded | All File -> Class Picker -> Studio Lite UI Injector")
