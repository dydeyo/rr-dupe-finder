-- tests/sku_test.lua — run from repo root: lua tests/sku_test.lua
local sku = dofile("RR Dupe Finder/Scripts/sku.lua")

local failures = 0
local function check(name, cond)
    if cond then
        print("PASS: " .. name)
    else
        print("FAIL: " .. name)
        failures = failures + 1
    end
end

local PRODUCT = "Product Structure"
local BASE = "BaseStructure_2_FBB12C464AE570CAFD12ED8506160683"
local BOX = "BoxData_25_B5A798DA4F509BDCCF4B189171C1DA10"
local GAME = "GameData_34_BCBD34374FEBA7FBF4BCDAA8AD713241"
local SKU = "SKU_26_C5F25F4E49D05A4DEC2DEEAE5AEE5876"
local TITLE = "ProductName_14_055828B1436E5AD27BFA95AF181099DE"

local function cart(boxData, gameData)
    return {
        [PRODUCT] = {
            [BASE] = {
                [BOX] = boxData,
                [GAME] = gameData,
            },
        },
    }
end

local ftext = {
    ToString = function() return "The Game" end,
}

do
    local c = cart({ [SKU] = 12345678, [TITLE] = ftext }, { [SKU] = 0, [TITLE] = nil })
    check("movie SKU reads from BoxData", sku.read(c) == 12345678)
    check("movie title reads from BoxData", sku.readTitle(c) == "The Game")
    check("movie is not identified as game", not sku.isGame(c))
end

do
    local c = cart({ [SKU] = 0, [TITLE] = nil }, { [SKU] = 987654321, [TITLE] = ftext })
    check("game SKU falls back to GameData", sku.read(c) == 987654321)
    check("game title falls back to GameData", sku.readTitle(c) == "The Game")
    check("game is identified by data struct", sku.isGame(c))
end

do
    local c = cart(nil, nil)
    check("missing data returns no SKU", sku.read(c) == nil)
    check("missing data returns no title", sku.readTitle(c) == nil)
    check("missing data is not a game", not sku.isGame(c))
end

print(string.format("\n%s", failures == 0 and "ALL PASS" or (failures .. " FAILURE(S)")))
os.exit(failures == 0 and 0 or 1)
