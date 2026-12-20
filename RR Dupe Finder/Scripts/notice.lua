local M = {}

-- Use the game's existing non-critical HUD message, not a blocking popup.
function M.show(message)
    local gameMode = FindFirstOf("Core_Gamemode_C")
    assert(gameMode and gameMode:IsValid(), "game mode unavailable")
    local hud = gameMode["UI Game Interface"]
    assert(hud and hud:IsValid(), "player HUD unavailable")
    hud["Show Error"](hud, FText(message), false)
end

return M
