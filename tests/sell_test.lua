-- Run from the repository root: lua tests/sell_test.lua
package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path

local hooks, records, money, trash, sign = {}, {}, nil, nil, nil
local sku = {}
function sku.read(cart) return cart.sku end
function sku.isGame(cart) return cart.game end
package.loaded.sku = sku
package.loaded.scan = {
    run = function() return records, 0, 0 end,
    isRented = function(cart) return cart.reserved end,
}

local function object(fields)
    fields.IsValid = function(self) return not self.invalid end
    fields.GetAddress = function(self) return self.id end
    return fields
end

local function cartridge(id, game, shelfClass)
    local owner = object({ id = id + 100,
        className = shelfClass or (game and "Shelf_Game_5Row_C" or "Shelf_Movie_4Row_C"),
        GetFullName = function(self)
        return self.className .. " /Game/Shelf"
    end })
    local container = object({ id = id + 200, GetOuter = function() return owner end })
    local cart = object({ id = id, sku = id, game = game,
        GetFullName = function(self) return "cartridge " .. self.id end,
        ["Out for Rent"] = false, ["Currently in Hand"] = false, Selling = false,
        ["Is it currently sold by a NPC"] = false, ["Can be pick up"] = true,
        reserved = false,
        ["Container where Pickup Actor is Stored"] = container,
        ["Return if it is in animation"] = function(_, out) out["is Moving"] = false end,
        ["Does this Product can be sold?"] = function(_, out) out["Can be Sold"] = true end,
        ["Return price for selling"] = function(self, out) out["Price of Sell"] = self.price end,
        price = 13,
    })
    container["Object owning of this container"] = cart
    cart["Tell Container this object is no longer stored"] = function()
        container["Object owning of this container"] = nil
    end
    return cart
end

function RegisterHook(path, callback) hooks[path] = callback end
local staff, employees, customers = {}, {}, {}
local director = object({ ["Staff Hired"] = { ForEach = function(_, callback)
    for i, entry in ipairs(staff) do callback(i, { get = function() return entry end }) end
end } })
local function text(value) return { ToString = function() return value end } end
local function hire(name, job)
    return { Name_3_8A98C9844ED44E799022148DD2FEB3FE = text(name),
        Job_49_3F2CB4954D93012507593486BA6D956D = job }
end
-- `items` is the number of things in their basket; nil means no basket.
local function person(name, holding, items)
    local basket = object({ id = 900 })
    local function part(owner) return object({ GetOwner = function() return owner end }) end
    local children = { part(basket) }
    for i = 1, items or 0 do children[#children + 1] = part(object({ id = 900 + i })) end
    basket.Shelve_Container = object({ AttachChildren = children })
    return object({ GetFullName = function() return "AI " .. name end, ["Client Name"] = text(name),
        ["Is Holding something"] = holding or false, ["Has Basket"] = items ~= nil,
        basket = object({ ChildActor = basket }) })
end
function FindFirstOf(name)
    if name == "AI_Director_C" then return director end
    if name == "TrashCan_Counter-Interior_C" then return trash end
    if name == "Core_Gamemode_C" then return money end
end
local listedReturns, slotted = 0, nil
local dropBox = object({
    GetFullName = function() return "DropBox_C test" end,
    ["Inventory of DropBox"] = { GetArrayNum = function() return listedReturns end },
    ["All Selve Containers"] = { ForEach = function(_, callback)
        local container = object({ ["Object owning of this container"] = slotted })
        callback(1, { get = function() return container end })
    end },
})
function FindAllOf(name)
    if name == "OpenSign_C" then return { sign } end
    if name == "DropBox_C" then return { dropBox } end
    if name == "AI_Employee_Character_C" then return employees end
    if name == "AI_Client_Character_C" then return customers end
end

local destroyPath = "/Game/VideoStore/asset/prop/vhs/Cartridge_Base.Cartridge_Base_C:ReceiveDestroyed"
local sell = require("sell")
local function setup()
    local movie, game = cartridge(1, false), cartridge(2, true)
    records = {
        { actor = movie, sku = 1, x = 1, y = 2, z = 3, rented = false },
        { actor = game, sku = 2, x = 4, y = 5, z = 6, rented = false },
    }
    sign = object({ ["is Open"] = false, GetFullName = function() return "OpenSign_C test" end })
    money = object({ Money = 1000, ["Change Money"] = function(self, amount)
        self.Money = self.Money + amount
    end })
    trash = object({ ["Animation to TrashCan Completed Event"] = function(_, cart)
        hooks[destroyPath]({ get = function() return cart end })
        cart.invalid = true
    end })
    return movie, game, sell.capture(records, 0, 0)
end

do
    local movie, game, initial = setup()
    local preview = sell.prepare({ movie, game }, 500, initial)
    assert(#preview.items == 2 and preview.total == 1800)
    local logs = {}
    local sold, cents, failure = sell.execute(preview, function(line) logs[#logs + 1] = line end)
    assert(money.Money == 2800 and movie.invalid and game.invalid)
    assert(sold == 2 and cents == 1800 and failure == nil)
    assert(logs[#logs]:find("Completed 2", 1, true))
end

do
    local _, _, initial = setup()
    local display = cartridge(3, false, "Shelf_Movie-Shelf_MovieDisplay_Cabinet_01_C")
    local gameDisplay = cartridge(4, true, "Shelf_Game-Shelf_Display_01_C")
    local storage = cartridge(5, false, "Storage_Cartridge_C")
    local storageGame = cartridge(6, true, "Storage_Cartridge_C")
    for _, actor in ipairs({ display, gameDisplay, storage, storageGame }) do
        records[#records + 1] = { actor = actor, sku = actor.sku, x = actor.id, y = 2, z = 3, rented = false }
    end
    initial = sell.capture(records, 0, 0)
    local preview = sell.prepare({ display, gameDisplay, storage, storageGame }, 500, initial, {})
    assert(#preview.items == 0 and #preview.rejected == 4)
    preview = sell.prepare({ display, gameDisplay, storage, storageGame }, 500, initial, { IncludeStorageShelves = true })
    assert(#preview.items == 2 and #preview.rejected == 2)
    assert(preview.items[1].id == 5 and preview.items[2].id == 6)
    local logs = {}
    sell.execute(preview, function(line) logs[#logs + 1] = line end)
    assert(storage.invalid and storageGame.invalid and not display.invalid and not gameDisplay.invalid)
end

do
    local movie, game, initial = setup()
    local storage = cartridge(3, false, "Storage_Cartridge_C")
    records[#records + 1] = { actor = storage, sku = 3, x = 7, y = 8, z = 9, rented = false }
    initial = sell.capture(records, 0, 0)
    local preview = sell.prepare({ movie, game, storage }, 500, initial,
        { IncludeStoreShelves = false, IncludeStorageShelves = true })
    assert(#preview.items == 1 and preview.items[1].id == 3 and #preview.rejected == 2)
    assert(preview.rejected[1]:find("store shelf excluded", 1, true))
    local sold = sell.execute(preview, function() end)
    assert(sold == 1 and storage.invalid and not movie.invalid and not game.invalid)
end

do
    local movie, _, initial = setup()
    local preview = sell.prepare({ movie }, 500, initial, { IncludeStorageShelves = true })
    local container = movie["Container where Pickup Actor is Stored"]
    container:GetOuter().className = "Shelf_Movie-Display_5Row_01_C"
    assert(not pcall(sell.execute, preview, function() end))
    assert(not movie.invalid and money.Money == 1000)
end

do
    local movie, _, initial = setup()
    local blocked = true
    local options = { CustomShelfExcluded = function() return blocked end }
    local preview = sell.prepare({ movie }, 500, initial, options)
    assert(#preview.items == 0 and preview.rejected[1]:find("custom shelf excluded", 1, true))
    blocked = false
    preview = sell.prepare({ movie }, 500, initial, options)
    assert(#preview.items == 1)
    blocked = true
    assert(not pcall(sell.execute, preview, function() end))
    assert(not movie.invalid and money.Money == 1000)
end

do
    local _, _, initial = setup()
    local display = cartridge(3, false, "Shelf_Movie-Display_5Row_01_C")
    local gameDisplay = cartridge(4, true, "Shelf_Game-Shelf_Display_01_C")
    local newMovie = cartridge(5, false, "Shelf_NewMovie_4Row_02_C")
    local newGame = cartridge(6, true, "Shelf_New-Game_5Row_02_C")
    local bin = cartridge(7, false, "ClearanceBin_Base_C")
    local all = { display, gameDisplay, newMovie, newGame, bin }
    for _, actor in ipairs(all) do
        records[#records + 1] = { actor = actor, sku = actor.sku, x = actor.id, y = 2, z = 3, rented = false }
    end
    initial = sell.capture(records, 0, 0)
    local preview = sell.prepare(all, 500, initial)
    assert(#preview.items == 0 and #preview.rejected == 5)
    preview = sell.prepare(all, 500, initial, { IncludeDisplayShelves = true })
    assert(#preview.items == 2 and preview.items[1].id == 3 and preview.items[2].id == 4)
    preview = sell.prepare(all, 500, initial, { IncludeNewReleases = true })
    assert(#preview.items == 2 and preview.items[1].id == 5 and preview.items[2].id == 6)
    preview = sell.prepare(all, 500, initial, { IncludeDisplayShelves = true, IncludeNewReleases = true })
    assert(#preview.items == 4 and #preview.rejected == 1)
    local binPreview = sell.prepare({ bin }, 500, initial, { IncludeSalesBin = true })
    assert(#binPreview.items == 0 and #binPreview.rejected == 1
        and binPreview.rejected[1]:find("unsupported shelf type", 1, true))
    local logs = {}
    sell.execute(preview, function(line) logs[#logs + 1] = line end)
    assert(display.invalid and gameDisplay.invalid and newMovie.invalid and newGame.invalid and not bin.invalid)
end

do
    local movie, _, initial = setup()
    local preview = sell.prepare({ movie }, 500, initial)
    records[1].x = 99
    local ok = pcall(sell.execute, preview, function() end)
    assert(not ok and not movie.invalid and money.Money == 1000)
end

do
    local movie, _, initial = setup()
    local preview = sell.prepare({ movie }, 500, initial)
    movie.price = 15
    local ok = pcall(sell.execute, preview, function() end)
    assert(not ok and not movie.invalid and money.Money == 1000)
end

do
    local movie, _, initial = setup()
    local preview = sell.prepare({ movie }, 500, initial)
    trash["Animation to TrashCan Completed Event"] = function() end
    local logs = {}
    sell.execute(preview, function(line) logs[#logs + 1] = line end)
    assert(money.Money == 1000 and logs[1]:find("STOPPED", 1, true))
end

do
    local movie, _, initial = setup()
    movie["Out for Rent"] = true
    local preview = sell.prepare({ movie }, 500, initial)
    assert(#preview.items == 0 and #preview.rejected == 1)
    assert(not pcall(sell.capture, records, 1, 0))
end

do
    local movie, _, initial = setup()
    movie.reserved = true
    local preview = sell.prepare({ movie }, 500, initial)
    assert(#preview.items == 0 and preview.rejected[1]:find("cartridge is reserved", 1, true))
    movie.reserved = nil
    preview = sell.prepare({ movie }, 500, initial)
    assert(#preview.items == 0 and preview.rejected[1]:find("reserved status unavailable", 1, true))
end

do
    local movie, _, initial = setup()
    movie["Does this Product can be sold?"] = function(_, out) out["Can be Sold"] = false end
    local preview = sell.prepare({ movie }, 500, initial)
    assert(#preview.items == 0 and #preview.rejected == 1)
end

do
    local movie, game, initial = setup()
    local preview = sell.prepare({ movie, game }, 500, initial)
    trash["Animation to TrashCan Completed Event"] = function(_, cart)
        if cart == movie then
            hooks[destroyPath]({ get = function() return cart end })
            cart.invalid = true
        end
    end
    local logs = {}
    local sold, cents, failure = sell.execute(preview, function(line) logs[#logs + 1] = line end)
    assert(movie.invalid and not game.invalid and money.Money == 2300)
    assert(sold == 1 and cents == 1300 and failure ~= nil)
    assert(logs[#logs]:find("STOPPED after 1", 1, true))
end

do
    local movie, _, initial = setup()
    local preview = sell.prepare({ movie }, 500, initial)
    for _, pending in ipairs({ { 9, nil }, { 0, object({}) } }) do
        listedReturns, slotted = pending[1], pending[2]
        assert(not pcall(sell.prepare, { movie }, 500, initial))
        assert(not pcall(sell.execute, preview, function() end))
        assert(not movie.invalid and money.Money == 1000)
    end
    listedReturns, slotted, dropBox.invalid = 0, nil, true
    assert(not pcall(sell.prepare, { movie }, 500, initial))
    dropBox.invalid = false
end

do
    local movie, _, initial = setup()
    local preview = sell.prepare({ movie }, 500, initial)

    customers = { person("Bo") }
    assert(sell.blocker() == nil) -- closed shop
    sign["is Open"] = true
    assert(sell.blocker() == "The store must be closed to sell")
    assert(not pcall(sell.execute, preview, function() end))
    customers = {}
    assert(sell.blocker() == "The store must be closed to sell") -- open but empty
    listedReturns = 1
    staff, employees = { hire("Adam", 1) }, { person("Adam", true) }
    assert(sell.blocker() == "The store must be closed to sell") -- before both return checks
    assert(not pcall(sell.prepare, { movie }, 500, initial))
    listedReturns = 0
    assert(sell.blocker() == "The store must be closed to sell")
    sign["is Open"] = nil
    assert(sell.blocker() == "Store status unavailable. Cannot sell.")
    sign["is Open"] = false
    assert(sell.blocker():find("returns employee", 1, true))

    staff = { hire("Adam", 1), hire("Eve", 2) }
    employees = { person("Adam", false, 0), person("Eve", true) }
    assert(sell.blocker() == nil) -- idle with an empty basket; only checkout is busy
    for _, busy in ipairs({ person("Adam", false, 2), person("Adam", true), person("Unknown", true) }) do
        employees = { busy }
        assert(sell.blocker():find("returns employee", 1, true))
        assert(not pcall(sell.execute, preview, function() end))
    end
    staff = { hire("Eve", 2) }
    employees = { person("Eve", true) }
    assert(sell.blocker() == nil) -- nobody assigned to returns
    assert(not movie.invalid and money.Money == 1000)
    staff, employees = {}, {}
end

print("sell tests passed")
