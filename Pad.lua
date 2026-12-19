-- The wheel on a controller. One button, set in the settings: hold it, tilt the
-- right stick at an emote, let go. The left trigger shows the Secondary Emotes,
-- the right one leaves your target out, B cancels.
--
-- The button is an override binding of ours (DAYLIGHTUI_EMOTES_PAD), so it
-- never touches the player's saved key bindings. The game's controller UI binds
-- its own buttons the same way and the last one set wins, so ours is set again
-- whenever the game has taken the button back (Pad.Watch).
local _, ns = ...
if ns.off then return end
local L = ns.L

local Pad = {}
ns.Pad = Pad

Pad.BINDING = "DAYLIGHTUI_EMOTES_PAD"
Pad.SECONDARY, Pad.NO_TARGET = "PADLTRIGGER", "PADRTRIGGER"

-- The stick aims once it's tilted this far, and what it aimed at still counts
-- this long after it springs back: thumb and finger rarely let go at once.
local TILT = 0.5
local GRACE = 0.15

-- Buttons that can open the wheel, with a name for when the game has none.
-- A and B (the game's own yes and no) and the triggers aren't among them.
local NAMES = {
    PAD3 = "X", PAD4 = "Y", PAD5 = "Button 5", PAD6 = "Button 6",
    PADDUP = "D-pad up", PADDDOWN = "D-pad down", PADDLEFT = "D-pad left", PADDRIGHT = "D-pad right",
    PADLSHOULDER = "LB", PADRSHOULDER = "RB",
    PADLSTICK = "Left stick press", PADRSTICK = "Right stick press",
    PADPADDLE1 = "Paddle 1", PADPADDLE2 = "Paddle 2", PADPADDLE3 = "Paddle 3", PADPADDLE4 = "Paddle 4",
    PADBACK = "View", PADFORWARD = "Menu", PADSYSTEM = "System", PADSOCIAL = "Share",
}
local TRIGGERS = { PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

local owner = CreateFrame("Frame")
local waiting = false     -- the button changed in combat: bind it after

-- Whether a controller can be used now: the game's controller support, or its
-- controller UI (Gamepad in the game's options).
function Pad.Enabled()
    if InputUtil and type(InputUtil.IsGamepadUIEnabled) == "function" then
        local ok, on = pcall(InputUtil.IsGamepadUIEnabled)
        if ok and on then return true end
    end
    if C_GamePad and C_GamePad.IsEnabled then
        local ok, on = pcall(C_GamePad.IsEnabled)
        return ok and on == true
    end
    return false
end

function Pad.Allowed(button) return NAMES[button] ~= nil end

-- The button that opens the wheel, or nil.
function Pad.Button()
    local b = ns.db and ns.db.padButton
    return Pad.Allowed(b) and b or nil
end

-- A button as the player knows it: the game's own name for the controller in
-- use (it may be a picture), else ours.
function Pad.Name(button)
    if not button then return L["Not set"] end
    if GetBindingText then
        local ok, name = pcall(GetBindingText, button, "KEY_")
        if ok and type(name) == "string" and name ~= "" and name ~= button then return name end
    end
    return L[NAMES[button] or TRIGGERS[button] or button]
end

-- ---------------------------------------------------------------------
-- Binding
-- ---------------------------------------------------------------------

function Pad.Apply()
    if InCombatLockdown() then
        waiting = true
        owner:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    waiting = false
    ClearOverrideBindings(owner)
    local button = Pad.Button()
    if button then SetOverrideBinding(owner, true, button, Pad.BINDING) end
end

owner:SetScript("OnEvent", function(self, event)
    if event ~= "PLAYER_REGEN_ENABLED" then return end
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if waiting then Pad.Apply() end
end)

-- Sets the wheel's button (nil: none). Returns true + the name of what it did
-- before (or nil), or false + why.
function Pad.Bind(button)
    if InCombatLockdown() then return false, L["Keys can't be changed in combat."] end
    if button and not Pad.Allowed(button) then return false end
    local was
    if button and button ~= Pad.Button() then
        local action = GetBindingAction(button, true)
        -- A window's own button ("CLICK ...") has no name to show.
        if type(action) == "string" and action ~= "" and not action:find("^CLICK ") then
            was = _G["BINDING_NAME_" .. action]
            if type(was) ~= "string" or was == "" then was = nil end
        end
    end
    ns.db.padButton = button
    Pad.Apply()
    ns.Changed()
    return true, was
end

-- The game's controller UI keeps its buttons in a stack: each window that opens
-- adds its own, and gives them back as it closes.
local function stack()
    local shared = GamepadSharedUtility
    local m = type(shared) == "table" and shared.InputBindingManager
    return type(m) == "table" and m or nil
end

-- False while one of the game's windows has the controller.
local function playing()
    local m = stack()
    if not m or type(m.IsOnlyCoreBindingSetActive) ~= "function" then return true end
    local ok, core = pcall(m.IsOnlyCoreBindingSetActive, m)
    return not ok or core ~= false
end

-- The game took our button. A window keeps it while it's open; otherwise ours
-- goes back on top, a frame later, once the game is done.
local again = false
local function taken()
    if again then return end
    again = true
    C_Timer.After(0, function()
        again = false
        if Pad.Button() and playing() then Pad.Apply() end
    end)
end

local watching = false
function Pad.Watch()
    local m = stack()
    if watching or not m or type(m.SetNewActiveKey) ~= "function" then return end
    watching = true
    hooksecurefunc(m, "SetNewActiveKey", function(_, binding)
        local button = Pad.Button()
        if button and type(binding) == "table" and binding.key == button then taken() end
    end)
end

-- ---------------------------------------------------------------------
-- Reading the controller
-- ---------------------------------------------------------------------

local function mapped()
    if not (C_GamePad and C_GamePad.GetDeviceMappedState) then return nil end
    local ok, s = pcall(C_GamePad.GetDeviceMappedState)
    return ok and type(s) == "table" and s or nil
end

-- Whether a button is down now, read from the controller so a release that
-- went to another window can't be missed.
function Pad.Held(button)
    if not button then return false end
    if IsKeyDown then
        local ok, down = pcall(IsKeyDown, button)
        if ok and down == true then return true end
    end
    local s = mapped()
    if not s or type(s.buttons) ~= "table" or not C_GamePad.ButtonBindingToIndex then return false end
    local ok, i = pcall(C_GamePad.ButtonBindingToIndex, button)
    return ok and type(i) == "number" and s.buttons[i + 1] == true      -- the index counts from 0
end

-- The camera stick (the right one unless the player swapped them): x, y from -1
-- to 1, y up.
local function stick()
    local s = mapped()
    if not s or type(s.sticks) ~= "table" or not C_GamePad.StickIndexToConfigName then return 0, 0 end
    for i = 1, s.stickCount or 0 do
        if C_GamePad.StickIndexToConfigName(i - 1) == "Camera" then
            local at = s.sticks[i]
            if type(at) == "table" then return at.x or 0, at.y or 0 end
        end
    end
    return 0, 0
end

-- Where the stick points: x, y, or nil while it rests.
local lastX, lastY, lastAt
function Pad.Aim()
    local x, y = stick()
    local now = GetTime()
    if x * x + y * y >= TILT * TILT then
        lastX, lastY, lastAt = x, y, now
        return x, y
    end
    if lastAt and now - lastAt < GRACE then return lastX, lastY end
    lastAt = nil
    return nil
end

-- ---------------------------------------------------------------------
-- While the wheel is open
-- ---------------------------------------------------------------------

-- Keeps the camera still while the stick aims, and lets B cancel. Everything
-- else, the left stick too, goes on to the game. The calls that let it hear the
-- controller aren't allowed in combat, so they're made once (Pad.Init); then it
-- only shows and hides.
local guard = CreateFrame("Frame", nil, UIParent)
guard:Hide()

guard:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)

function Pad.Start()
    lastAt = nil
    guard:SetScript("OnUpdate", nil)
    guard:Show()
end

-- The camera stays still until the stick is back in the middle (a second at
-- most), or letting go of the button mid-tilt would swing it.
function Pad.Stop()
    if not guard:IsShown() then return end
    local left = 1
    guard:SetScript("OnUpdate", function(self, elapsed)
        left = left - elapsed
        local x, y = stick()
        if left <= 0 or x * x + y * y < 0.01 then self:Hide() end
    end)
end

-- A light tap as the stick reaches an emote.
function Pad.Buzz()
    if not ns.Get("padBuzz") or not (C_GamePad and C_GamePad.SetVibration) then return end
    pcall(C_GamePad.SetVibration, "Low", 0.4)
    C_Timer.After(0.05, function()
        if C_GamePad.StopVibration then pcall(C_GamePad.StopVibration) end
    end)
end

local ready = false
local function listen()
    if ready or InCombatLockdown() then return end
    ready = true
    -- Returning true passes the input on.
    pcall(guard.SetScript, guard, "OnGamePadStick", function(_, name)
        return name ~= "Camera" and name ~= "Right"
    end)
    pcall(guard.SetScript, guard, "OnGamePadButtonDown", function(_, button)
        if button == "PAD2" and ns.Wheel.IsOpen() then
            ns.Wheel.Close()
            return false
        end
        return true
    end)
    pcall(guard.SetScript, guard, "OnGamePadButtonUp", function() return true end)
    if guard.EnableGamePadStick then pcall(guard.EnableGamePadStick, guard, true) end
    if guard.EnableGamePadButton then pcall(guard.EnableGamePadButton, guard, true) end
end

function Pad.Init()
    listen()
    if not ready then
        -- Logged in or reloaded mid-fight
        local later = CreateFrame("Frame")
        later:RegisterEvent("PLAYER_REGEN_ENABLED")
        later:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            listen()
        end)
    end
    Pad.Watch()
    Pad.Apply()
end
