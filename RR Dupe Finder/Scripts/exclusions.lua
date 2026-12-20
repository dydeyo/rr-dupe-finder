local shelf = require("shelf")
local M = {}

local source = debug.getinfo(1, "S").source
assert(source:sub(1, 1) == "@", "cannot locate exclusion files")
local directory = assert(source:sub(2):match("^(.*)[/\\][^/\\]+$"), "cannot locate Scripts directory")

local function valid(obj)
    return obj and obj:IsValid()
end

local function savePath()
    local gm = FindFirstOf("Core_Gamemode_C")
    assert(valid(gm), "game mode unavailable")
    local slot = gm["Save Slot Name"]
    assert(type(slot) == "string" and slot ~= "", "save slot name unavailable")
    local encoded = slot:gsub(".", function(c) return string.format("%02x", c:byte()) end)
    return directory .. package.config:sub(1, 1) .. "excluded-shelves-" .. encoded .. ".txt"
end

function M.id(owner)
    assert(valid(owner), "shelf unavailable")
    local name = owner:GetFullName()
    local kind = shelf.kind(name)
    assert(kind and kind ~= "other", "not a supported shelf")
    local class = assert(name:match("^(%S+) "), "shelf class unavailable")
    local loc, rot = owner:K2_GetActorLocation(), owner:K2_GetActorRotation()
    local function rounded(n)
        assert(type(n) == "number" and n == n and math.abs(n) < 10000000, "invalid shelf transform")
        return math.floor(n + 0.5)
    end
    return string.format("%s %d %d %d %d", class,
        rounded(loc.X), rounded(loc.Y), rounded(loc.Z), rounded(rot.Yaw))
end

function M.load()
    local path = savePath()
    local f, err, code = io.open(path, "r")
    if not f then
        if code == 2 then return {}, path end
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
    return result, path
end

function M.save(path, entries)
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

function M.isExcluded(owner, entries)
    if not next(entries) then return false end
    return entries[M.id(owner)] == true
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
        if kind and kind ~= "other" then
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
