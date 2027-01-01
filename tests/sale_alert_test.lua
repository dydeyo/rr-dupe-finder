package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path

local keys, messages, executed, failure, notificationFails, logs
package.loaded.config = {
    ScanKey = "F6", ClearKey = "F7", SellKey = "F9",
    KeepOneCopy = true, ExcludeRented = true, SaleEnabled = true,
}
package.loaded.scan = { run = function() return {}, 0, 0 end }
package.loaded.report = { analyze = function() return { dupes = {} } end, format = function() return {} end }
package.loaded.highlight = { clear = function() end }
package.loaded.marker_math = {}
package.loaded.shelf = {}
package.loaded.exclusions = { install = function() end, load = function() return {}, "test-save" end }
package.loaded.notice = { show = function(message)
    if notificationFails then error("HUD unavailable") end
    messages[#messages + 1] = message
end }
local returns, storeOpen = 0, false
package.loaded.sell = {
    blocker = function()
        if storeOpen then return "The store must be closed to sell", "store open" end
        if returns > 0 then return "All returns must be finished before you can sell.", "returns pending" end
    end,
    capture = function() return {} end,
    prepare = function()
        return { items = { { sku = 1, cents = 125, name = "test" } }, rejected = {}, total = 125 }
    end,
    execute = function() executed = executed + 1; return 1, 125, failure end,
}
Key = { F6 = 6, F7 = 7, F9 = 9 }
function ExecuteInGameThread(f) f() end
function RegisterKeyBind(key, f) keys[key] = f end
function RegisterConsoleCommandHandler() end
local realPrint = print
print = function(line) logs[#logs + 1] = line end

keys, messages, executed, logs = {}, {}, 0, {}
dofile("RR Dupe Finder/Scripts/main.lua")
keys[6]()
assert(messages[1] == "0 duplicates selected")
keys[9]()
assert(messages[2] == "Press F9 again to sell all duplicate copies" and executed == 0)
keys[9]()
assert(messages[3] == "Sold 1 duplicates for $1.25" and executed == 1)

keys[6]()
keys[9]()
failure = "destruction failed"
keys[9]()
assert(messages[6]:find("Sale stopped after 1 duplicates", 1, true) and executed == 2)
keys[7]()
assert(messages[7] == "Selection cleared")

package.loaded.sell.capture = function() error("incomplete scan") end
keys[6]()
assert(messages[8] == "Scan complete, but sales are unavailable. Check the log.")
package.loaded.sell.capture = function() return {} end

failure, notificationFails = nil, true
keys[6]()
keys[9]()
keys[9]()
assert(executed == 3 and logs[#logs]:find("HUD notification failed", 1, true))

keys[6]()
keys[9]()
returns, notificationFails = 9, false
keys[9]()
assert(messages[#messages] == "All returns must be finished before you can sell." and executed == 3)
returns = 0
keys[9]() -- the earlier preview was dropped, so this previews again
assert(messages[#messages]:find("Press F9 again", 1, true) and executed == 3)

storeOpen, returns = true, 9
package.loaded.config.KeepOneCopy = false
keys[9]()
assert(messages[#messages] == "The store must be closed to sell" and executed == 3)
storeOpen, returns = false, 0
package.loaded.config.KeepOneCopy = true
keys[9]()
assert(messages[#messages]:find("Press F9 again", 1, true) and executed == 3)

package.loaded.config.SaleEnabled = false
keys = {}
dofile("RR Dupe Finder/Scripts/main.lua")
assert(keys[9] == nil)
print = realPrint
print("sale alert tests passed")
