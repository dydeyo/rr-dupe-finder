package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path
local scan = dofile("RR Dupe Finder/Scripts/scan.lua")

local function cart(mesh, visible)
    return {
        BlueprintCreatedComponents = {
            ForEach = function(_, callback)
                local component = {
                    StaticMesh = { GetFullName = function() return mesh end },
                    IsVisible = function() return visible end,
                }
                callback(1, { get = function() return component end })
            end,
        },
    }
end

assert(scan.isRented(cart("SM_VHS_Reserved-Sticker_01", false)) == false)
assert(scan.isRented(cart("SM_VHS_Reserved-Sticker_01", true)) == true)
assert(scan.isRented(cart("SM_Cartridge-Game_Reserved-Sticker", true)) == true)
assert(scan.isRented(cart("SM_Cartridge-Game_Reserved-Sticker", false)) == false)
assert(scan.isRented(cart("unrelated_mesh", true)) == false)
assert(scan.isRented(cart("SM_VHS_Reserved-Sticker_01", nil)) == nil)
assert(scan.isRented({}) == nil)
print("scan tests passed")
