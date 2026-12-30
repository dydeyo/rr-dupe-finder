package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path
local report = require("report")
local markers = require("marker_math")
local shelf = require("shelf")
local keys, messages, outlines, points, excludedPoints, selected = {}, {}, nil, nil, nil, nil
local owner = { IsValid = function() return true end,
    GetFullName = function() return "Shelf_Movie_4Row_01_C /Game/Shelf" end }
local container = { IsValid = function() return true end, GetOuter = function() return owner end }
local cart = { ["Container where Pickup Actor is Stored"] = container }
local records = {
    { sku = 1, x = 1, y = 1, z = 1, actor = cart },
    { sku = 1, x = 2, y = 2, z = 2, actor = cart },
}
local entries = {}
package.loaded.config = {
    ScanKey = "F6", ClearKey = "F7", SellKey = "F8", ExcludeShelfKey = "F9",
    KeepOneCopy = true, ExcludeRented = true, MinCopies = 2,
    SaleEnabled = true, HighlightEnabled = true,
}
package.loaded.scan = { run = function() return records, 0, 0 end }
package.loaded.report, package.loaded.marker_math, package.loaded.shelf = report, markers, shelf
package.loaded.exclusions = {
    install = function() end,
    load = function() return entries, "save" end,
    target = function() return owner end,
    id = function() return "shelf" end,
    isExcluded = function() return entries.shelf == true end,
    stage = function(_, value) entries = value end,
    markerPoints = function() return entries.shelf and { { x = 1, y = 2, z = 3 } } or {}, {} end,
}
package.loaded.notice = { show = function(m) messages[#messages + 1] = m end }
package.loaded.highlight = { clear = function() end,
    apply = function(a, p, e) outlines, points, excludedPoints = a, p, e; return #a, #p, #e end }
package.loaded.sell = {
    pendingReturns = function() return 0, 0 end,
    capture = function() return {} end,
    prepare = function(a) selected = a; return { items = {}, rejected = {} } end,
}
Key = { F6 = 6, F7 = 7, F8 = 8, F9 = 9 }
function ExecuteInGameThread(f) f() end
function RegisterKeyBind(key, f) keys[key] = f end
function RegisterConsoleCommandHandler() end
dofile("RR Dupe Finder/Scripts/main.lua")
keys[6]()
assert(#outlines == 1 and #points == 1)
assert(#excludedPoints == 0)
keys[9]()
assert(entries.shelf and messages[#messages]:find("excluded", 1, true))
keys[8]()
assert(not selected and messages[#messages]:find("failed", 1, true))
local stocked = records
records = {}
keys[6]()
assert(#outlines == 0 and #points == 0)
assert(#excludedPoints == 1)
keys[9]()
assert(not entries.shelf and messages[#messages]:find("included", 1, true))
records = stocked
keys[6]()
assert(#outlines == 1 and #points == 1)
assert(#excludedPoints == 0)
package.loaded.exclusions.markerPoints = function() return {}, { "missing shelf" } end
keys[6]()
assert(messages[#messages]:find("shelf markers are unavailable", 1, true))
print("exclusion selection tests passed")
