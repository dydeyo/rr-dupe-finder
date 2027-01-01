local M = {}

-- Full names begin with the Blueprint class name, followed by its object path.
function M.kind(fullName)
    if type(fullName) ~= "string" then return nil end
    local class = fullName:match("^(%S+) ")
    if not class then return nil end
    if class == "Storage_Cartridge_C" then return "storage" end
    if class == "ClearanceBin_Base_C" then return "sales bin" end
    if class:match("^Shelf_NewMovie_") or class:match("^Shelf_New%-Game_") then return "new release" end
    if (class:match("^Shelf_Movie") or class:match("^Shelf_Game"))
        and class:find("Display", 1, true) then return "display" end
    if class:match("^Shelf_Movie") or class:match("^Shelf_Game") then return "shelf" end
    return "other"
end

function M.exclusion(kind, options)
    if not kind then return "shelf unavailable" end
    if kind == "shelf" and options.IncludeStoreShelves == false then return "store shelf" end
    if kind == "storage" and options.IncludeStorageShelves ~= true then return "storage shelf" end
    if kind == "display" and options.IncludeDisplayShelves ~= true then return "display shelf" end
    if kind == "new release" and options.IncludeNewReleases ~= true then return "new-release shelf" end
    if kind == "sales bin" and options.IncludeSalesBin ~= true then return "sales bin" end
end

function M.actorOwner(cart)
    local container = cart["Container where Pickup Actor is Stored"]
    if not container or not container:IsValid() then return nil end
    local owner = container:GetOuter()
    if not owner or not owner:IsValid() then return nil end
    return owner
end

-- Tape dealer, video game shop and return station. Their contents are never scanned.
local IGNORED_FIXTURES = {
    ["MovieDisplay_C"] = true,
    ["Electronics-GameDisplay_C"] = true,
    ["DropBox_C"] = true,
}

function M.isIgnored(cart)
    local owner = M.actorOwner(cart)
    return owner ~= nil and IGNORED_FIXTURES[owner:GetFullName():match("^(%S+) ")] == true
end

function M.actorKind(cart)
    local owner = M.actorOwner(cart)
    if not owner then return "other" end
    return M.kind(owner:GetFullName())
end

function M.markerPoint(owner)
    local slots = owner["All Selve Containers"]
    assert(slots, "shelf slots unavailable")
    local sx, sy, maxz, count = 0, 0, nil, 0
    local function finite(value)
        return type(value) == "number" and value == value and math.abs(value) < 10000000
    end
    slots:ForEach(function(_, element)
        local slot = element:get()
        if not slot or not slot:IsValid() then return end
        local loc = slot:K2_GetComponentLocation()
        assert(loc and finite(loc.X) and finite(loc.Y) and finite(loc.Z), "shelf slot position unavailable")
        sx, sy, count = sx + loc.X, sy + loc.Y, count + 1
        maxz = maxz and math.max(maxz, loc.Z) or loc.Z
    end)
    assert(count > 0, "shelf has no readable slots")
    return { x = sx / count, y = sy / count, z = maxz }
end

return M
