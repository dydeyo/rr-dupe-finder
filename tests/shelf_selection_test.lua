package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path

local report = dofile("RR Dupe Finder/Scripts/report.lua")
local markers = dofile("RR Dupe Finder/Scripts/marker_math.lua")
local shelf = dofile("RR Dupe Finder/Scripts/shelf.lua")
local keys, outlines, points, selected, messages

local function actor(class)
    local owner = { IsValid = function() return true end, GetFullName = function() return class .. " /Game/Shelf" end }
    local container = { IsValid = function() return true end, GetOuter = function() return owner end }
    return { ["Container where Pickup Actor is Stored"] = container }
end

local records = {
    { sku = 1, x = 1, y = 1, z = 1, actor = actor("Shelf_Movie_4Row_01_C") },
    { sku = 1, x = 2, y = 2, z = 2, actor = actor("Shelf_Movie-Display_5Row_01_C") },
    { sku = 1, x = 3, y = 3, z = 3, actor = actor("Shelf_NewMovie_4Row_02_C") },
    { sku = 1, x = 4, y = 4, z = 4, actor = actor("ClearanceBin_Base_C") },
}

package.loaded.scan = { run = function() return records, 0, 0 end }
package.loaded.report = report
package.loaded.marker_math = markers
package.loaded.shelf = shelf
package.loaded.exclusions = {
    install = function() end,
    load = function() return {}, "test-save" end,
    isExcluded = function() return false end,
    markerPoints = function() return {}, {} end,
}
package.loaded.notice = { show = function(message) messages[#messages + 1] = message end }
package.loaded.highlight = {
    clear = function() end,
    apply = function(actors, arrowPoints) outlines, points = actors, arrowPoints; return 0, 0, 0 end,
}
package.loaded.sell = {
    blocker = function() end,
    capture = function() return {} end,
    prepare = function(actors) selected = actors; return { items = {}, rejected = {} } end,
}
Key = { F6 = 6, F7 = 7, F8 = 8 }
function ExecuteInGameThread(f) f() end
function RegisterKeyBind(key, f) keys[key] = f end
function RegisterConsoleCommandHandler() end

for _, choice in ipairs({
    { display = false, new = false, count = 0 },
    { display = true, new = false, count = 1 },
    { display = false, new = true, count = 1 },
    { display = true, new = true, count = 2 },
    { display = false, new = false, salesBin = true, count = 1 },
    { display = true, new = true, salesBin = true, count = 3 },
}) do
    keys, outlines, points, selected, messages = {}, nil, nil, nil, {}
    package.loaded.config = {
        ScanKey = "F6", ClearKey = "F7", SellKey = "F8", Modifiers = {},
        KeepOneCopy = true, ExcludeRented = true, MinCopies = 2,
        SaleEnabled = true, HighlightEnabled = true,
        IncludeDisplayShelves = choice.display, IncludeNewReleases = choice.new,
        IncludeSalesBin = choice.salesBin,
        BeaconClusterRadius = 0,
    }
    dofile("RR Dupe Finder/Scripts/main.lua")
    keys[6]()
    assert(messages[1] == choice.count .. " duplicates selected")
    keys[8]()
    assert(#outlines == choice.count and #points == choice.count and #selected == choice.count)
    if choice.count == 1 then
        assert(selected[1] == records[choice.display and 2 or choice.new and 3 or 4].actor)
    end
end

records[#records + 1] = { sku = 1, x = 5, y = 5, z = 5, actor = actor("Shelf_Game_5Row_01_C") }
records[#records + 1] = { sku = 1, x = 6, y = 6, z = 6, actor = actor("Storage_Cartridge_C") }
keys, outlines, points, selected, messages = {}, nil, nil, nil, {}
package.loaded.config = {
    ScanKey = "F6", ClearKey = "F7", SellKey = "F8",
    KeepOneCopy = true, ExcludeRented = true, MinCopies = 2,
    SaleEnabled = true, HighlightEnabled = true,
    IncludeStoreShelves = false, IncludeStorageShelves = true,
    BeaconClusterRadius = 0,
}
dofile("RR Dupe Finder/Scripts/main.lua")
keys[6]()
keys[8]()
assert(#outlines == 1 and #points == 1 and #selected == 1)
assert(outlines[1] == records[6].actor and selected[1] == records[6].actor)
print("shelf selection tests passed")
