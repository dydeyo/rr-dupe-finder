package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path

local exclusions = require("exclusions")
local slot = "rrdupe-test-" .. tostring(os.time())
local modes
FindAllOf = function()
    return modes or { { IsValid = function() return true end, GetAddress = function() return 1 end,
        ["Save Slot Name"] = slot } }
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
local originalSlot = slot
slot = { ToString = function() return originalSlot end }
local _, wrappedPath = exclusions.load()
assert(wrappedPath == path)
slot = originalSlot
modes = {
    { IsValid = function() return true end, GetAddress = function() return 1 end,
        GetFullName = function() return "Core_Gamemode_C stale" end,
        ["Save Slot Name"] = "" },
    { IsValid = function() return true end, GetAddress = function() return 2 end,
        ["Save Slot Name"] = slot },
}
local _, activePath = exclusions.load()
assert(activePath == path)
modes[2]["Save Slot Name"] = "another-save"
modes[1]["Save Slot Name"] = slot
local ambiguous, ambiguity = pcall(exclusions.load)
assert(not ambiguous and ambiguity:find("multiple active save slot names", 1, true))
modes[2]["Save Slot Name"] = nil
modes[1]["Save Slot Name"] = ""
local unavailable, diagnostic = pcall(exclusions.load)
assert(not unavailable and diagnostic:find("string (empty)", 1, true))
modes = nil
exclusions.load()
entries[exclusions.id(first)] = true
exclusions.stage(path, entries)
local loaded = exclusions.load()
assert(exclusions.isExcluded(first, loaded))
assert(not exclusions.isExcluded(other, loaded))
exclusions.reset()
assert(not exclusions.isExcluded(first, (exclusions.load())))
exclusions.stage(path, entries)
assert(not exclusions.commitSaved("another-save", true))
assert(not pcall(exclusions.commitSaved, slot, false))
exclusions.reset()
assert(not exclusions.isExcluded(first, (exclusions.load())))
exclusions.stage(path, entries)
assert(exclusions.commitSaved(slot, true))
exclusions.reset()
assert(exclusions.isExcluded(first, (exclusions.load())))
slot = slot .. "-other"
assert(not next((exclusions.load())))
slot = slot:sub(1, -7)
local f = assert(io.open(path, "w"))
assert(f:write("RRDUPE-EXCLUSIONS-1\nbad entry\nEND\n"))
assert(f:close())
exclusions.reset()
assert(not pcall(exclusions.load))
assert(os.remove(path))

local saveHook, mapHook, saved, saveError, reset = nil, nil, 0, nil, 0
function RegisterHook(name, pre, post)
    assert(name == "/Script/Engine.GameplayStatics:SaveGameToSlot")
    saveHook = post
    return 1, 2
end
function RegisterLoadMapPostHook(callback) mapHook = callback end
exclusions.install(function() saved = saved + 1 end, function(err) saveError = err end,
    function() reset = reset + 1 end)
local pending = exclusions.load()
pending[exclusions.id(first)] = true
exclusions.stage(path, pending)
local function param(value) return { get = function() return value end } end
saveHook(nil, param(false), nil, param(slot))
assert(saveError and saved == 0)
saveError = nil
saveHook(nil, param(true), nil, param({ ToString = function() return "another-save" end }))
assert(saved == 0 and not saveError)
saveHook(nil, param(true), nil, param({ ToString = function() return slot end }))
assert(saved == 1 and not saveError)
pending[exclusions.id(first)] = nil
exclusions.stage(path, pending)
mapHook()
assert(reset == 1 and exclusions.isExcluded(first, (exclusions.load())))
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
