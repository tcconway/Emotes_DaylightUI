-- Strings. English is the key itself; a translation fills L for its locale:
--   ns.AddLocale("deDE", function(L) L["Emotes"] = "Emotes" end)
local _, ns = ...

local L = setmetatable({}, { __index = function(_, key) return key end })
ns.L = L

function ns.AddLocale(locale, fill)
    if GetLocale() == locale then fill(L) end
end

-- Display names for the featured emotes (the game only gives slash commands).
ns.EMOTE_NAMES = {
    WAVE = "Wave", BOW = "Bow", DANCE = "Dance", APPLAUD = "Applaud", BEG = "Beg", CHICKEN = "Chicken",
    CRY = "Cry", EAT = "Eat", FLEX = "Flex", KISS = "Kiss", LAUGH = "Laugh", POINT = "Point",
    ROAR = "Roar", RUDE = "Rude", SALUTE = "Salute", SHY = "Shy", TALK = "Talk", STAND = "Stand",
    SIT = "Sit", SLEEP = "Sleep", KNEEL = "Kneel", LEAN = "Lean", HUG = "Hug", CLAP = "Clap",
    HELPME = "Help me", INCOMING = "Incoming", CHARGE = "Charge", FLEE = "Flee",
    ATTACKMYTARGET = "Attack target", OOM = "Out of mana", FOLLOW = "Follow me", WAIT = "Wait",
    HEALME = "Heal me", CHEER = "Cheer", OPENFIRE = "Open fire", RASP = "Raspberry", HELLO = "Hello",
    BYE = "Bye", NOD = "Nod", NO = "No", THANK = "Thank", WELCOME = "Welcome",
    CONGRATULATE = "Congrats", FLIRT = "Flirt", JOKE = "Joke", TRAIN = "Train", SHRUG = "Shrug",
    FORTHEALLIANCE = "For the Alliance", FORTHEHORDE = "For the Horde",
}

BINDING_NAME_DAYLIGHTUI_EMOTES_WHEEL = "Emotes: open the emote wheel"
