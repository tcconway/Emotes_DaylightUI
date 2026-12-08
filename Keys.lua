-- The wheel's key. The main key is a real binding of DAYLIGHTUI_EMOTES_WHEEL
-- (so it also shows under Key Bindings > AddOns). The same key with the
-- Secondary Emotes modifier (Shift, Ctrl or Alt), the no-target modifier
-- (ns.NoTargetKey) or both gets a temporary override, so the wheel still opens
-- if they're already held. Bindings can't change in combat: changes wait for it
-- to end.
local _, ns = ...
if ns.off then return end
local L = ns.L

local Keys = {}
ns.Keys = Keys

Keys.BINDING = "DAYLIGHTUI_EMOTES_WHEEL"

local owner = CreateFrame("Frame")
local applied = ""     -- the override chords in place, joined with spaces
local waiting = {}     -- jobs for after combat

local function afterCombat(key, fn)
    if not InCombatLockdown() then
        fn()
        return
    end
    waiting[key] = fn
    owner:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- "SHIFT-CTRL-F" -> mods set, base key "F". The game writes modifiers
-- ALT-CTRL-SHIFT-META.
local ORDER = { "ALT", "CTRL", "SHIFT", "META" }
local function split(chord)
    local mods, rest = {}, chord
    while true do
        local m, tail = rest:match("^(%u+)%-(.+)$")
        if m and (m == "ALT" or m == "CTRL" or m == "SHIFT" or m == "META") then
            mods[m] = true
            rest = tail
        else
            break
        end
    end
    return mods, rest
end

local function join(mods, base)
    local out = ""
    for _, m in ipairs(ORDER) do
        if mods[m] then out = out .. m .. "-" end
    end
    return out .. base
end

function Keys.Current()
    return GetBindingKey(Keys.BINDING)
end

-- A key as the player reads it ("Shift-[", "Ctrl-F", "Middle Mouse"). On a Mac
-- the keys are named as printed on the keyboard: ALT is Option, META is
-- Command.
local MOD_NAMES = { ALT = "Alt", CTRL = "Ctrl", SHIFT = "Shift", META = "Cmd" }
if IsMacClient and IsMacClient() then MOD_NAMES.ALT = "Option" end
function Keys.Display(chord)
    if not chord then return L["Not set"] end
    local mods, base = split(chord)
    -- The game's own name for the key itself (KEY_BUTTON3 = "Middle Mouse",
    -- KEY_SPACE = "Spacebar").
    local name = _G["KEY_" .. base]
    if type(name) ~= "string" or name == "" then name = base end
    local out = ""
    for _, m in ipairs(ORDER) do
        if mods[m] then out = out .. L[MOD_NAMES[m]] .. "-" end
    end
    return out .. name
end

-- True when the wheel's own key includes this modifier ("ALT" for Alt-]).
function Keys.Holds(mod)
    local key = Keys.Current()
    return key ~= nil and split(key)[mod] == true
end

-- The overrides for the modifier variants, kept in step with the binding and
-- the setting.
local function applyOverride()
    local key = Keys.Current()
    local alt, noTarget = ns.Get("altKey"), ns.NoTargetKey()
    local want, seen = {}, {}
    local function add(...)
        local mods, base = split(key)
        for i = 1, select("#", ...) do mods[(select(i, ...))] = true end
        local chord = join(mods, base)
        if chord == key or seen[chord] then return end
        seen[chord] = true
        local action = GetBindingAction(chord, true)
        -- Never take over a key the player bound to something else.
        if action == nil or action == "" or action == Keys.BINDING then want[#want + 1] = chord end
    end
    if key then
        add(noTarget)
        if alt ~= "SPACE" then
            add(alt)
            add(alt, noTarget)
        end
    end
    local list = table.concat(want, " ")
    if list == applied then return end
    ClearOverrideBindings(owner)
    for _, chord in ipairs(want) do SetOverrideBinding(owner, false, chord, Keys.BINDING) end
    applied = list
end

function Keys.Apply()
    afterCombat("override", applyOverride)
end

local function saveBindings()
    local set = GetCurrentBindingSet and GetCurrentBindingSet()
    if set and SaveBindings then SaveBindings(set) end
end

-- True when chord can't open the wheel and also let the Secondary Emotes be
-- held: it already uses the Secondary Emotes modifier (Shift-[ with Shift), or
-- it is Space with Space chosen.
function Keys.Clashes(chord, alt)
    if type(chord) ~= "string" or chord == "" then return false end
    alt = alt or ns.Get("altKey")
    local mods, base = split(chord)
    if alt == "SPACE" then return base == "SPACE" end
    return mods[alt] == true
end

-- Why a clashing key isn't used, for the settings.
function Keys.ClashText(chord)
    local alt = ns.Get("altKey")
    if alt == "SPACE" then
        return string.format(L["%s shows your Secondary Emotes. Pick another key, or change the one set for Secondary Emotes below."],
            Keys.Display(chord))
    end
    local name = ns.AltName(alt)
    return string.format(L["%s holds %s, which shows your Secondary Emotes. Pick a key without %s, or change the one set for Secondary Emotes below."],
        Keys.Display(chord), name, name)
end

-- The name of what chord does now, other than opening the wheel, or nil.
function Keys.TakenBy(chord)
    local action = GetBindingAction(chord)
    if not action or action == "" or action == Keys.BINDING then return nil end
    local name = _G["BINDING_NAME_" .. action]
    if type(name) ~= "string" or name == "" then name = action end
    return name
end

-- Binds chord to the wheel (replacing the wheel's old key).
-- Returns true + the name of what the key did before (or nil), or false + why.
function Keys.Bind(chord)
    if InCombatLockdown() then return false, L["Keys can't be changed in combat."] end
    if type(chord) ~= "string" or chord == "" then return false end
    local was = Keys.TakenBy(chord)
    local k1, k2 = GetBindingKey(Keys.BINDING)
    if k1 then SetBinding(k1) end
    if k2 then SetBinding(k2) end
    if not SetBinding(chord, Keys.BINDING) then return false, L["The game refused that key."] end
    saveBindings()
    -- The settings row says what the key did before (was).
    Keys.Apply()
    ns.Changed()
    return true, was
end

function Keys.Clear()
    if InCombatLockdown() then return false, L["Keys can't be changed in combat."] end
    local k1, k2 = GetBindingKey(Keys.BINDING)
    if k1 then SetBinding(k1) end
    if k2 then SetBinding(k2) end
    saveBindings()
    Keys.Apply()
    ns.Changed()
    return true
end

-- Key capture for the settings: a button that listens for the next key or mouse
-- button. Returns the chord for a key event, or nil for a key that can't be
-- bound alone.
local MOUSE_OK = { MiddleButton = true, Button4 = true, Button5 = true }
function Keys.ChordForKey(key)
    if not key or key == "UNKNOWN" then return nil end
    if IsKeyPressIgnoredForBinding and IsKeyPressIgnoredForBinding(key) then return nil end
    if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL"
        or key == "LALT" or key == "RALT" or key == "LMETA" or key == "RMETA" then return nil end
    if CreateKeyChordStringUsingMetaKeyState then return CreateKeyChordStringUsingMetaKeyState(key) end
    return key
end

function Keys.ChordForMouse(button)
    if not MOUSE_OK[button] then return nil end
    local key = GetConvertedKeyOrButton and GetConvertedKeyOrButton(button) or button
    return Keys.ChordForKey(key)
end

-- While a key is being set in the settings, and for a moment after, the wheel
-- ignores its key.
Keys.capturing = false
local quietUntil = 0
function Keys.Quiet(seconds) quietUntil = GetTime() + (seconds or 0.4) end
function Keys.IsQuiet() return Keys.capturing or GetTime() < quietUntil end

-- True when a mouse button ("MiddleButton", "Button4"...) is the wheel's key.
function Keys.IsWheelButton(button)
    local key = Keys.Current()
    if not key or not button then return false end
    local _, base = split(key)
    local converted = GetConvertedKeyOrButton and GetConvertedKeyOrButton(button) or button
    return base == converted or base == button:upper()
end

owner:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        local jobs = waiting
        waiting = {}
        for _, fn in pairs(jobs) do fn() end
    elseif event == "UPDATE_BINDINGS" then
        -- The player may have rebound the wheel under Key Bindings.
        Keys.Apply()
        ns.Changed()
    end
end)

function Keys.Init()
    owner:RegisterEvent("UPDATE_BINDINGS")
    Keys.Apply()
end
