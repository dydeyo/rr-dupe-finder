package.path = "RR Dupe Finder/Scripts/?.lua;" .. package.path

local message, critical
local hud = {
    IsValid = function() return true end,
    ["Show Error"] = function(_, text, isCritical) message, critical = text, isCritical end,
}
local mode = { IsValid = function() return true end, ["UI Game Interface"] = hud }
function FindFirstOf(name) assert(name == "Core_Gamemode_C"); return mode end
function FText(value) return "FText:" .. value end

local notice = require("notice")
notice.show("hello")
assert(message == "FText:hello" and critical == false)
mode["UI Game Interface"] = nil
assert(not pcall(notice.show, "missing"))
print("notice tests passed")
