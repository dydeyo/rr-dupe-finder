-- Bulk sale. All calls are made on the game thread.
local scan = require("scan")
local sku = require("sku")
local shelf = require("shelf")
local M = {}
local waitingFor, destroyed
local hookedPaths = {}

local function valid(obj)
    return obj ~= nil and obj:IsValid()
end

function M.capture(records, skipped, errors)
    assert(skipped == 0 and errors == 0, "scan incomplete; cannot safely sell")
    local result = {}
    for _, r in ipairs(records) do
        local id = r.actor:GetAddress()
        assert(not result[id], "duplicate actor in scan")
        assert(type(r.sku) == "number" and r.sku > 0, "invalid cartridge SKU")
        result[id] = { sku = r.sku, x = r.x, y = r.y, z = r.z,
            rented = r.rented, reservedKnown = r.reservedKnown }
    end
    return result
end

local function snapshot()
    return M.capture(scan.run())
end

local function sameSnapshot(a, b)
    for id, x in pairs(a) do
        local y = b[id]
        if not y or x.sku ~= y.sku or x.x ~= y.x or x.y ~= y.y or x.z ~= y.z
            or x.rented ~= y.rented or x.reservedKnown ~= y.reservedKnown then return false end
    end
    for id in pairs(b) do if not a[id] then return false end end
    return true
end

local function storeClosed()
    local signs = {}
    for _, sign in pairs(FindAllOf("OpenSign_C") or {}) do
        if valid(sign) and sign:GetFullName():match("^OpenSign_C ") then
            signs[#signs + 1] = sign
        end
    end
    if #signs ~= 1 then return nil end
    local open = signs[1]["is Open"]
    if type(open) ~= "boolean" then return nil end
    return not open
end

local function actors(class)
    local found = {}
    for _, actor in pairs(FindAllOf(class) or {}) do
        if valid(actor) and not actor:GetFullName():find("Default__", 1, true) then
            found[#found + 1] = actor
        end
    end
    return found
end

-- FStaff field names, and the job value for working returns.
local STAFF_NAME = "Name_3_8A98C9844ED44E799022148DD2FEB3FE"
local STAFF_JOB = "Job_49_3F2CB4954D93012507593486BA6D956D"
local JOB_RETURNS = 1

-- Number of things in the employee's basket. Errors if the basket cannot be read.
local function basketItems(employee)
    local component = employee.basket
    assert(valid(component), "employee basket unavailable")
    local basket = component.ChildActor
    assert(valid(basket), "employee basket unavailable")
    local container = basket.Shelve_Container
    assert(valid(container), "employee basket unavailable")
    local children, count = container.AttachChildren, 0
    for i = 1, #children do
        local child = children[i]
        -- The basket's own components are not contents.
        if valid(child) and child:GetOwner():GetAddress() ~= basket:GetAddress() then
            count = count + 1
        end
    end
    return count
end

-- Returns a description of a returns employee who is still working, or nil.
-- Idle employees keep a task number and an empty basket, so only what they carry counts.
local function busyReturnsEmployee()
    local director = FindFirstOf("AI_Director_C")
    assert(valid(director), "AI director unavailable")
    local returns, others, assigned = {}, {}, false
    director["Staff Hired"]:ForEach(function(_, element)
        local staff = element:get()
        local job = staff[STAFF_JOB]
        assert(type(job) == "number", "employee job unavailable")
        local name = staff[STAFF_NAME]:ToString()
        if job == JOB_RETURNS then
            returns[name], assigned = true, true
        else
            others[name] = true
        end
    end)
    if not assigned then return nil end
    for _, employee in ipairs(actors("AI_Employee_Character_C")) do
        local name = employee["Client Name"]:ToString()
        -- Anyone not positively identified as working another job must be idle.
        if returns[name] or not others[name] then
            local holding = employee["Is Holding something"]
            local items = employee["Has Basket"] == false and 0 or basketItems(employee)
            if holding ~= false or items > 0 then
                return string.format("%s: holding %s, %d in basket", name, tostring(holding), items)
            end
        end
    end
end

-- Returns the number of listed returns and of filled slots across all return stations.
-- Errors if that cannot be read, so sales fail closed.
function M.pendingReturns()
    local stations, listed, slotted = 0, 0, 0
    for _, box in pairs(FindAllOf("DropBox_C") or {}) do
        if valid(box) and not box:GetFullName():find("Default__", 1, true) then
            stations = stations + 1
            listed = listed + box["Inventory of DropBox"]:GetArrayNum()
            box["All Selve Containers"]:ForEach(function(_, element)
                local container = element:get()
                if valid(container) and valid(container["Object owning of this container"]) then
                    slotted = slotted + 1
                end
            end)
        end
    end
    assert(stations > 0, "return station unavailable")
    return listed, slotted
end

-- Returns the on-screen message and log detail if selling is currently blocked, or nil.
-- Errors if the return station or employees cannot be read, so sales fail closed.
function M.blocker()
    local closed = storeClosed()
    if closed == nil then
        return "Store status unavailable. Cannot sell.", "store sign unavailable"
    end
    if not closed then
        return "The store must be closed to sell", "store open"
    end
    local listed, slotted = M.pendingReturns()
    if listed > 0 or slotted > 0 then
        return "All returns must be finished before you can sell.",
            string.format("returns pending (%d listed, %d in slots)", listed, slotted)
    end
    local busy = busyReturnsEmployee()
    if busy then
        return "Wait for your returns employee to finish before selling.", "returns employee busy (" .. busy .. ")"
    end
end

local function assertUnblocked()
    local message, detail = M.blocker()
    assert(not message, detail)
end

local function inspect(cart, options)
    assert(valid(cart), "cartridge no longer valid")
    for _, field in ipairs({ "Out for Rent", "Currently in Hand", "Selling", "Is it currently sold by a NPC" }) do
        local value = cart[field]
        assert(value == false, field .. " is " .. tostring(value) .. " (expected false)")
    end
    local canPickup = cart["Can be pick up"]
    assert(canPickup == true, "Can be pick up is " .. tostring(canPickup) .. " (expected true)")
    local reserved = scan.isRented(cart)
    assert(reserved == false, reserved == nil and "reserved status unavailable" or "cartridge is reserved")
    local moving = {}
    cart["Return if it is in animation"](cart, moving)
    assert(moving["is Moving"] == false, "cartridge is moving or animation status is unavailable")
    local allowed = {}
    cart["Does this Product can be sold?"](cart, allowed, {})
    assert(allowed["Can be Sold"] == true, "game does not permit selling this cartridge")
    local container = cart["Container where Pickup Actor is Stored"]
    assert(valid(container), "cartridge has no shelf container")
    local owner = container:GetOuter()
    assert(valid(owner), "shelf is unavailable")
    local game = sku.isGame(cart)
    local name = owner:GetFullName()
    local kind = shelf.kind(name)
    local reason = shelf.exclusion(kind, options)
    assert(not reason, (reason or "") .. " excluded")
    assert(not options.CustomShelfExcluded or not options.CustomShelfExcluded(owner), "custom shelf excluded")
    if kind == "shelf" then
        local prefix = game and "^Shelf_Game" or "^Shelf_Movie"
        assert(name:match(prefix), "unsupported shelf type")
    elseif kind == "new release" then
        local prefix = game and "^Shelf_New%-Game_" or "^Shelf_NewMovie_"
        assert(name:match(prefix), "unsupported shelf type")
    else
        assert(kind == "storage" or kind == "display", "unsupported shelf type")
    end
    local item = container["Object owning of this container"]
    assert(valid(item) and item:GetAddress() == cart:GetAddress(), "shelf does not own cartridge")
    return container, game
end

local function price(cart, game, gameCents)
    if game then
        assert(type(gameCents) == "number" and gameCents >= 0
            and gameCents % 1 == 0 and gameCents <= 100000000,
            "GameSalePriceCents must be an integer from 0 to 100000000")
        return gameCents
    end
    local out = {}
    cart["Return price for selling"](cart, out)
    local dollars = out["Price of Sell"]
    assert(type(dollars) == "number" and dollars == dollars and dollars >= 0
        and dollars <= 1000000, "movie sale price unavailable or invalid")
    local cents = math.floor(dollars * 100 + 0.5)
    assert(math.abs(cents - dollars * 100) < 0.001, "movie price is not a whole number of cents")
    return cents
end

local function ensureHooks()
    local paths = {
        "/Game/VideoStore/asset/prop/vhs/Cartridge_Base.Cartridge_Base_C:ReceiveDestroyed",
        "/Game/VideoStore/asset/prop/videogame/videogame_cartridge.videogame_cartridge_C:ReceiveDestroyed",
    }
    for _, path in ipairs(paths) do
        if not hookedPaths[path] then
            RegisterHook(path, function(context)
                local actor = context:get()
                if waitingFor and actor and actor:GetAddress() == waitingFor then destroyed = true end
            end)
            hookedPaths[path] = true
        end
    end
end

-- Returns a preview of the already marked actors. Unsupported actors are reported, not sold.
function M.prepare(marked, gameCents, scanSnapshot, options)
    assertUnblocked()
    ensureHooks()
    options = options or {}
    local shelfOptions = {
        IncludeStoreShelves = options.IncludeStoreShelves ~= false,
        IncludeStorageShelves = options.IncludeStorageShelves == true,
        IncludeDisplayShelves = options.IncludeDisplayShelves == true,
        IncludeNewReleases = options.IncludeNewReleases == true,
        IncludeSalesBin = options.IncludeSalesBin == true,
        CustomShelfExcluded = options.CustomShelfExcluded,
    }
    local before = snapshot()
    assert(scanSnapshot and sameSnapshot(scanSnapshot, before), "inventory changed; rescan before selling")
    local items, rejected, total = {}, {}, 0
    local seen = {}
    for _, cart in ipairs(marked) do
        local ok, item = pcall(function()
            local id = cart:GetAddress()
            assert(before[id] and not seen[id], "marked actor is missing or repeated")
            seen[id] = true
            assert(not before[id].rented, "cartridge is reserved")
            local container, game = inspect(cart, shelfOptions)
            return { actor = cart, id = id, container = container:GetAddress(),
                sku = before[id].sku, name = cart:GetFullName(),
                cents = price(cart, game, gameCents) }
        end)
        if ok then
            items[#items + 1] = item
            total = total + item.cents
        else
            local okName, name = pcall(function() return cart:GetFullName() end)
            rejected[#rejected + 1] = (okName and name or "<unknown actor>") .. ": " .. tostring(item)
        end
    end
    local trash = FindFirstOf("TrashCan_Counter-Interior_C")
    local money = FindFirstOf("Core_Gamemode_C")
    assert(valid(trash) and valid(money), "trash can or game mode unavailable")
    return { items = items, rejected = rejected, total = total, snapshot = before,
        trash = trash, money = money, gameCents = gameCents, shelfOptions = shelfOptions }
end

function M.execute(preview, log)
    assertUnblocked()
    assert(valid(preview.trash) and valid(preview.money), "trash can or game mode unavailable")
    assert(sameSnapshot(preview.snapshot, snapshot()), "inventory changed; rescan before selling")
    for _, item in ipairs(preview.items) do
        local container, game = inspect(item.actor, preview.shelfOptions)
        assert(item.actor:GetAddress() == item.id and sku.read(item.actor) == item.sku
            and container:GetAddress() == item.container
            and price(item.actor, game, preview.gameCents) == item.cents,
            "candidate changed; rescan before selling")
    end
    local sold, total = 0, 0
    for _, item in ipairs(preview.items) do
        local ok, err = pcall(function()
            local cart = item.actor
            local container = inspect(cart, preview.shelfOptions)
            assert(container:GetAddress() == item.container and sku.read(cart) == item.sku,
                "candidate changed during sale")
            local oldMoney = preview.money.Money
            assert(type(oldMoney) == "number", "money balance unavailable")
            waitingFor, destroyed = item.id, false
            cart["Tell Container this object is no longer stored"](cart)
            local remaining = container["Object owning of this container"]
            assert(not valid(remaining) or remaining:GetAddress() ~= item.id,
                "shelf still owns cartridge; removal aborted")
            preview.trash["Animation to TrashCan Completed Event"](preview.trash, cart)
            assert(destroyed, "destruction was not observed; payment not attempted")
            waitingFor = nil
            if item.cents ~= 0 then
                preview.money["Change Money"](preview.money, item.cents, false, false, {}, {})
                assert(preview.money.Money == oldMoney + item.cents,
                    "money change could not be verified; check balance before retrying")
            end
            sold = sold + 1
            total = total + item.cents
            log(string.format("Sold SKU %s for %d cents.", tostring(item.sku), item.cents))
        end)
        waitingFor = nil
        if not ok then
            log(string.format("STOPPED after %d completed sale(s). SKU %s may be partially processed: %s",
                sold, tostring(item.sku), tostring(err)))
            return sold, total, tostring(err)
        end
    end
    log(string.format("Completed %d sale(s). Rescan to refresh markers.", sold))
    return sold, total
end

return M
