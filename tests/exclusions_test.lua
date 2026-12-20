package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path

local exclusions = require("exclusions")
local slot = "rrdupe-test-" .. tostring(os.time())
FindFirstOf = function()
    return { IsValid = function() return true end, ["Save Slot Name"] = slot }
end
local function owner(x, yaw)
    return {
        IsValid = function() return true end,
        GetFullName = function() return "Shelf_Movie_4Row_01_C /Game/Shelf" .. yaw end,
        K2_GetActorLocation = function() return { X = x, Y = 2, Z = 3 } end,
        K2_GetActorRotation = function() return { Yaw = yaw } end,
    }
end
local first, other = owner(1, 0), owner(1, 180)
assert(exclusions.id(first) ~= exclusions.id(other))
local entries, path = exclusions.load()
assert(not next(entries))
entries[exclusions.id(first)] = true
exclusions.save(path, entries)
local loaded = exclusions.load()
assert(exclusions.isExcluded(first, loaded))
assert(not exclusions.isExcluded(other, loaded))
slot = slot .. "-other"
assert(not next((exclusions.load())))
slot = slot:sub(1, -7)
local f = assert(io.open(path, "w"))
assert(f:write("RRDUPE-EXCLUSIONS-1\nbad entry\nEND\n"))
assert(f:close())
assert(not pcall(exclusions.load))
assert(os.remove(path))

local cart = { IsValid = function() return true end,
    GetFullName = function() return "Cartridge_Base_C /Game/Cart" end,
    ["Container where Pickup Actor is Stored"] = {
        IsValid = function() return true end, GetOuter = function() return first end,
    } }
local target = first
local valid = { IsValid = function() return true end }
local mathlib = {
    IsValid = valid.IsValid,
    GetForwardVector = function() return {} end,
    Multiply_VectorInt = function() return {} end,
    Add_VectorVector = function() return {} end,
}
local system
system = { IsValid = valid.IsValid,
    LineTraceSingle = function(_, _, _, _, _, _, _, _, hit)
        hit.HitObjectHandle = { ReferenceObject = { Get = function() return target end } }
        hit.Component = { Get = function() return system.component end }
        return true
    end }
local camera = { IsValid = valid.IsValid, GetCameraLocation = function() return {} end,
    GetCameraRotation = function() return {} end }
package.loaded.UEHelpers = {
    GetPlayerController = function() return { IsValid = valid.IsValid, Pawn = valid, PlayerCameraManager = camera } end,
    GetKismetMathLibrary = function() return mathlib end,
    GetKismetSystemLibrary = function() return system end,
}
assert(exclusions.target() == first)
target = cart
assert(exclusions.target() == first)
target = { IsValid = valid.IsValid, GetFullName = function() return "StaticMeshActor /Game/Box" end,
    GetOwner = function() return cart end }
assert(exclusions.target() == first)
target = { IsValid = valid.IsValid, GetFullName = function() return "StaticMeshActor /Game/Other" end }
system.component = { IsValid = valid.IsValid, GetFullName = function() return "StaticMeshComponent /Game/Slot" end,
    GetOuter = function() return first end }
assert(exclusions.target() == first)
system.component = nil
local ok, err = pcall(exclusions.target)
assert(not ok and err:find("StaticMeshActor /Game/Other", 1, true))
target.GetOwner = function() return first end
system.component = { IsValid = valid.IsValid, GetFullName = function() return "StaticMeshComponent /Game/Slot" end,
    GetOuter = function() return other end }
ok, err = pcall(exclusions.target)
assert(not ok and err:find("ambiguous shelf target", 1, true))
system.LineTraceSingle = function() return false end
assert(not pcall(exclusions.target))
print("exclusions tests passed")
