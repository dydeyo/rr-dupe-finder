local M = {}

-- Full names begin with the Blueprint class name, followed by its object path.
function M.kind(fullName)
    if type(fullName) ~= "string" then return nil end
    local class = fullName:match("^(%S+) ")
    if not class then return nil end
    if class == "Storage_Cartridge_C" then return "storage" end
    if class:match("^Shelf_NewMovie_") or class:match("^Shelf_New%-Game_") then return "new release" end
    if (class:match("^Shelf_Movie") or class:match("^Shelf_Game"))
        and class:find("Display", 1, true) then return "display" end
    if class:match("^Shelf_Movie") or class:match("^Shelf_Game") then return "shelf" end
    return "other"
end

function M.exclusion(kind, options)
    if not kind then return "shelf unavailable" end
    if kind == "storage" and options.IncludeStorageShelves ~= true then return "storage shelf" end
    if kind == "display" and options.IncludeDisplayShelves ~= true then return "display shelf" end
    if kind == "new release" and options.IncludeNewReleases ~= true then return "new-release shelf" end
end

function M.actorOwner(cart)
    local container = cart["Container where Pickup Actor is Stored"]
    if not container or not container:IsValid() then return nil end
    local owner = container:GetOuter()
    if not owner or not owner:IsValid() then return nil end
    return owner
end

function M.actorKind(cart)
    local owner = M.actorOwner(cart)
    if not owner then return "other" end
    return M.kind(owner:GetFullName())
end

return M
