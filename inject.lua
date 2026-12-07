--[[
    ╔══════════════════════════════════════════════════════════════════════╗
    ║   IKYY .RBXL COPY & IMPORT SUITE v2.4 - Color/Mat/Mesh/Script Audit ║
    ║   Tab 1: Copy Clean Workspace + CFrame/Color/Mat/Mesh -> .rbxl      ║
    ║   Tab 2: Scan .rbxl -> Rebuild Grouped + Script Safety Audit         ║
    ║   © IKYY — All Rights Reserved                                       ║
    ╚══════════════════════════════════════════════════════════════════════╝
]]

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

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
local EXPORT_DIR = "IkyyStudioLite/PlaceExports"

_G.IKYY_RAW_SOURCES = _G.IKYY_RAW_SOURCES or {}
_G.IKYY_IMPORTED_PLACES = _G.IKYY_IMPORTED_PLACES or {}
_G.IKYY_FLAGGED_SCRIPTS = _G.IKYY_FLAGGED_SCRIPTS or {}

local function ensureExportDir()
    if type(isfolder) == "function" and type(makefolder) == "function" then
        local parts = string.split(EXPORT_DIR, "/")
        local acc = ""
        for _, part in ipairs(parts) do
            if part ~= "" then
                acc = (acc == "") and part or (acc .. "/" .. part)
                pcall(function()
                    if not isfolder(acc) then
                        makefolder(acc)
                    end
                end)
            end
        end
    end
end

local function sanitizeFileName(name)
    local cleaned = tostring(name or "ClientPlace"):gsub("[^%w%-%_]", "_")
    if cleaned == "" then cleaned = "ClientPlace" end
    return cleaned
end

local function isPlayerCharacter(inst)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)) then
            return true
        end
    end
    return false
end

local SKIP_CLASSES = {
    Terrain = true,
    Camera = true,
    Attachment = true,
    Bone = true,
    Weld = true,
    WeldConstraint = true,
    Motor6D = true,
    TouchTransmitter = true,
    BlockMesh = true,
    SpecialMesh = true
}

local SUPPORTED_CLASSES = {
    Folder = true,
    Model = true,
    Part = true,
    WedgePart = true,
    CornerWedgePart = true,
    Seat = true,
    VehicleSeat = true,
    SpawnLocation = true,
    MeshPart = true,
    UnionOperation = true,
    Script = true,
    LocalScript = true,
    ModuleScript = true
}

local function isCleanInstance(inst)
    if typeof(inst) ~= "Instance" then return false end
    if SKIP_CLASSES[inst.ClassName] then return false end
    if not SUPPORTED_CLASSES[inst.ClassName] then return false end
    if isPlayerCharacter(inst) then return false end

    local n = inst.Name
    if string.find(n, "^IkyyImport_", 1, false)
        or string.find(n, "^IkyyRbxlImported_", 1, false)
        or string.find(n, "^Model_", 1, false) then
        return false
    end
    return true
end

-- ═══════════════════════════════════════════════════════════════════════
-- BINARY ENCODER (.RBXL EXPORTER WITH CFRAME, COLOR, MATERIAL, MESH)
-- ═══════════════════════════════════════════════════════════════════════
local function rbxString(str)
    str = tostring(str or "")
    return string.pack("<I4", #str) .. str
end

local function transformZigZag(v)
    v = math.floor(tonumber(v) or 0)
    if v >= 0 then return v * 2 else return (-v * 2) - 1 end
end

local function encodeInterleavedInt32(values)
    local count = #values
    if count == 0 then return "" end
    local b0, b1, b2, b3 = {}, {}, {}, {}
    for i = 1, count do
        local zz = transformZigZag(values[i]) % 0x100000000
        local packed = string.pack(">I4", zz)
        b0[i] = string.sub(packed, 1, 1)
        b1[i] = string.sub(packed, 2, 2)
        b2[i] = string.sub(packed, 3, 3)
        b3[i] = string.sub(packed, 4, 4)
    end
    return table.concat(b0) .. table.concat(b1) .. table.concat(b2) .. table.concat(b3)
end

local function encodeInterleavedFloat32(values)
    local count = #values
    if count == 0 then return "" end
    local b0, b1, b2, b3 = {}, {}, {}, {}
    for i = 1, count do
        local raw = string.pack(">f", tonumber(values[i]) or 0)
        local u = string.unpack(">I4", raw)
        local rot = bit32.lrotate(u, 1)
        local packed = string.pack(">I4", rot)
        b0[i] = string.sub(packed, 1, 1)
        b1[i] = string.sub(packed, 2, 2)
        b2[i] = string.sub(packed, 3, 3)
        b3[i] = string.sub(packed, 4, 4)
    end
    return table.concat(b0) .. table.concat(b1) .. table.concat(b2) .. table.concat(b3)
end

local function encodeRefArray(refs)
    local deltas = {}
    local prev = 0
    for i, r in ipairs(refs) do
        deltas[i] = r - prev
        prev = r
    end
    return encodeInterleavedInt32(deltas)
end

local function makeRawChunk(header4, payload)
    payload = payload or ""
    return header4 .. string.pack("<I4I4I4", 0, #payload, 0) .. payload
end

local function collectVirtualTree(onProgress)
    local items = {}
    local scanned = 0

    local function addItem(className, name, parentRef, realInst)
        local ref = #items
        table.insert(items, {
            ref = ref,
            className = className,
            name = name,
            parentRef = parentRef,
            inst = realInst
        })
        return ref
    end

    local wsRef = addItem("Folder", "WorkspaceRoot", -1, workspace)

    local function walk(parentInst, parentRef, depth)
        if depth > 14 then return end
        for _, child in ipairs(parentInst:GetChildren()) do
            scanned = scanned + 1
            if scanned % 150 == 0 then
                if onProgress then onProgress(scanned, #items) end
                task.wait()
            end

            if isCleanInstance(child) then
                local childRef = addItem(child.ClassName, child.Name, parentRef, child)
                walk(child, childRef, depth + 1)
            end
        end
    end

    walk(workspace, wsRef, 0)
    if onProgress then onProgress(scanned, #items) end
    return items
end

local function buildRbxlBinary(items, onStatus)
    local classOrder = {}
    local classIndexMap = {}
    local classInstances = {}

    for _, item in ipairs(items) do
        local cname = item.className
        if not classIndexMap[cname] then
            local idx = #classOrder
            classIndexMap[cname] = idx
            table.insert(classOrder, cname)
            classInstances[cname] = {}
        end
        table.insert(classInstances[cname], item)
    end

    local chunks = {}

    if onStatus then onStatus("🧱 Writing INST chunks...") end
    for idx, cname in ipairs(classOrder) do
        local list = classInstances[cname]
        local refs = {}
        for i, it in ipairs(list) do refs[i] = it.ref end
        local instPayload = string.pack("<I4", idx - 1)
            .. rbxString(cname)
            .. "\0"
            .. string.pack("<I4", #refs)
            .. encodeRefArray(refs)
        table.insert(chunks, makeRawChunk("INST", instPayload))
    end

    if onStatus then onStatus("⚙️ Writing PROP chunks...") end
    for idx, cname in ipairs(classOrder) do
        local list = classInstances[cname]
        local count = #list
        local classId = idx - 1

        local nameBuf = { string.pack("<I4", classId) .. rbxString("Name") .. string.pack("B", 0x01) }
        for _, it in ipairs(list) do
            table.insert(nameBuf, rbxString(it.name))
        end
        table.insert(chunks, makeRawChunk("PROP", table.concat(nameBuf)))

        if cname == "Script" or cname == "LocalScript" or cname == "ModuleScript" then
            local srcBuf = { string.pack("<I4", classId) .. rbxString("Source") .. string.pack("B", 0x1D) }
            for _, it in ipairs(list) do
                local src = ""
                if it.inst then
                    if _G.IKYY_RAW_SOURCES and type(_G.IKYY_RAW_SOURCES[it.inst]) == "string" then
                        src = _G.IKYY_RAW_SOURCES[it.inst]
                    else
                        pcall(function() src = tostring(it.inst.Source or "") end)
                    end
                end
                table.insert(srcBuf, rbxString(src))
            end
            table.insert(chunks, makeRawChunk("PROP", table.concat(srcBuf)))
        end

        local isPartClass = (
            cname == "Part" or cname == "WedgePart" or cname == "CornerWedgePart"
            or cname == "Seat" or cname == "VehicleSeat" or cname == "SpawnLocation"
            or cname == "MeshPart" or cname == "UnionOperation"
        )
        if isPartClass then
            local ancBytes = table.create(count)
            local colBytes = table.create(count)
            local matVals = table.create(count)
            local transVals = table.create(count)
            local sxVals, syVals, szVals = table.create(count), table.create(count), table.create(count)
            local crVals, cgVals, cbVals = table.create(count), table.create(count), table.create(count)
            local r00s, r01s, r02s = table.create(count), table.create(count), table.create(count)
            local r10s, r11s, r12s = table.create(count), table.create(count), table.create(count)
            local r20s, r21s, r22s = table.create(count), table.create(count), table.create(count)
            local xs, ys, zs = table.create(count), table.create(count), table.create(count)

            for i, it in ipairs(list) do
                if it.inst and it.inst:IsA("BasePart") then
                    ancBytes[i] = it.inst.Anchored and "\1" or "\0"
                    colBytes[i] = it.inst.CanCollide and "\1" or "\0"
                    matVals[i] = it.inst.Material and it.inst.Material.Value or Enum.Material.Plastic.Value
                    transVals[i] = it.inst.Transparency or 0
                    sxVals[i], syVals[i], szVals[i] = it.inst.Size.X, it.inst.Size.Y, it.inst.Size.Z

                    local col = it.inst.Color or Color3.fromRGB(163, 162, 165)
                    crVals[i], cgVals[i], cbVals[i] = col.R, col.G, col.B

                    local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = it.inst.CFrame:GetComponents()
                    xs[i], ys[i], zs[i] = x, y, z
                    r00s[i], r01s[i], r02s[i] = r00, r01, r02
                    r10s[i], r11s[i], r12s[i] = r10, r11, r12
                    r20s[i], r21s[i], r22s[i] = r20, r21, r22
                else
                    ancBytes[i] = "\1"
                    colBytes[i] = "\1"
                    matVals[i] = Enum.Material.Plastic.Value
                    transVals[i] = 0
                    sxVals[i], syVals[i], szVals[i] = 4, 1, 2
                    crVals[i], cgVals[i], cbVals[i] = 163/255, 162/255, 165/255
                    xs[i], ys[i], zs[i] = 0, 0, 0
                    r00s[i], r01s[i], r02s[i] = 1, 0, 0
                    r10s[i], r11s[i], r12s[i] = 0, 1, 0
                    r20s[i], r21s[i], r22s[i] = 0, 0, 1
                end
            end

            table.insert(chunks, makeRawChunk("PROP",
                string.pack("<I4", classId) .. rbxString("Anchored") .. string.pack("B", 0x02) .. table.concat(ancBytes)
            ))
            table.insert(chunks, makeRawChunk("PROP",
                string.pack("<I4", classId) .. rbxString("CanCollide") .. string.pack("B", 0x02) .. table.concat(colBytes)
            ))
            table.insert(chunks, makeRawChunk("PROP",
                string.pack("<I4", classId) .. rbxString("Material") .. string.pack("B", 0x1B) .. encodeInterleavedInt32(matVals)
            ))
            table.insert(chunks, makeRawChunk("PROP",
                string.pack("<I4", classId) .. rbxString("Transparency") .. string.pack("B", 0x04) .. encodeInterleavedFloat32(transVals)
            ))
            table.insert(chunks, makeRawChunk("PROP",
                string.pack("<I4", classId)
                .. rbxString("Color")
                .. string.pack("B", 0x18)
                .. encodeInterleavedFloat32(crVals)
                .. encodeInterleavedFloat32(cgVals)
                .. encodeInterleavedFloat32(cbVals)
            ))
            table.insert(chunks, makeRawChunk("PROP",
                string.pack("<I4", classId)
                .. rbxString("Size")
                .. string.pack("B", 0x0E)
                .. encodeInterleavedFloat32(sxVals)
                .. encodeInterleavedFloat32(syVals)
                .. encodeInterleavedFloat32(szVals)
            ))
            table.insert(chunks, makeRawChunk("PROP",
                string.pack("<I4", classId)
                .. rbxString("CFrame")
                .. string.pack("B", 0x10)
                .. encodeInterleavedFloat32(r00s)
                .. encodeInterleavedFloat32(r01s)
                .. encodeInterleavedFloat32(r02s)
                .. encodeInterleavedFloat32(r10s)
                .. encodeInterleavedFloat32(r11s)
                .. encodeInterleavedFloat32(r12s)
                .. encodeInterleavedFloat32(r20s)
                .. encodeInterleavedFloat32(r21s)
                .. encodeInterleavedFloat32(r22s)
                .. encodeInterleavedFloat32(xs)
                .. encodeInterleavedFloat32(ys)
                .. encodeInterleavedFloat32(zs)
            ))

            if cname == "MeshPart" then
                local meshBuf = { string.pack("<I4", classId) .. rbxString("MeshId") .. string.pack("B", 0x1F) }
                local texBuf = { string.pack("<I4", classId) .. rbxString("TextureID") .. string.pack("B", 0x1F) }
                for _, it in ipairs(list) do
                    local mid, tid = "", ""
                    if it.inst and it.inst:IsA("MeshPart") then
                        pcall(function() mid = tostring(it.inst.MeshId or "") end)
                        pcall(function() tid = tostring(it.inst.TextureID or "") end)
                    end
                    table.insert(meshBuf, rbxString(mid))
                    table.insert(texBuf, rbxString(tid))
                end
                table.insert(chunks, makeRawChunk("PROP", table.concat(meshBuf)))
                table.insert(chunks, makeRawChunk("PROP", table.concat(texBuf)))
            end
        end

        if idx % 3 == 0 then task.wait() end
    end

    if onStatus then onStatus("🌲 Writing PRNT hierarchy...") end
    local childRefs = {}
    local parentRefs = {}
    for _, item in ipairs(items) do
        table.insert(childRefs, item.ref)
        table.insert(parentRefs, item.parentRef)
    end
    local prntPayload = "\0"
        .. string.pack("<I4", #items)
        .. encodeRefArray(childRefs)
        .. encodeRefArray(parentRefs)
    table.insert(chunks, makeRawChunk("PRNT", prntPayload))
    table.insert(chunks, makeRawChunk("END\0", "\0\0\0\0"))

    local header = "<roblox!\x89\xff\x0d\x0a\x1a\x0a\0\0"
        .. string.pack("<i4i4", #classOrder, #items)
        .. "\0\0\0\0\0\0\0\0"

    return header .. table.concat(chunks)
end

local function exportClientRbxlBinary(onStatus)
    if type(writefile) ~= "function" then
        return false, "API writefile tidak tersedia"
    end

    ensureExportDir()
    if onStatus then onStatus("🔍 Scanning clean workspace...") end
    local items = collectVirtualTree(function(scanned, found)
        if onStatus then
            onStatus(string.format("🔍 Scan: %d obj | Nodes: %d", scanned, found))
        end
    end)

    if #items <= 1 then
        return false, "Tidak ada objek map bersih ditemukan"
    end

    local binaryData = buildRbxlBinary(items, onStatus)
    local placeSlug = sanitizeFileName(game.PlaceId)
    local filePath = string.format("%s/Place_%s_%d.rbxl", EXPORT_DIR, placeSlug, os.time())

    local okWrite, writeErr = pcall(writefile, filePath, binaryData)
    if not okWrite then
        return false, "Gagal menulis .rbxl: " .. tostring(writeErr)
    end

    return true, filePath, #items
end

-- ═══════════════════════════════════════════════════════════════════════
-- BINARY DECODER & GROUPED ASSET REBUILDER + SCRIPT AUDIT
-- ═══════════════════════════════════════════════════════════════════════
local function makeBuffer(str)
    local B = { Offset = 0, Source = str or "", Length = #(str or "") }
    function B:read(len, shift)
        len = len or 1
        shift = (shift == nil) and true or shift
        if len <= 0 or self.Offset + len > self.Length then return nil end
        local sub = string.sub(self.Source, self.Offset + 1, self.Offset + len)
        if shift then self.Offset = self.Offset + len end
        return sub
    end
    function B:readNum(fmt, shift)
        fmt = fmt or "I1"
        local sz = string.packsize(fmt)
        local c = self:read(sz, shift)
        if not c or #c < sz then return nil end
        return string.unpack(fmt, c)
    end
    return B
end

local function unZigZag(x)
    return (x % 2 == 0) and (x / 2) or (-(x + 1) / 2)
end

local function decodeString(buf)
    local len = buf:readNum("<I4")
    if not len or len < 0 then return "" end
    return buf:read(len) or ""
end

local function decodeInterleavedInt32(buf, count)
    local out = table.create(count)
    if count <= 0 then return out end
    local raw = buf:read(count * 4)
    if not raw or #raw < count * 4 then
        for i = 1, count do out[i] = 0 end
        return out
    end
    for i = 1, count do
        local chunk = string.sub(raw, i, i)
            .. string.sub(raw, count + i, count + i)
            .. string.sub(raw, count * 2 + i, count * 2 + i)
            .. string.sub(raw, count * 3 + i, count * 3 + i)
        local u = string.unpack(">I4", chunk)
        out[i] = unZigZag(u)
    end
    return out
end

local function decodeInterleavedFloat32(buf, count)
    local out = table.create(count)
    if count <= 0 then return out end
    local raw = buf:read(count * 4)
    if not raw or #raw < count * 4 then
        for i = 1, count do out[i] = 0 end
        return out
    end
    for i = 1, count do
        local chunk = string.sub(raw, i, i)
            .. string.sub(raw, count + i, count + i)
            .. string.sub(raw, count * 2 + i, count * 2 + i)
            .. string.sub(raw, count * 3 + i, count * 3 + i)
        local rot = string.unpack(">I4", chunk)
        local u = bit32.rrotate(rot, 1)
        out[i] = string.unpack(">f", string.pack(">I4", u))
    end
    return out
end

local function decodeRefArray(buf, count)
    local deltas = decodeInterleavedInt32(buf, count)
    local refs = table.create(count)
    local acc = 0
    for i = 1, count do
        acc = acc + (deltas[i] or 0)
        refs[i] = acc
    end
    return refs
end

local function parseRbxlBinary(binaryData)
    if type(binaryData) ~= "string" or #binaryData < 32 then
        return nil, "File .rbxl kosong atau terlalu pendek"
    end

    local buf = makeBuffer(binaryData)
    local magic = buf:read(8)
    local sig = buf:read(6)
    local ver = buf:read(2)
    if magic ~= "<roblox!" or sig ~= "\x89\xff\x0d\x0a\x1a\x0a" or ver ~= "\0\0" then
        return nil, "Header .rbxl biner tidak valid"
    end

    buf:readNum("<i4")
    buf:readNum("<i4")
    buf:read(8)

    local classRefs = {}
    local nodes = {}
    local prntChild, prntParent = {}, {}

    while buf.Offset < buf.Length do
        local hdr = buf:read(4)
        if not hdr then break end
        local compLen = buf:readNum("<I4")
        local decompLen = buf:readNum("<I4")
        buf:read(4)
        if not compLen or not decompLen then break end

        if compLen ~= 0 then
            return nil, "Chunk terkompresi belum didukung (gunakan hasil save .rbxl biner ini)"
        end

        local payload = buf:read(decompLen) or ""
        local cb = makeBuffer(payload)

        if hdr == "INST" then
            local classId = cb:readNum("<I4")
            local className = decodeString(cb)
            local _marker = cb:read(1)
            local count = cb:readNum("<I4") or 0
            local refs = decodeRefArray(cb, count)
            classRefs[classId] = { className = className, refs = refs }
            for _, r in ipairs(refs) do
                nodes[r] = {
                    ref = r,
                    className = className,
                    name = className,
                    parentRef = -1,
                    props = {}
                }
            end
        elseif hdr == "PROP" then
            local classId = cb:readNum("<I4")
            local propName = decodeString(cb)
            local typeByte = cb:readNum("B")
            local cInfo = classRefs[classId]
            if cInfo and typeByte then
                local refs = cInfo.refs
                local cnt = #refs
                if typeByte == 0x01 or typeByte == 0x1D or typeByte == 0x1F then
                    for i = 1, cnt do
                        local s = decodeString(cb)
                        if nodes[refs[i]] then nodes[refs[i]].props[propName] = s end
                    end
                elseif typeByte == 0x02 then
                    local bStr = cb:read(cnt) or ""
                    for i = 1, cnt do
                        if nodes[refs[i]] then
                            nodes[refs[i]].props[propName] = (string.byte(bStr, i) ~= 0)
                        end
                    end
                elseif typeByte == 0x04 then
                    local fArr = decodeInterleavedFloat32(cb, cnt)
                    for i = 1, cnt do
                        if nodes[refs[i]] then nodes[refs[i]].props[propName] = fArr[i] end
                    end
                elseif typeByte == 0x0E then
                    local xs = decodeInterleavedFloat32(cb, cnt)
                    local ys = decodeInterleavedFloat32(cb, cnt)
                    local zs = decodeInterleavedFloat32(cb, cnt)
                    for i = 1, cnt do
                        if nodes[refs[i]] then
                            nodes[refs[i]].props[propName] = Vector3.new(xs[i] or 4, ys[i] or 1, zs[i] or 2)
                        end
                    end
                elseif typeByte == 0x10 then
                    local r00s = decodeInterleavedFloat32(cb, cnt)
                    local r01s = decodeInterleavedFloat32(cb, cnt)
                    local r02s = decodeInterleavedFloat32(cb, cnt)
                    local r10s = decodeInterleavedFloat32(cb, cnt)
                    local r11s = decodeInterleavedFloat32(cb, cnt)
                    local r12s = decodeInterleavedFloat32(cb, cnt)
                    local r20s = decodeInterleavedFloat32(cb, cnt)
                    local r21s = decodeInterleavedFloat32(cb, cnt)
                    local r22s = decodeInterleavedFloat32(cb, cnt)
                    local xs = decodeInterleavedFloat32(cb, cnt)
                    local ys = decodeInterleavedFloat32(cb, cnt)
                    local zs = decodeInterleavedFloat32(cb, cnt)
                    for i = 1, cnt do
                        if nodes[refs[i]] then
                            nodes[refs[i]].props[propName] = CFrame.new(
                                xs[i] or 0, ys[i] or 0, zs[i] or 0,
                                r00s[i] or 1, r01s[i] or 0, r02s[i] or 0,
                                r10s[i] or 0, r11s[i] or 1, r12s[i] or 0,
                                r20s[i] or 0, r21s[i] or 0, r22s[i] or 1
                            )
                        end
                    end
                elseif typeByte == 0x18 then
                    local rs = decodeInterleavedFloat32(cb, cnt)
                    local gs = decodeInterleavedFloat32(cb, cnt)
                    local bs = decodeInterleavedFloat32(cb, cnt)
                    for i = 1, cnt do
                        if nodes[refs[i]] then
                            nodes[refs[i]].props[propName] = Color3.new(
                                math.clamp(rs[i] or 163/255, 0, 1),
                                math.clamp(gs[i] or 162/255, 0, 1),
                                math.clamp(bs[i] or 165/255, 0, 1)
                            )
                        end
                    end
                elseif typeByte == 0x1B then
                    local mVals = decodeInterleavedInt32(cb, cnt)
                    for i = 1, cnt do
                        if nodes[refs[i]] then
                            nodes[refs[i]].props[propName] = mVals[i]
                        end
                    end
                end
            end
        elseif hdr == "PRNT" then
            local _fmt = cb:read(1)
            local cnt = cb:readNum("<I4") or 0
            prntChild = decodeRefArray(cb, cnt)
            prntParent = decodeRefArray(cb, cnt)
        elseif hdr == "END\0" then
            break
        end
    end

    for i = 1, #prntChild do
        local cRef = prntChild[i]
        local pRef = prntParent[i]
        if nodes[cRef] then
            nodes[cRef].parentRef = pRef
        end
    end

    return nodes, nil
end

local function isScriptSuspicious(sourceText)
    local s = tostring(sourceText or "")
    local patterns = { "getfenv", "setfenv", "loadstring", "HttpGet", "HttpPost", "require%s*%(" }
    for _, pat in ipairs(patterns) do
        if string.find(s, pat) then
            return true
        end
    end
    return false
end

local function resolveMaterialEnum(val)
    if typeof(val) == "EnumItem" then return val end
    if type(val) == "number" then
        for _, item in ipairs(Enum.Material:GetEnumItems()) do
            if item.Value == val then
                return item
            end
        end
    end
    return Enum.Material.Plastic
end

local function createSafeInstance(className)
    if className == "Folder" or className == "WorkspaceRoot" or className == "Workspace" then
        return Instance.new("Folder")
    end
    local ok, inst = pcall(Instance.new, className)
    if ok and inst then
        return inst
    end
    return Instance.new("Folder")
end

local function getOrCreateGroupFolder(rootContainer, groups, groupName)
    if groups[groupName] then
        return groups[groupName]
    end
    local container = Instance.new("Folder")
    container.Name = groupName
    container.Parent = rootContainer
    groups[groupName] = container
    return container
end

local function getCategoryGroup(inst, groups, rootContainer)
    if inst:IsA("Model") then
        return getOrCreateGroupFolder(rootContainer, groups, "Models")
    elseif inst:IsA("Folder") then
        return getOrCreateGroupFolder(rootContainer, groups, "Folders")
    elseif inst:IsA("LuaSourceContainer") then
        local src = _G.IKYY_RAW_SOURCES[inst] or ""
        if isScriptSuspicious(src) then
            table.insert(_G.IKYY_FLAGGED_SCRIPTS, inst)
            return getOrCreateGroupFolder(rootContainer, groups, "Scripts_Review")
        end
        return getOrCreateGroupFolder(rootContainer, groups, "Scripts")
    elseif inst:IsA("BasePart") then
        return getOrCreateGroupFolder(rootContainer, groups, "Parts")
    end
    return getOrCreateGroupFolder(rootContainer, groups, "Misc")
end

local function rebuildGroupedAssetFromRbxl(filePath, onStatus)
    if type(readfile) ~= "function" then
        return false, "API readfile tidak tersedia"
    end

    if onStatus then onStatus("📖 Reading .rbxl binary...") end
    local okRead, rawData = pcall(readfile, filePath)
    if not okRead or type(rawData) ~= "string" then
        return false, "Gagal membaca file .rbxl"
    end

    if onStatus then onStatus("🧩 Parsing binary chunks...") end
    local nodes, parseErr = parseRbxlBinary(rawData)
    if not nodes then
        return false, tostring(parseErr)
    end

    local rootContainer = Instance.new("Folder")
    rootContainer.Name = "IkyyRbxlImported_" .. tostring(os.time())
    rootContainer.Parent = workspace
    table.insert(_G.IKYY_IMPORTED_PLACES, rootContainer)

    local groups = {}
    local builtInstances = {}
    local sortedRefs = {}
    for ref in pairs(nodes) do
        table.insert(sortedRefs, ref)
    end
    table.sort(sortedRefs)

    if onStatus then onStatus("🏗️ Rebuilding visual props + scripts...") end
    for idx, ref in ipairs(sortedRefs) do
        local nData = nodes[ref]
        local inst = createSafeInstance(nData.className)
        inst.Name = tostring(nData.props.Name or nData.name or nData.className)

        if inst:IsA("BasePart") then
            inst.Anchored = (nData.props.Anchored == nil) and true or (nData.props.Anchored and true or false)
            inst.CanCollide = (nData.props.CanCollide == nil) and true or (nData.props.CanCollide and true or false)
            inst.Material = resolveMaterialEnum(nData.props.Material)
            if type(nData.props.Transparency) == "number" then
                inst.Transparency = math.clamp(nData.props.Transparency, 0, 1)
            end
            if typeof(nData.props.Color) == "Color3" then
                inst.Color = nData.props.Color
            end
            if typeof(nData.props.Size) == "Vector3" then
                inst.Size = nData.props.Size
            end
            if typeof(nData.props.CFrame) == "CFrame" then
                inst.CFrame = nData.props.CFrame
            end
            if inst:IsA("MeshPart") then
                if type(nData.props.MeshId) == "string" and nData.props.MeshId ~= "" then
                    pcall(function() inst.MeshId = nData.props.MeshId end)
                end
                if type(nData.props.TextureID) == "string" and nData.props.TextureID ~= "" then
                    pcall(function() inst.TextureID = nData.props.TextureID end)
                end
            end
        elseif inst:IsA("LuaSourceContainer") then
            local src = tostring(nData.props.Source or "")
            _G.IKYY_RAW_SOURCES[inst] = src
            pcall(function() inst.Source = src end)
        end

        builtInstances[ref] = inst
        if idx % 100 == 0 then
            if onStatus then
                onStatus(string.format("🏗️ Building: %d / %d", idx, #sortedRefs))
            end
            task.wait()
        end
    end

    if onStatus then onStatus("🛡️ Auditing scripts & grouping...") end
    local linkedCount = 0
    for _, ref in ipairs(sortedRefs) do
        local nData = nodes[ref]
        local inst = builtInstances[ref]
        local pRef = nData.parentRef

        if nData.className == "WorkspaceRoot" and (pRef == nil or pRef < 0) then
            inst:Destroy()
            builtInstances[ref] = nil
        elseif pRef ~= nil and pRef >= 0 and builtInstances[pRef] then
            inst.Parent = builtInstances[pRef]
            linkedCount = linkedCount + 1
        else
            local targetGroup = getCategoryGroup(inst, groups, rootContainer)
            inst.Parent = targetGroup
            linkedCount = linkedCount + 1
        end
    end

    return true, rootContainer.Name, linkedCount
end

-- ═══════════════════════════════════════════════════════════════════════
-- FILE SCANNER FOR .RBXL FILES
-- ═══════════════════════════════════════════════════════════════════════
local function safeListFiles(dir)
    if type(listfiles) ~= "function" then return nil end
    local ok, res = pcall(listfiles, dir)
    if ok and type(res) == "table" then return res end
    return nil
end

local function scanRbxlFiles()
    local found = {}
    local seen = {}
    local dirs = {
        EXPORT_DIR,
        "IkyyStudioLite",
        "workspace",
        "Delta/workspace",
        "delta/workspace",
        "/sdcard/Delta/workspace",
        "."
    }

    local function walkDir(d, depth)
        if depth > 4 then return end
        local list = safeListFiles(d)
        if not list then return end
        for _, p in ipairs(list) do
            local norm = tostring(p):gsub("\\", "/")
            if not seen[norm] then
                seen[norm] = true
                if string.match(string.lower(norm), "%.rbxl$") then
                    table.insert(found, {
                        name = norm:match("([^/]+)$") or norm,
                        path = p
                    })
                else
                    walkDir(p, depth + 1)
                end
            end
        end
    end

    for _, d in ipairs(dirs) do
        walkDir(d, 0)
    end

    table.sort(found, function(a, b)
        return string.lower(a.name) < string.lower(b.name)
    end)
    return found
end

-- ═══════════════════════════════════════════════════════════════════════
-- DUAL-TAB UI (TAB 1: COPY .RBXL | TAB 2: IMPORT GROUPED + AUDIT)
-- ═══════════════════════════════════════════════════════════════════════
local existingGui = CoreDest:FindFirstChild("IkyyRbxlSuiteUI")
if existingGui then
    existingGui:Destroy()
end

local COLORS = {
    shell = Color3.fromRGB(11, 11, 17),
    panel = Color3.fromRGB(16, 16, 26),
    panelSoft = Color3.fromRGB(24, 24, 38),
    panelRaised = Color3.fromRGB(36, 36, 56),
    line = Color3.fromRGB(60, 60, 100),
    text = Color3.fromRGB(240, 238, 255),
    muted = Color3.fromRGB(160, 155, 200),
    cyan = Color3.fromRGB(100, 200, 255),
    violet = Color3.fromRGB(180, 100, 255),
    green = Color3.fromRGB(80, 220, 140),
    red = Color3.fromRGB(255, 80, 100)
}

local function addCorner(parent, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 10)
    c.Parent = parent
    return c
end

local function addStroke(parent, col, thick, trans)
    local s = Instance.new("UIStroke")
    s.Color = col or COLORS.line
    s.Thickness = thick or 1
    s.Transparency = trans or 0.15
    s.Parent = parent
    return s
end

local UI = Instance.new("ScreenGui")
UI.Name = "IkyyRbxlSuiteUI"
UI.ResetOnSpawn = false
UI.DisplayOrder = 108
UI.IgnoreGuiInset = true
UI.Parent = CoreDest

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(0, 48, 0, 48)
ToggleBtn.Position = UDim2.new(0, 16, 0.5, -24)
ToggleBtn.BackgroundColor3 = COLORS.panel
ToggleBtn.Text = "📦"
ToggleBtn.TextColor3 = COLORS.text
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 18
ToggleBtn.Parent = UI
addCorner(ToggleBtn, 16)
addStroke(ToggleBtn, COLORS.cyan, 1.5, 0.1)

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 380, 0, 340)
Main.Position = UDim2.new(0.5, -190, 0.5, -170)
Main.BackgroundColor3 = COLORS.shell
Main.BorderSizePixel = 0
Main.Parent = UI
addCorner(Main, 16)
addStroke(Main, COLORS.violet, 1.6, 0.15)

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 46)
TopBar.BackgroundColor3 = COLORS.panel
TopBar.BorderSizePixel = 0
TopBar.Parent = Main
addCorner(TopBar, 16)

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -90, 1, 0)
TitleLbl.Position = UDim2.new(0, 14, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "📦 IKYY .RBXL COPY & IMPORT v2.4"
TitleLbl.TextColor3 = COLORS.text
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 12
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.Parent = TopBar

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 28, 0, 28)
MinBtn.Position = UDim2.new(1, -68, 0.5, -14)
MinBtn.BackgroundColor3 = COLORS.panelSoft
MinBtn.Text = "➖"
MinBtn.TextColor3 = COLORS.text
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 12
MinBtn.Parent = TopBar
addCorner(MinBtn, 8)
addStroke(MinBtn, COLORS.cyan, 1, 0.35)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -36, 0.5, -14)
CloseBtn.BackgroundColor3 = COLORS.panelSoft
CloseBtn.Text = "✖️"
CloseBtn.TextColor3 = COLORS.text
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 12
CloseBtn.Parent = TopBar
addCorner(CloseBtn, 8)
addStroke(CloseBtn, COLORS.red, 1, 0.35)

local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -24, 0, 34)
TabBar.Position = UDim2.new(0, 12, 0, 52)
TabBar.BackgroundColor3 = COLORS.panel
TabBar.BorderSizePixel = 0
TabBar.Parent = Main
addCorner(TabBar, 10)
addStroke(TabBar, COLORS.line, 1, 0.3)

local TabCopyBtn = Instance.new("TextButton")
TabCopyBtn.Size = UDim2.new(0.5, -4, 1, -6)
TabCopyBtn.Position = UDim2.new(0, 3, 0, 3)
TabCopyBtn.BackgroundColor3 = COLORS.violet
TabCopyBtn.Text = "💾 1. COPY .RBXL"
TabCopyBtn.TextColor3 = COLORS.text
TabCopyBtn.Font = Enum.Font.GothamBold
TabCopyBtn.TextSize = 10
TabCopyBtn.Parent = TabBar
addCorner(TabCopyBtn, 8)

local TabImportBtn = Instance.new("TextButton")
TabImportBtn.Size = UDim2.new(0.5, -4, 1, -6)
TabImportBtn.Position = UDim2.new(0.5, 1, 0, 3)
TabImportBtn.BackgroundColor3 = COLORS.panelSoft
TabImportBtn.Text = "📥 2. IMPORT HASIL"
TabImportBtn.TextColor3 = COLORS.muted
TabImportBtn.Font = Enum.Font.GothamBold
TabImportBtn.TextSize = 10
TabImportBtn.Parent = TabBar
addCorner(TabImportBtn, 8)

local CopyPage = Instance.new("Frame")
CopyPage.Size = UDim2.new(1, -24, 1, -104)
CopyPage.Position = UDim2.new(0, 12, 0, 94)
CopyPage.BackgroundColor3 = COLORS.panel
CopyPage.BorderSizePixel = 0
CopyPage.Visible = true
CopyPage.Parent = Main
addCorner(CopyPage, 12)
addStroke(CopyPage, COLORS.line, 1, 0.3)

local CopyInfo = Instance.new("TextLabel")
CopyInfo.Size = UDim2.new(1, -20, 0, 54)
CopyInfo.Position = UDim2.new(0, 10, 0, 10)
CopyInfo.BackgroundColor3 = COLORS.panelSoft
CopyInfo.Text = "📁 Save Path: " .. EXPORT_DIR .. "\n🎨 Visuals: CFrame + Color + Material + MeshId/TextureID\n🛡️ Audit: Pisah script berisiko ke Scripts_Review"
CopyInfo.TextColor3 = COLORS.muted
CopyInfo.Font = Enum.Font.GothamMedium
CopyInfo.TextSize = 9
CopyInfo.TextXAlignment = Enum.TextXAlignment.Left
CopyInfo.Parent = CopyPage
addCorner(CopyInfo, 9)
addStroke(CopyInfo, COLORS.line, 1, 0.35)

local CopyStatus = Instance.new("TextLabel")
CopyStatus.Size = UDim2.new(1, -20, 0, 42)
CopyStatus.Position = UDim2.new(0, 10, 0, 74)
CopyStatus.BackgroundColor3 = COLORS.panelSoft
CopyStatus.Text = "⏳ Status: Siap copy map lengkap ke .rbxl biner"
CopyStatus.TextColor3 = COLORS.cyan
CopyStatus.Font = Enum.Font.GothamBold
CopyStatus.TextSize = 9
CopyStatus.TextXAlignment = Enum.TextXAlignment.Left
CopyStatus.TextWrapped = true
CopyStatus.Parent = CopyPage
addCorner(CopyStatus, 9)
addStroke(CopyStatus, COLORS.line, 1, 0.35)

local CopyActionBtn = Instance.new("TextButton")
CopyActionBtn.Size = UDim2.new(1, -20, 0, 42)
CopyActionBtn.Position = UDim2.new(0, 10, 1, -52)
CopyActionBtn.BackgroundColor3 = COLORS.violet
CopyActionBtn.Text = "💾 SAVE CLEAN .RBXL NOW"
CopyActionBtn.TextColor3 = COLORS.text
CopyActionBtn.Font = Enum.Font.GothamBold
CopyActionBtn.TextSize = 11
CopyActionBtn.Parent = CopyPage
addCorner(CopyActionBtn, 10)
addStroke(CopyActionBtn, COLORS.cyan, 1.2, 0.2)

local ImportPage = Instance.new("Frame")
ImportPage.Size = UDim2.new(1, -24, 1, -104)
ImportPage.Position = UDim2.new(0, 12, 0, 94)
ImportPage.BackgroundColor3 = COLORS.panel
ImportPage.BorderSizePixel = 0
ImportPage.Visible = false
ImportPage.Parent = Main
addCorner(ImportPage, 12)
addStroke(ImportPage, COLORS.line, 1, 0.3)

local ScanRbxlBtn = Instance.new("TextButton")
ScanRbxlBtn.Size = UDim2.new(1, -20, 0, 32)
ScanRbxlBtn.Position = UDim2.new(0, 10, 0, 8)
ScanRbxlBtn.BackgroundColor3 = COLORS.panelRaised
ScanRbxlBtn.Text = "🔍 SCAN FILE .RBXL"
ScanRbxlBtn.TextColor3 = COLORS.text
ScanRbxlBtn.Font = Enum.Font.GothamBold
ScanRbxlBtn.TextSize = 10
ScanRbxlBtn.Parent = ImportPage
addCorner(ScanRbxlBtn, 8)
addStroke(ScanRbxlBtn, COLORS.cyan, 1, 0.25)

local ImportStatus = Instance.new("TextLabel")
ImportStatus.Size = UDim2.new(1, -20, 0, 24)
ImportStatus.Position = UDim2.new(0, 10, 0, 44)
ImportStatus.BackgroundTransparency = 1
ImportStatus.Text = "⏳ Pilih file .rbxl untuk build + audit script"
ImportStatus.TextColor3 = COLORS.cyan
ImportStatus.Font = Enum.Font.GothamBold
ImportStatus.TextSize = 9
ImportStatus.TextXAlignment = Enum.TextXAlignment.Left
ImportStatus.TextTruncate = Enum.TextTruncate.AtEnd
ImportStatus.Parent = ImportPage

local FileScroll = Instance.new("ScrollingFrame")
FileScroll.Size = UDim2.new(1, -20, 1, -76)
FileScroll.Position = UDim2.new(0, 10, 0, 68)
FileScroll.BackgroundColor3 = COLORS.panelSoft
FileScroll.BorderSizePixel = 0
FileScroll.ScrollBarThickness = 4
FileScroll.ScrollBarImageColor3 = COLORS.violet
FileScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
FileScroll.Parent = ImportPage
addCorner(FileScroll, 9)
addStroke(FileScroll, COLORS.line, 1, 0.35)

local FileLayout = Instance.new("UIListLayout")
FileLayout.Padding = UDim.new(0, 6)
FileLayout.Parent = FileScroll

FileLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    FileScroll.CanvasSize = UDim2.new(0, 0, 0, FileLayout.AbsoluteContentSize.Y + 10)
end)

local function switchTab(tabIndex)
    local isCopy = (tabIndex == 1)
    CopyPage.Visible = isCopy
    ImportPage.Visible = not isCopy
    TabCopyBtn.BackgroundColor3 = isCopy and COLORS.violet or COLORS.panelSoft
    TabCopyBtn.TextColor3 = isCopy and COLORS.text or COLORS.muted
    TabImportBtn.BackgroundColor3 = (not isCopy) and COLORS.violet or COLORS.panelSoft
    TabImportBtn.TextColor3 = (not isCopy) and COLORS.text or COLORS.muted
end

TabCopyBtn.MouseButton1Click:Connect(function() switchTab(1) end)
TabImportBtn.MouseButton1Click:Connect(function() switchTab(2) end)

local dragging, dragStart, startPos
TopBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    Main.Visible = not Main.Visible
end)

local minimized = false
MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    TabBar.Visible = not minimized
    if minimized then
        CopyPage.Visible = false
        ImportPage.Visible = false
        Main.Size = UDim2.new(0, 380, 0, 46)
    else
        Main.Size = UDim2.new(0, 380, 0, 340)
        switchTab(1)
    end
end)

CloseBtn.MouseButton1Click:Connect(function()
    UI:Destroy()
end)

local copying = false
CopyActionBtn.MouseButton1Click:Connect(function()
    if copying then return end
    copying = true
    CopyActionBtn.Text = "🔄 SAVING .RBXL..."
    CopyStatus.TextColor3 = COLORS.cyan

    task.spawn(function()
        local ok, resMsg, count = exportClientRbxlBinary(function(st)
            CopyStatus.Text = st
        end)
        if ok then
            CopyStatus.TextColor3 = COLORS.green
            CopyStatus.Text = string.format("✅ Saved (%d items): %s", count or 0, resMsg)
            CopyActionBtn.Text = "✅ SAVED"
            CopyActionBtn.BackgroundColor3 = COLORS.green
        else
            CopyStatus.TextColor3 = COLORS.red
            CopyStatus.Text = "⚠️ " .. tostring(resMsg)
            CopyActionBtn.Text = "⚠️ RETRY"
            CopyActionBtn.BackgroundColor3 = COLORS.red
        end
        task.wait(2)
        CopyActionBtn.Text = "💾 SAVE CLEAN .RBXL NOW"
        CopyActionBtn.BackgroundColor3 = COLORS.violet
        copying = false
    end)
end)

local importing = false
local function refreshRbxlList()
    for _, child in ipairs(FileScroll:GetChildren()) do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end

    local files = scanRbxlFiles()
    ImportStatus.TextColor3 = COLORS.cyan
    ImportStatus.Text = string.format("📁 Ditemukan %d file .rbxl", #files)

    for _, f in ipairs(files) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -8, 0, 36)
        row.BackgroundColor3 = COLORS.panelRaised
        row.BorderSizePixel = 0
        row.Parent = FileScroll
        addCorner(row, 8)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -82, 1, 0)
        lbl.Position = UDim2.new(0, 8, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = "📦 " .. f.name
        lbl.TextColor3 = COLORS.text
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 9
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextTruncate = Enum.TextTruncate.AtEnd
        lbl.Parent = row

        local loadBtn = Instance.new("TextButton")
        loadBtn.Size = UDim2.new(0, 68, 0, 26)
        loadBtn.Position = UDim2.new(1, -74, 0.5, -13)
        loadBtn.BackgroundColor3 = COLORS.violet
        loadBtn.Text = "📥 BUILD"
        loadBtn.TextColor3 = COLORS.text
        loadBtn.Font = Enum.Font.GothamBold
        loadBtn.TextSize = 9
        loadBtn.Parent = row
        addCorner(loadBtn, 7)

        loadBtn.MouseButton1Click:Connect(function()
            if importing then return end
            importing = true
            loadBtn.Text = "🔄..."
            ImportStatus.TextColor3 = COLORS.cyan

            task.spawn(function()
                local ok, folderName, builtCount = rebuildGroupedAssetFromRbxl(f.path, function(st)
                    ImportStatus.Text = st
                end)
                if ok then
                    local flagged = #_G.IKYY_FLAGGED_SCRIPTS
                    ImportStatus.TextColor3 = COLORS.green
                    ImportStatus.Text = string.format("✅ %s (%d obj | %d review)", folderName, builtCount or 0, flagged)
                    loadBtn.Text = "✅ DONE"
                    loadBtn.BackgroundColor3 = COLORS.green
                else
                    ImportStatus.TextColor3 = COLORS.red
                    ImportStatus.Text = "⚠️ " .. tostring(folderName)
                    loadBtn.Text = "⚠️ FAIL"
                    loadBtn.BackgroundColor3 = COLORS.red
                end
                task.wait(2)
                loadBtn.Text = "📥 BUILD"
                loadBtn.BackgroundColor3 = COLORS.violet
                importing = false
            end)
        end)
    end
end

ScanRbxlBtn.MouseButton1Click:Connect(refreshRbxlList)

print("📦 IKYY .RBXL COPY & IMPORT SUITE v2.4 loaded")
