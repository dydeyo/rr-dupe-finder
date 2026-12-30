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
local function stocked(class)
    local owner = { IsValid = function() return true end,
        GetFullName = function() return class .. " /Game/Level.Fixture" end }
    return {
        class = class,
        IsValid = function() return true end,
        GetFullName = function() return "Cartridge_Base_C /Game/Level.Cart" end,
        K2_GetActorLocation = function() return { X = 1, Y = 2, Z = 3 } end,
        ["Container where Pickup Actor is Stored"] = {
            IsValid = function() return true end, GetOuter = function() return owner end,
        },
        -- an unreadable SKU on shop stock must not count as skipped either
        ["Product Structure"] = class == "Shelf_Movie_5Row_02_C" and {
            BaseStructure_2_FBB12C464AE570CAFD12ED8506160683 = {
                BoxData_25_B5A798DA4F509BDCCF4B189171C1DA10 = {
                    SKU_26_C5F25F4E49D05A4DEC2DEEAE5AEE5876 = 7,
                },
            },
        } or nil,
    }
end

function FindAllOf()
    return { stocked("MovieDisplay_C"), stocked("Electronics-GameDisplay_C"), stocked("DropBox_C"),
        stocked("Shelf_Movie_5Row_02_C") }
end

local records, skipped, errors = scan.run()
assert(#records == 1 and records[1].actor.class == "Shelf_Movie_5Row_02_C")
assert(skipped == 0 and errors == 0)
print("scan tests passed")
