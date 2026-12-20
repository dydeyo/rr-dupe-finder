package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path

local exclusions = require("exclusions")
local function makeShelf(class, name, x, slots)
    local array = { ForEach = function(_, callback)
        for i, loc in ipairs(slots) do
            local slot = {
                IsValid = function() return true end,
                K2_GetComponentLocation = function() return loc end,
            }
            callback(i, { get = function() return slot end })
        end
    end }
    return {
        IsValid = function() return true end,
        GetFullName = function() return class .. " /Game/" .. name end,
        K2_GetActorLocation = function() return { X = x, Y = 0, Z = 0 } end,
        K2_GetActorRotation = function() return { Yaw = 0 } end,
        ["All Selve Containers"] = array,
    }
end
local movie = makeShelf("Shelf_Movie_4Row_01_C", "Movie", 1, {
    { X = 10, Y = 20, Z = 30 }, { X = 20, Y = 40, Z = 50 },
})
local game = makeShelf("Shelf_Game_5Row_01_C", "Game", 2, { { X = 3, Y = 4, Z = 5 } })
local unreadable = makeShelf("Shelf_Game_5Row_01_C", "EmptyArray", 3, {})
local ignored = makeShelf("Shelf_Game_5Row_01_C", "Included", 4, {})
function FindAllOf(class)
    if class == "Shelf_Movie_4Row_01_C" then return { movie } end
    if class == "Shelf_Game_5Row_01_C" then return { game, unreadable, ignored } end
    return nil
end
local entries = {
    [exclusions.id(movie)] = true,
    [exclusions.id(game)] = true,
    [exclusions.id(unreadable)] = true,
    ["Shelf_Movie_4Row_01_C 99 0 0 0"] = true,
}
local points, warnings = exclusions.markerPoints(entries)
assert(#points == 2 and #warnings == 2)
local foundMovie, foundGame = false, false
for _, point in ipairs(points) do
    if point.x == 15 and point.y == 30 and point.z == 50 then foundMovie = true end
    if point.x == 3 and point.y == 4 and point.z == 5 then foundGame = true end
end
assert(foundMovie and foundGame)

local meshAvailable, actors = true, {}
local asset = { IsValid = function() return true end }
local mathlib = {
    MakeRotator = function(_, roll, pitch, yaw) return { Roll = roll, Pitch = pitch, Yaw = yaw } end,
    MakeTransform = function(_, loc, rot, scale) return { loc = loc, rot = rot, scale = scale } end,
}
local gs = {
    BeginDeferredActorSpawnFromClass = function(_, _, _, transform)
        local component = { IsValid = function() return true end, SetMobility = function() end,
            SetStaticMesh = function() end, SetMaterial = function() end, SetCollisionEnabled = function() end }
        local actor = { IsValid = function() return true end, StaticMeshComponent = component,
            K2_DestroyActor = function(self) self.destroyed = true end, transform = transform }
        actors[#actors + 1] = actor
        return actor
    end,
    FinishSpawningActor = function() end,
}
package.loaded.UEHelpers = {
    GetWorld = function() return {} end,
    GetGameplayStatics = function() return gs end,
    GetKismetMathLibrary = function() return mathlib end,
}
package.loaded.config = { MarkerStyle = "beacon", BeaconPitch = 180, BeaconZOffset = 20, BeaconScale = 0.08 }
function StaticFindObject(path)
    if path:find("SM_3DWidget_Arrow", 1, true) and not meshAvailable then return nil end
    return asset
end
function LoadAsset() end
local highlight = require("highlight")
local _, down, up = highlight.apply({}, { { x = 1, y = 2, z = 3 } }, { { x = 4, y = 5, z = 6 } })
assert(down == 1 and up == 1 and #actors == 2)
assert(actors[1].transform.rot.Pitch == 180 and actors[2].transform.rot.Pitch == 0)
assert(actors[2].transform.loc.Z == 26)
highlight.clear()
assert(actors[1].destroyed and actors[2].destroyed)
package.loaded.config.MarkerStyle = "outline"
local _, _, count = highlight.apply({}, {}, { { x = 4, y = 5, z = 6 } })
assert(count == 1)
highlight.clear()
meshAvailable = false
_, _, count = highlight.apply({}, {}, { { x = 4, y = 5, z = 6 } })
assert(count == 0)
print("excluded marker tests passed")
