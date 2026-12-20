-- RR Dupe Finder — entry point (v2: report + in-world tint)
local Config    = require("config")
local scan      = require("scan")
local report    = require("report")
local highlight = require("highlight")
local markerMath = require("marker_math")
local sell = require("sell")
local shelf = require("shelf")
local notice = require("notice")

local P = "[RR-Dupe] "
local function log(m) print(P .. m .. "\n") end
local function notify(message)
    local ok, err = pcall(notice.show, message)
    if not ok then log("HUD notification failed: " .. tostring(err) .. " | " .. message) end
end
local selected, scanSnapshot, preview

-- Live actors of every EXTRA copy to mark for selling: placed, not rented (unless the player opts
-- in), and not the keeper. `keep` is set by report.analyze when Config.KeepOneCopy — it leaves one
-- copy of each duplicated movie unmarked so you always retain one for your collection.
local function sellableDupeActors(analysis)
    local actors = {}
    for _, g in ipairs(analysis.dupes) do
        for _, p in ipairs(g.locs) do
            local skip = (p.rented and Config.ExcludeRented) or p.keep or p.shelfExcluded
            if p.placed and not skip and p.actor then actors[#actors + 1] = p.actor end
        end
    end
    return actors
end

local function runScan()
    selected, scanSnapshot, preview = nil, nil, nil
    highlight.clear()                                   -- drop any prior tint (refresh)
    local records, skipped, errors = scan.run()
    local analysis = report.analyze(records, Config.MinCopies, Config.KeepOneCopy)
    for _, group in ipairs(analysis.dupes) do
        for _, p in ipairs(group.locs) do
            if p.placed and p.actor then
                local ok, kind = pcall(shelf.actorKind, p.actor)
                local reason = shelf.exclusion(ok and kind or nil, Config)
                if reason then
                    p.shelfExcluded = true
                    p.shelfReason = reason
                end
            end
        end
    end
    local outlineActors = sellableDupeActors(analysis)
    local saleScanFailed = false
    if Config.SaleEnabled ~= false then
        local ok, result = pcall(sell.capture, records, skipped, errors)
        if ok then
            selected = outlineActors
            scanSnapshot = result
        else
            saleScanFailed = true
            log("Sales unavailable for this scan: " .. tostring(result))
        end
    end
    for _, line in ipairs(report.format(analysis)) do log(line) end
    if Config.Debug and skipped > 0 then
        log(string.format("(debug) skipped %d cassette(s) with unreadable SKU", skipped))
    end
    if Config.HighlightEnabled then
        local moviePoints   = markerMath.groupPoints(analysis.dupes, Config.ExcludeRented)  -- (count of duplicated movies)
        local copyPts       = markerMath.copyPoints(analysis.dupes, Config.ExcludeRented)   -- every sellable copy position
        local arrowPoints   = markerMath.clusterPoints(copyPts, Config.BeaconClusterRadius) -- one arrow per physical pile
        highlight.apply(outlineActors, arrowPoints)
        local kept = Config.KeepOneCopy ~= false and ", one of each kept" or ""
        log(string.format("Marked %d duplicated title(s) — %d extra copy(ies)%s. Press %s to refresh or 'rrdupe clear' to clear.",
            #moviePoints, #outlineActors, kept, Config.ScanKey))
    end
    if saleScanFailed then
        notify("Scan complete, but sales are unavailable. Check the log.")
    else
        notify(string.format("%d duplicates selected", #outlineActors))
    end
end

local function onScanKey()
    ExecuteInGameThread(function()                      -- UObject reads + material writes on the game thread
        local ok, err = pcall(runScan)
        if not ok then log("Scan error: " .. tostring(err)) end
    end)
end

local function onClear()
    ExecuteInGameThread(function()
        selected, scanSnapshot, preview = nil, nil, nil
        local ok, err = pcall(function() highlight.clear() end)
        if ok then
            log("Cleared duplicate markers.")
            notify("Selection cleared")
        else
            log("Clear error: " .. tostring(err))
        end
    end)
end

local function onSell()
    ExecuteInGameThread(function()
        local ok, err = pcall(function()
            assert(Config.KeepOneCopy ~= false, "enable KeepOneCopy before selling")
            assert(Config.ExcludeRented ~= false, "enable ExcludeRented before selling")
            assert(selected and scanSnapshot, "scan first")
            if not preview then
                preview = sell.prepare(selected, Config.GameSalePriceCents, scanSnapshot, Config)
                for _, reason in ipairs(preview.rejected) do log("Skipped: " .. reason) end
                if #preview.items == 0 then
                    preview = nil
                    log("No supported marked copies to sell.")
                    notify("No supported duplicates to sell.")
                    return
                end
                for _, item in ipairs(preview.items) do
                    log(string.format("Preview SKU %s: %d cents (%s)", tostring(item.sku), item.cents, item.name))
                end
                log(string.format("SALE PREVIEW: %d copies, %d cents. Press %s again to confirm; %s cancels.",
                    #preview.items, preview.total, Config.SellKey, Config.ClearKey or "rescan"))
                notify(string.format("Press %s again to sell all duplicate copies", Config.SellKey))
            else
                local confirmed = preview
                selected, scanSnapshot, preview = nil, nil, nil
                local sold, cents, failure = sell.execute(confirmed, log)
                if failure then
                    notify(string.format("Sale stopped after %d duplicates. Check the log and balance.", sold))
                else
                    notify(string.format("Sold %d duplicates for $%d.%02d", sold, cents // 100, cents % 100))
                end
            end
        end)
        if not ok then
            selected, scanSnapshot, preview = nil, nil, nil
            log("Sale error: " .. tostring(err) .. ". Rescan before retrying.")
            notify("Sale failed. Check the log and rescan before retrying.")
        end
    end)
end

-- scan keybind (+ optional modifiers)
local key = Key[Config.ScanKey]
if Config.Modifiers and #Config.Modifiers > 0 then
    local mods = {}
    for _, name in ipairs(Config.Modifiers) do mods[#mods + 1] = ModifierKey[name] end
    RegisterKeyBind(key, mods, onScanKey)
else
    RegisterKeyBind(key, onScanKey)
end

-- optional dedicated clear key
if Config.ClearKey then RegisterKeyBind(Key[Config.ClearKey], onClear) end
if Config.SaleEnabled ~= false then RegisterKeyBind(Key[Config.SellKey], onSell) end

-- console: "rrdupe" = scan/refresh, "rrdupe clear" = clear only
RegisterConsoleCommandHandler("rrdupe", function(fullCommand, parameters, outputDevice)
    if parameters and parameters[1] and tostring(parameters[1]):lower() == "clear" then
        onClear()
    else
        onScanKey()
    end
    return true
end)

log("RR Dupe Finder loaded. Press " .. Config.ScanKey .. " to scan.")
