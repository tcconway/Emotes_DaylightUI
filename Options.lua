-- The Emotes section of Daylight UI's options window: two pages.
-- Rows with a key save in the Daylight UI profile (ns.DEFAULTS); the custom
-- rows (key capture, sets editor, custom emotes) draw themselves (Editor.lua).
local _, ns = ...
if ns.off then return end

local Editor, L = ns.Editor, ns.L

local function unlock()
    -- Daylight UI has no promised call for unlock mode; its own slash command
    -- does it.
    if SlashCmdList and SlashCmdList.DAYLIGHTUI then
        SlashCmdList.DAYLIGHTUI("unlock")
    end
end

local function noPad() return not ns.Pad.Enabled() end

ns.OPTIONS = { pages = {
    {
        id = "wheel",
        label = "Settings",
        desc = "Press your key to open the wheel, click an emote. Hold the Secondary Emotes key for your other set.",
        groups = {
            {
                label = "Triggers",
                items = {
                    -- fits: the row works at any width, so its card can stay
                    -- half width (Daylight UI widens cards holding custom rows
                    -- unless they say so).
                    { type = "custom", label = "Wheel key", build = Editor.BuildKeyRow, fits = true,
                      update = Editor.UpdateKeyRow, height = Editor.KeyRowHeight },
                    { type = "dropdown", key = "trigger", label = "Trigger",
                      desc = "Press to open: the wheel stays open until you click an emote, right-click or press Esc. Hold & release: hold the key, aim, let go to pick.",
                      values = { press = "Press to open", hold = "Hold & release" }, order = { "press", "hold" } },
                    { type = "dropdown", key = "altKey", label = "Secondary Emotes",
                      desc = "Hold it while the wheel is open to show your Secondary Emotes. If you pick Space: in combat the game won't let it be held back, so it also makes you jump there.",
                      values = ns.ALT_NAMES,
                      order = { "SHIFT", "SPACE", "CTRL", "ALT" } },
                    -- Always on the page (a desc shows only on hover): the
                    -- no-target key has no setting.
                    { type = "text", label = function()
                        return string.format(L["Tip: Hold %s while you pick any emote to leave your target out of it."],
                            L[ns.ALT_NAMES[ns.NoTargetKey()]])
                    end },
                    { type = "toggle", key = "autoCloseOn", label = "Close by itself",
                      desc = "Closes the wheel when the mouse rests for a while. Off, it stays open until you pick an emote, right-click or press Esc.",
                      disabled = function(get) return get("trigger") == "hold" end },
                    { type = "slider", key = "autoClose", label = "Close after (seconds)", min = 1, max = 30, step = 1,
                      desc = "How long the mouse can rest before the wheel closes.",
                      disabled = function(get) return get("trigger") == "hold" or not get("autoCloseOn") end },
                },
            },
            {
                -- Only with a controller: the game's controller support is on.
                label = "Controller",
                items = {
                    { type = "custom", label = "Controller button", build = Editor.BuildPadRow, fits = true,
                      update = Editor.UpdatePadRow, height = Editor.PadRowHeight, hidden = noPad },
                    { type = "toggle", key = "padBuzz", label = "Vibration",
                      desc = "The controller taps lightly as the stick reaches an emote.", hidden = noPad },
                },
            },
            {
                label = "Layout",
                items = {
                    { type = "dropdown", key = "openAt", label = "Open at",
                      desc = "At the mouse, or at a spot you place in Unlock Frames.",
                      values = { cursor = "The mouse", fixed = "A fixed spot" }, order = { "cursor", "fixed" } },
                    { type = "button", label = "Place the wheel", text = "Unlock frames", func = unlock,
                      desc = "Opens Unlock Frames, where the Emote Wheel's handle sets its spot.",
                      hidden = function(get) return get("openAt") ~= "fixed" end },
                    { type = "toggle", key = "showIcons", label = "Show icons",
                      desc = "Off, each emote on the wheel shows its name instead of its picture." },
                    { type = "slider", key = "scale", label = "Size", min = 0.5, max = 2, step = 0.05, unit = "%" },
                    { type = "dropdown", key = "altScheme", label = "Secondary Emotes color",
                      desc = "While your Secondary Emotes show, the ring round the middle, the pointer and the emote you aim at turn this color.",
                      values = { good = "Daylight green", shift = "Opposite of my accent", custom = "One color" },
                      order = { "good", "shift", "custom" } },
                    { type = "color", key = "altColor", label = "Custom color",
                      desc = "Used when Secondary Emotes color is One color.",
                      disabled = function(get) return get("altScheme") ~= "custom" end },
                },
            },
            {
                label = "Audio",
                items = {
                    { type = "toggle", key = "sound", label = "Sound on pick",
                      desc = "Plays a soft click when you pick an emote from the wheel, so you hear that it went through." },
                },
            },
        },
    },
    {
        id = "slots",
        label = "Emote sets",
        desc = "Choose what's on the wheel. Your Secondary Emotes show while you hold the Secondary Emotes key.",
        groups = {
            {
                label = "Emotes",
                items = {
                    { type = "custom", label = "Emotes editor", build = Editor.SetRow("A").build,
                      update = Editor.SetRow("A").update, height = Editor.SetRow("A").height },
                },
            },
            {
                label = "Secondary Emotes",
                items = {
                    { type = "custom", label = "Secondary Emotes editor", build = Editor.SetRow("B").build,
                      update = Editor.SetRow("B").update, height = Editor.SetRow("B").height },
                },
            },
            {
                label = "Custom emotes",
                items = {
                    { type = "custom", label = "Custom emotes", build = Editor.BuildCustom,
                      update = Editor.UpdateCustom, height = Editor.CustomHeight },
                },
            },
        },
    },
} }
