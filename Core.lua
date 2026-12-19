-- Emotes: plugin registration, saved data and performing an emote.
-- Uses only DaylightUI.API (see DaylightUI/API.md); nothing of Daylight UI's is
-- copied here.
local ADDON, ns = ...
local L = ns.L

local DUI = DaylightUI
local API = DUI and DUI.API
if not API or API.major ~= 1 then
    ns.off = true
    return
end

ns.API = API
ns.ADDON = ADDON
ns.NAME = "Emotes"
ns.PATH = "Interface\\AddOns\\" .. ADDON .. "\\"
ns.MEDIA = ns.PATH .. "Media\\"

local plugin = DUI:RegisterPlugin(ns.NAME, {
    addon = ADDON,
    needs = { 1, 22 },
    color = "f2b866",
    short = "Emotes",
    blurb = L["A radial emote wheel: press a key, click an emote."],
})
if not plugin or plugin.off then
    ns.off = true
    return
end

ns.me = API.For(ns.NAME)

-- ---------------------------------------------------------------------
-- Settings in the Daylight UI profile (standard option rows)
-- ---------------------------------------------------------------------

-- The wheel's proportions, in pixels at 100% (the Size setting scales them all
-- together).
ns.RADIUS = 110         -- from the middle to each socket's middle
ns.ICON_SIZE = 34
ns.DEAD_ZONE = 26       -- nothing is aimed at this close to the middle

ns.DEFAULTS = {
    openAt = "cursor",     -- "cursor" | "fixed"
    trigger = "press",     -- "press" | "hold"
    altKey = "SHIFT",      -- "SHIFT" | "SPACE" | "CTRL" | "ALT"
    scale = 1,             -- 1 = 100%
    sound = true,
    showIcons = true,      -- off, each socket shows the emote's name instead
    autoCloseOn = true,    -- the wheel closes by itself once the mouse rests...
    autoClose = 5,         -- ...for this many seconds
    padBuzz = true,        -- a controller taps as the stick reaches an emote
    -- Secondary Emotes' color: "good" (Daylight green) | "shift" (the accent's
    -- opposite hue) | "custom"
    altScheme = "good",
    altColor = { 0.58, 0.52, 0.96 },
}

function ns.Get(key)
    local v = API.GetSetting(ns.NAME, key)
    if v == nil then return ns.DEFAULTS[key] end
    -- The first build saved size as 100 for 100%; Daylight UI's sliders use 1.
    if key == "scale" and type(v) == "number" and v > 5 then v = v / 100 end
    -- The first Close after slider used 0 for off; the switch says that now.
    if key == "autoClose" and (type(v) ~= "number" or v < 1) then v = ns.DEFAULTS.autoClose end
    return v
end

-- Each set's color. The Emotes wear the player's accent; the Secondary Emotes
-- the accent's opposite hue (or a color of their own), so the two never look
-- alike.
local function hsv(r, g, b)
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local d = hi - lo
    local h = 0
    if d > 0 then
        if hi == r then h = ((g - b) / d) % 6
        elseif hi == g then h = (b - r) / d + 2
        else h = (r - g) / d + 4 end
        h = h / 6
    end
    return h, hi > 0 and d / hi or 0, hi
end

local function rgb(h, s, v)
    local i = math.floor(h * 6) % 6
    local f = h * 6 - math.floor(h * 6)
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    if i == 0 then return v, t, p elseif i == 1 then return q, v, p elseif i == 2 then return p, v, t
    elseif i == 3 then return p, q, v elseif i == 4 then return t, p, v end
    return v, p, q
end

local function custom()
    local c = ns.Get("altColor")
    if type(c) ~= "table" then c = ns.DEFAULTS.altColor end
    return c[1] or c.r or 1, c[2] or c.g or 1, c[3] or c.b or 1
end

function ns.SetColor(setId)
    if setId ~= "B" then return API.Accent() end
    local scheme = ns.Get("altScheme")
    if scheme == "custom" then return custom() end
    if scheme ~= "shift" then
        -- Daylight UI's green, the one on its Accept buttons' words.
        local c = API.Colors().GOOD
        if type(c) == "table" then return c[1], c[2], c[3] end
        return custom()
    end
    local h, s, v = hsv(API.Accent())
    -- A near-white or gray accent has no hue to turn: use the default color
    -- instead.
    if s < 0.15 then return custom() end
    return rgb((h + 0.5) % 1, math.max(s, 0.45), math.max(v, 0.75))
end

ns.ALT_NAMES = { SPACE = "Space", SHIFT = "Shift", CTRL = "Ctrl", ALT = "Alt" }
-- A Mac keyboard prints Option where a PC one prints Alt.
if IsMacClient and IsMacClient() then ns.ALT_NAMES.ALT = "Option" end

function ns.AltName()
    return L[ns.ALT_NAMES[ns.Get("altKey")] or "Shift"]
end

-- The key that leaves your target out of an emote while you pick: Alt (Option
-- on a Mac), or Shift when Alt already shows the Secondary Emotes. Not a
-- setting.
function ns.NoTargetKey()
    return ns.Get("altKey") == "ALT" and "SHIFT" or "ALT"
end

-- ---------------------------------------------------------------------
-- Own saved data: each character's two sets, and the account's custom emotes
-- ---------------------------------------------------------------------

ns.MIN_SLOTS, ns.MAX_SLOTS = 2, 12
ns.SETS = { "A", "B" }

-- In the order you'd use them, clockwise from the top: from meeting someone to
-- saying goodbye.
local DEFAULT_SETS = {
    A = { count = 8, slots = { "token:HELLO", "token:BOW", "token:NOD", "token:NO",
                               "token:LAUGH", "token:CHEER", "token:THANK", "token:BYE" } },
    B = { count = 8, slots = { "token:WAVE", "token:SALUTE", "token:FLEX", "token:CHICKEN",
                               "token:JOKE", "token:DANCE", "token:CRY", "token:KISS" } },
}

local function copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = type(v) == "table" and copy(v) or v end
    return out
end

local function clampCount(n)
    n = math.floor(tonumber(n) or 8)
    return math.max(ns.MIN_SLOTS, math.min(ns.MAX_SLOTS, n))
end

-- DaylightUIEmotesDB (account): custom emotes, shared by every character, and
-- the controller's button (padButton).
-- DaylightUIEmotesCharDB (each character): the two sets.
function ns.InitDB()
    local db = type(DaylightUIEmotesDB) == "table" and DaylightUIEmotesDB or {}
    DaylightUIEmotesDB = db
    local char = type(DaylightUIEmotesCharDB) == "table" and DaylightUIEmotesCharDB or {}
    DaylightUIEmotesCharDB = char
    -- Sets used to be the account's. The first character to log in after that
    -- changed keeps them; the rest start from the defaults.
    if type(char.sets) ~= "table" then
        char.sets = type(db.sets) == "table" and db.sets or {}
    end
    db.sets = nil
    db.version, char.version = 2, 1
    for _, id in ipairs(ns.SETS) do
        local set = char.sets[id]
        if type(set) ~= "table" then
            set = copy(DEFAULT_SETS[id])
            char.sets[id] = set
        end
        set.count = clampCount(set.count)
        if type(set.slots) ~= "table" then set.slots = {} end
    end
    if type(db.custom) ~= "table" then db.custom = {} end
    db.nextCustom = tonumber(db.nextCustom) or 1
    ns.db, ns.char = db, char
end

function ns.GetSet(id)
    return ns.char and ns.char.sets[id]
end

function ns.SetCount(id, n)
    local set = ns.GetSet(id)
    if not set then return end
    set.count = clampCount(n)
    ns.Changed()
end

function ns.SetSlot(id, index, entry)
    local set = ns.GetSet(id)
    if not set then return end
    set.slots[index] = entry
    ns.Changed()
end

function ns.SwapSlots(id, a, b)
    local set = ns.GetSet(id)
    if not set or a == b then return end
    set.slots[a], set.slots[b] = set.slots[b], set.slots[a]
    ns.Changed()
end

-- Ready-made sets for the editor's Load menu, each 8 emotes clockwise from the
-- top. "default" is the set's own default (DEFAULT_SETS), so it differs by set.
ns.PRESETS = {
    { id = "default", label = "Default" },
    { id = "social", label = "Social", slots = { "token:WAVE", "token:HELLO", "token:BOW", "token:NOD",
                                                  "token:NO", "token:LAUGH", "token:THANK", "token:BYE" } },
    { id = "party", label = "Party", slots = { "token:CHARGE", "token:ATTACKMYTARGET", "token:INCOMING",
                                                "token:HELPME", "token:HEALME", "token:OOM", "token:FOLLOW",
                                                "token:WAIT" } },
    { id = "fun", label = "Fun", slots = { "token:DANCE", "token:JOKE", "token:FLEX", "token:CHICKEN",
                                            "token:KISS", "token:HUG", "token:CRY", "token:ROAR" } },
}

-- What a set held before its last load, for the Load menu's Previous.
function ns.HasPrevious(id)
    return ns.char ~= nil and type(ns.char.previous) == "table" and type(ns.char.previous[id]) == "table"
end

local function sameSet(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or a.count ~= b.count then return false end
    for i = 1, a.count do
        if a.slots[i] ~= b.slots[i] then return false end
    end
    return true
end

-- The set a preset would load (an ns.PRESETS id, or "previous"), or nil.
local function presetSet(id, presetId)
    if presetId == "previous" then
        return ns.HasPrevious(id) and copy(ns.char.previous[id]) or nil
    elseif presetId == "default" then
        return copy(DEFAULT_SETS[id])
    end
    for _, p in ipairs(ns.PRESETS) do
        if p.id == presetId and p.slots then return { count = #p.slots, slots = copy(p.slots) } end
    end
end

-- True when the set already holds what the preset would load.
function ns.IsPresetLoaded(id, presetId)
    if not ns.char or not DEFAULT_SETS[id] then return false end
    return sameSet(ns.char.sets[id], presetSet(id, presetId))
end

-- Fills the set from a preset (an ns.PRESETS id, or "previous"). The set as it
-- was is kept as its Previous, so loading Previous swaps back and forth and
-- nothing is lost. Custom emotes stay in the list; they only leave this set.
function ns.LoadPreset(id, presetId)
    if not ns.char or not DEFAULT_SETS[id] then return false end
    if type(ns.char.previous) ~= "table" then ns.char.previous = {} end
    local new = presetSet(id, presetId)
    -- Loading what's already there would only overwrite Previous with it.
    if not new or sameSet(ns.char.sets[id], new) then return false end
    ns.char.previous[id] = copy(ns.char.sets[id])
    ns.char.sets[id] = new
    ns.Changed()
    return true
end

-- Custom emotes: { label, text, icon }. Returns the new entry id.
function ns.AddCustom(label, text, icon)
    local db = ns.db
    local id = tostring(db.nextCustom)
    db.nextCustom = db.nextCustom + 1
    db.custom[id] = { label = label, text = text, icon = icon }
    ns.Changed()
    return "custom:" .. id
end

function ns.UpdateCustom(id, label, text, icon)
    local c = ns.db.custom[id]
    if not c then return end
    c.label, c.text, c.icon = label, text, icon
    ns.Changed()
end

-- Other characters' sets may still name it: there it reads as an empty slot.
-- Ids are never reused, so it can't turn into another emote.
function ns.RemoveCustom(id)
    ns.db.custom[id] = nil
    local entry = "custom:" .. id
    for _, setId in ipairs(ns.SETS) do
        local slots = ns.GetSet(setId).slots
        for i = 1, ns.MAX_SLOTS do
            if slots[i] == entry then slots[i] = nil end
        end
    end
    ns.Changed()
end

-- Everything that shows sets (the wheel, the editor, the sample) listens here.
local listeners = {}
function ns.OnChanged(fn) listeners[#listeners + 1] = fn end
function ns.Changed()
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end
end

-- ---------------------------------------------------------------------
-- Performing
-- ---------------------------------------------------------------------

function ns.Print(msg)
    print("|cfff2b866" .. L["Emotes"] .. "|r: " .. msg)
end

local function targetName()
    if not UnitExists("target") then return nil end
    local name = UnitName("target")
    if name == nil or (issecretvalue and issecretvalue(name)) then return nil end
    return name
end

local function sendEmoteText(text)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not send then return false end
    return pcall(send, text, "EMOTE")
end

-- "none" as the target's name aims the emote at nobody; without one the game
-- uses your target.
local function playEmote(token, noTarget)
    local who = noTarget and "none" or nil
    if C_ChatInfo and C_ChatInfo.PerformEmote then
        -- Returns false on WoW: Forever even when the emote plays, so only
        -- errors count.
        if pcall(C_ChatInfo.PerformEmote, token, who) then return true end
    end
    if DoEmote then return (pcall(DoEmote, token, who)) end
    return false
end

local warned
function ns.Perform(entry, noTarget)
    local e = ns.Emotes and ns.Emotes.Resolve(entry)
    if not e then return false end
    local ok
    if e.kind == "custom" then
        local text = e.text or ""
        if text:find("%%t") then
            local name = not noTarget and targetName() or L["everyone"]
            text = text:gsub("%%t", (name:gsub("%%", "%%%%")))
        end
        if text == "" then return false end
        ok = sendEmoteText(text)
    else
        ok = playEmote(e.token, noTarget)
    end
    if not ok and not warned then
        warned = true
        ns.Print(L["The game didn't let that emote through here."])
    end
    if ok and ns.Get("sound") and SOUNDKIT then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    end
    return ok
end

-- ---------------------------------------------------------------------
-- Opening the settings
-- ---------------------------------------------------------------------

function ns.OpenSettings(page)
    page = page or "Emotes.wheel"
    -- Showing a given page isn't a promised call yet; fall back to the window's
    -- toggle.
    local panel = DUI.OptionsPanel
    if type(panel) == "table" and type(panel.Show) == "function" and pcall(panel.Show, page) then return end
    if DaylightUI_OpenOptions then DaylightUI_OpenOptions() end
end

local function slash(rest)
    rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if rest == "open" and ns.Wheel then
        ns.Wheel.Open()
    elseif rest == "keytest" then
        -- Prints what the game reports while a key is being set: helps with
        -- keyboards that name their keys differently (a Mac's Option and
        -- Command).
        ns.keyTest = not ns.keyTest
        ns.Print(ns.keyTest and L["Key test on: set a key under Settings > Triggers to see what the game reports."]
            or L["Key test off."])
    else
        ns.OpenSettings(rest == "slots" and "Emotes.slots" or nil)
    end
end

-- /dui emotes and /dui emote do the same. Daylight UI refuses a word another
-- addon already took.
ns.me.RegisterCommand("emotes", slash,
    function() return L["Opens the Emotes settings (/dui emotes slots for your emote sets)."] end)
ns.me.RegisterCommand("emote", slash, function() return L["Same as /dui emotes."] end)
