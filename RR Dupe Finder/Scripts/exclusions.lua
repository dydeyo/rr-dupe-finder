local shelf = require("shelf")
local M = {}

local source = debug.getinfo(1, "S").source
assert(source:sub(1, 1) == "@", "cannot locate exclusion files")
local directory = assert(source:sub(2):match("^(.*)[/\\][^/\\]+$"), "cannot locate Scripts directory")
local active

local function valid(obj)
    return obj and obj:IsValid()
end

local function savePath()
    local modes = FindAllOf("Core_Gamemode_C") or {}
    local slot, mode, details = nil, nil, {}
    for _, gm in pairs(modes) do
        if valid(gm) then
            local nameOk, name = pcall(function() return gm:GetFullName() end)
            local ok, value = pcall(function() return gm["Save Slot Name"] end)
            local valueType = ok and type(value) or "read error"
            if ok and value ~= nil and type(value) ~= "string" then
                local converted, text = pcall(function() return value:ToString() end)
                value = converted and text or nil
                if not converted then valueType = valueType .. " (ToString failed: " .. tostring(text) .. ")" end
            end
            if type(value) == "string" and value ~= "" then
                assert(not slot or slot == value, "multiple active save slot names; cannot choose safely")
                assert(not mode or mode:GetAddress() == gm:GetAddress(),
                    "multiple game modes for the active save; cannot choose safely")
                slot, mode = value, gm
            else
                details[#details + 1] = (nameOk and tostring(name) or "<unknown game mode>")
                    .. ": " .. valueType .. (value == "" and " (empty)" or "")
                    .. (not ok and " (" .. tostring(value) .. ")" or "")
            end
        end
    end
    assert(slot, "save slot name unavailable; game modes: "
        .. (#details > 0 and table.concat(details, " | ") or "none found"))
    local encoded = slot:gsub(".", function(c) return string.format("%02x", c:byte()) end)
    return directory .. package.config:sub(1, 1) .. "excluded-shelves-" .. encoded .. ".txt",
        slot, mode:GetAddress()
end

function M.id(owner)
    assert(valid(owner), "shelf unavailable")
    local name = owner:GetFullName()
    local kind = shelf.kind(name)
    assert(kind and kind ~= "other" and kind ~= "sales bin", "not a supported shelf")
    local class = assert(name:match("^(%S+) "), "shelf class unavailable")
    local loc, rot = owner:K2_GetActorLocation(), owner:K2_GetActorRotation()
    local function rounded(n)
        assert(type(n) == "number" and n == n and math.abs(n) < 10000000, "invalid shelf transform")
        return math.floor(n + 0.5)
    end
    return string.format("%s %d %d %d %d", class,
        rounded(loc.X), rounded(loc.Y), rounded(loc.Z), rounded(rot.Yaw))
end

local function readFile(path)
    local f, err, code = io.open(path, "r")
    if not f then
        if code == 2 then return {} end
        error("cannot read exclusions: " .. tostring(err))
    end
    local data = assert(f:read("*a"))
    assert(f:close())
    local header, body = data:match("^(RRDUPE%-EXCLUSIONS%-1\n)(.*)")
    assert(header and body:sub(-4) == "END\n", "invalid exclusions file")
    local result, payload = {}, body:sub(1, -5)
    assert(payload == "" or payload:sub(-1) == "\n", "invalid exclusions file")
    for line in payload:gmatch("([^\n]*)\n") do
        assert(line:match("^%S+ %-?%d+ %-?%d+ %-?%d+ %-?%d+$"), "invalid shelf entry")
        assert(not result[line], "duplicate shelf entry")
        result[line] = true
    end
    return result
end

local function writeFile(path, entries)
    local lines = {}
    for id in pairs(entries) do lines[#lines + 1] = id end
    table.sort(lines)
    local f, err = io.open(path, "w")
    assert(f, "cannot write exclusions: " .. tostring(err))
    local ok, writeErr = f:write("RRDUPE-EXCLUSIONS-1\n", table.concat(lines, "\n"),
        #lines > 0 and "\n" or "", "END\n")
    local closed, closeErr = f:close()
    assert(ok and closed, "cannot save exclusions: " .. tostring(writeErr or closeErr))
end

local function copy(entries)
    local result = {}
    for id in pairs(entries) do result[id] = true end
    return result
end

function M.load()
    local path, slot, mode = savePath()
    if not active or active.path ~= path or active.mode ~= mode then
        active = { path = path, slot = slot, mode = mode, entries = readFile(path), dirty = false }
    end
    return copy(active.entries), path
end

function M.stage(path, entries)
    assert(active and active.path == path, "save changed; rescan before excluding shelves")
    active.entries = copy(entries)
    active.dirty = true
end

function M.commitSaved(slot, success)
    assert(type(success) == "boolean", "game save result unavailable")
    assert(type(slot) == "string" and slot ~= "", "saved slot name unavailable")
    if not success and active and active.slot == slot and active.dirty then
        error("game save failed; shelf exclusions were not saved")
    end
    if not success or not active or active.slot ~= slot or not active.dirty then return false end
    writeFile(active.path, active.entries)
    active.dirty = false
    return true
end

function M.reset()
    active = nil
end

function M.install(onSaved, onError, onReset)
    local function onSave(_, resultParam, _, slotParam)
        if not active or not active.dirty then return end
        local ok, err = pcall(function()
            local result, slot = resultParam:get(), slotParam:get()
            if type(slot) ~= "string" and slot ~= nil then slot = slot:ToString() end
            if M.commitSaved(slot, result) then onSaved() end
        end)
        if not ok then onError(err) end
    end
    RegisterLoadMapPostHook(function()
        M.reset()
        onReset()
    end)
    local preId, postId = RegisterHook("/Script/Engine.GameplayStatics:SaveGameToSlot", function() end, onSave)
    assert(type(preId) == "number" and type(postId) == "number", "game save hook registration failed")
end

function M.isExcluded(owner, entries)
    if not next(entries) then return false end
    return entries[M.id(owner)] == true
end

function M.markerPoints(entries)
    local classes, found, points, warnings = {}, {}, {}, {}
    for id in pairs(entries) do
        local class = assert(id:match("^(%S+) "), "invalid excluded shelf ID")
        classes[class] = true
    end
    for class in pairs(classes) do
        local ok, actors = pcall(FindAllOf, class)
        if not ok then
            warnings[#warnings + 1] = "Cannot find " .. class .. ": " .. tostring(actors)
        else
            for _, actor in pairs(actors or {}) do
                local readOk, id = pcall(M.id, actor)
                if not readOk then
                    warnings[#warnings + 1] = "Cannot identify " .. class .. ": " .. tostring(id)
                elseif entries[id] then
                    found[id] = true
                    local pointOk, point = pcall(shelf.markerPoint, actor)
                    if pointOk then
                        points[#points + 1] = point
                    else
                        warnings[#warnings + 1] = "Cannot mark " .. id .. ": " .. tostring(point)
                    end
                end
            end
        end
    end
    for id in pairs(entries) do
        if not found[id] then warnings[#warnings + 1] = "Excluded shelf not found: " .. id end
    end
    return points, warnings
end

local function resolveTarget(actor, component)
    local queue, seen, names, shelves = {}, {}, {}, {}
    local function add(obj, depth)
        if not obj or depth > 4 then return end
        local ok, isValid = pcall(valid, obj)
        if not ok or not isValid then return end
        local nameOk, name = pcall(function() return obj:GetFullName() end)
        if not nameOk or type(name) ~= "string" or seen[name] then return end
        seen[name] = true
        queue[#queue + 1] = { obj = obj, name = name, depth = depth }
    end
    add(actor, 0)
    add(component, 0)
    local i = 1
    while i <= #queue and i <= 24 do
        local item = queue[i]
        i = i + 1
        names[#names + 1] = item.name
        local kind = shelf.kind(item.name)
        if kind and kind ~= "other" and kind ~= "sales bin" then
            shelves[#shelves + 1] = item.obj
        elseif item.depth < 4 then
            local getters = {
                function() return shelf.actorOwner(item.obj) end,
                function() return item.obj:GetOwner() end,
                function() return item.obj:GetOuter() end,
                function() return item.obj:GetAttachParentActor() end,
            }
            for _, get in ipairs(getters) do
                local ok, related = pcall(get)
                if ok then add(related, item.depth + 1) end
            end
        end
    end
    assert(#shelves == 1, (#shelves == 0 and "no supported shelf found" or "ambiguous shelf target")
        .. "; trace objects: " .. table.concat(names, " | "))
    return shelves[1]
end

function M.target()
    local ue = require("UEHelpers")
    local controller = ue.GetPlayerController()
    assert(valid(controller) and valid(controller.Pawn) and valid(controller.PlayerCameraManager),
        "player camera unavailable")
    local camera, mathlib, system = controller.PlayerCameraManager,
        ue.GetKismetMathLibrary(), ue.GetKismetSystemLibrary()
    assert(valid(mathlib) and valid(system), "line trace unavailable")
    local start = camera:GetCameraLocation()
    local forward = mathlib:Multiply_VectorInt(mathlib:GetForwardVector(camera:GetCameraRotation()), 1000)
    local finish = mathlib:Add_VectorVector(start, forward)
    local hit, color = {}, { R = 0, G = 0, B = 0, A = 0 }
    assert(system:LineTraceSingle(controller.Pawn, start, finish, 0, false, {}, 0, hit, true,
        color, color, 0), "no shelf in sight")
    local actor = hit.HitObjectHandle.ReferenceObject:Get()
    assert(valid(actor), "target unavailable")
    local component
    pcall(function() component = hit.Component:Get() end)
    local owner = resolveTarget(actor, component)
    M.id(owner)
    return owner
end

return M
