local shelf = dofile("RR Dupe Finder/Scripts/shelf.lua")
local marker = dofile("RR Dupe Finder/Scripts/marker_math.lua")
local report = dofile("RR Dupe Finder/Scripts/report.lua")

assert(shelf.kind("Shelf_Movie_4Row_01_C /Game/Shelf") == "shelf")
assert(shelf.kind("Shelf_Game_5Row_01_C /Game/Shelf") == "shelf")
assert(shelf.kind("Storage_Cartridge_C /Game/Storage") == "storage")
assert(shelf.kind("Shelf_Movie-Display_5Row_01_C /Game/Shelf") == "display")
assert(shelf.kind("Shelf_Movie-Shelf_MovieDisplay_Cabinet_01_C /Game/Shelf") == "display")
assert(shelf.kind("Shelf_Game-Shelf_Display_01_C /Game/Shelf") == "display")
assert(shelf.kind("Shelf_NewMovie_4Row_02_C /Game/Shelf") == "new release")
assert(shelf.kind("Shelf_New-Game_5Row_02_C /Game/Shelf") == "new release")
assert(shelf.kind("ClearanceBin_Base_C /Game/Bin") == "sales bin")
assert(shelf.kind(nil) == nil)
assert(shelf.exclusion("shelf", {}) == nil)
assert(shelf.exclusion("shelf", { IncludeStoreShelves = true }) == nil)
assert(shelf.exclusion("shelf", { IncludeStoreShelves = false }) == "store shelf")
assert(shelf.exclusion("display", { IncludeStoreShelves = false, IncludeDisplayShelves = true }) == nil)
assert(shelf.exclusion("storage", { IncludeStoreShelves = false, IncludeStorageShelves = true }) == nil)
assert(shelf.exclusion("display", {}) == "display shelf")
assert(shelf.exclusion("new release", {}) == "new-release shelf")
assert(shelf.exclusion("storage", {}) == "storage shelf")
assert(shelf.exclusion("sales bin", {}) == "sales bin")
assert(shelf.exclusion("sales bin", { IncludeSalesBin = false }) == "sales bin")
assert(shelf.exclusion("sales bin", { IncludeSalesBin = true }) == nil)
assert(shelf.exclusion("display", { IncludeDisplayShelves = true }) == nil)
assert(shelf.exclusion("new release", { IncludeNewReleases = true }) == nil)
assert(shelf.exclusion("storage", { IncludeStorageShelves = true }) == nil)
assert(shelf.exclusion("display", { IncludeNewReleases = true }) == "display shelf")
assert(shelf.exclusion("new release", { IncludeDisplayShelves = true }) == "new-release shelf")

local groups = { { locs = {
    { x = 1, y = 2, z = 3, placed = true, shelfExcluded = true, shelfReason = "display shelf" },
    { x = 4, y = 5, z = 6, placed = true },
} } }
local points = marker.copyPoints(groups, true)
assert(#points == 1 and points[1].x == 4)
points = marker.groupPoints(groups, true)
assert(#points == 1 and points[1].x == 4)
groups[1].sku, groups[1].copies = 1, 2
groups[1].sellableCopies, groups[1].backstockCopies, groups[1].rentedCopies = 2, 0, 0
local lines = report.format({ totalCarts = 2, uniqueSkus = 1, dupes = groups, sellableExtras = 1 })
assert(lines[3]:find("excluded (display shelf)", 1, true))
assert(lines[#lines]:find("includes excluded shelf copies", 1, true))

for _, enabled in ipairs({ false, true }) do
    local reason = shelf.exclusion("new release", { IncludeNewReleases = enabled })
    local locs = { { x = 1, y = 2, z = 3, placed = true, shelfExcluded = reason ~= nil } }
    assert(#marker.copyPoints({ { locs = locs } }, true) == (enabled and 1 or 0))
    assert(#marker.groupPoints({ { locs = locs } }, true) == (enabled and 1 or 0))
end
print("shelf tests passed")
