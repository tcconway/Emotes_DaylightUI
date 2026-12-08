-- The emote catalog: featured emotes with their own icon, every other emote the
-- game knows (EMOTE<i>_TOKEN / EMOTE<i>_CMD1), and the player's custom text
-- emotes. Pictures are optional: white single-color PNGs in Media/Emotes,
-- listed in Media/Emotes/Icons.lua and tinted in game. Without one an emote
-- shows its name as text.
local _, ns = ...
if ns.off then return end
local L = ns.L
local floor = math.floor

local Emotes = {}
ns.Emotes = Emotes

local ICONS = ns.MEDIA .. "Emotes\\"
Emotes.ICONS = ICONS

-- kind: "anim" plays an animation, "voice" an animation with a voice line.
Emotes.featured = {
    { token = "WAVE", kind = "anim" },
    { token = "HELLO", kind = "voice" },
    { token = "BYE", kind = "voice" },
    { token = "THANK", kind = "voice" },
    { token = "WELCOME", kind = "voice" },
    { token = "BOW", kind = "anim" },
    { token = "SALUTE", kind = "anim" },
    { token = "CHEER", kind = "voice" },
    { token = "APPLAUD", kind = "anim" },
    { token = "CLAP", kind = "anim" },
    { token = "CONGRATULATE", kind = "voice" },
    { token = "DANCE", kind = "anim" },
    { token = "LAUGH", kind = "anim" },
    { token = "JOKE", kind = "voice" },
    { token = "KISS", kind = "anim" },
    { token = "HUG", kind = "anim" },
    { token = "FLIRT", kind = "voice" },
    { token = "SHY", kind = "anim" },
    { token = "FLEX", kind = "anim" },
    { token = "ROAR", kind = "anim" },
    { token = "CHICKEN", kind = "anim" },
    { token = "RUDE", kind = "anim" },
    { token = "RASP", kind = "voice" },
    { token = "CRY", kind = "anim" },
    { token = "BEG", kind = "anim" },
    { token = "POINT", kind = "anim" },
    { token = "NOD", kind = "voice" },
    { token = "NO", kind = "voice" },
    { token = "SHRUG", kind = "anim" },
    { token = "TALK", kind = "anim" },
    { token = "EAT", kind = "anim" },
    { token = "SIT", kind = "anim" },
    { token = "STAND", kind = "anim" },
    { token = "KNEEL", kind = "anim" },
    { token = "SLEEP", kind = "anim" },
    { token = "LEAN", kind = "anim" },
    { token = "TRAIN", kind = "voice" },
    { token = "CHARGE", kind = "voice" },
    { token = "ATTACKMYTARGET", kind = "voice" },
    { token = "OPENFIRE", kind = "voice" },
    { token = "INCOMING", kind = "voice" },
    { token = "FLEE", kind = "voice" },
    { token = "FOLLOW", kind = "voice" },
    { token = "WAIT", kind = "voice" },
    { token = "HELPME", kind = "voice" },
    { token = "HEALME", kind = "voice" },
    { token = "OOM", kind = "voice" },
    { token = "FORTHEALLIANCE", kind = "voice", faction = "Alliance" },
    { token = "FORTHEHORDE", kind = "voice", faction = "Horde" },
}

local featuredBy = {}
for _, e in ipairs(Emotes.featured) do featuredBy[e.token] = e end

-- The game's emote index, built on first use: token -> i.
local index
local function gameIndex()
    if index then return index end
    index = {}
    for i = 1, (MAXEMOTEINDEX or 0) do
        local token = _G["EMOTE" .. i .. "_TOKEN"]
        if type(token) == "string" and token ~= "" and token ~= "UNUSED" then index[token] = i end
    end
    return index
end

function Emotes.Exists(token)
    -- Before the index can be read (or on a client without it) trust the
    -- featured list.
    local idx = gameIndex()
    if next(idx) == nil then return featuredBy[token] ~= nil end
    return idx[token] ~= nil
end

function Emotes.Command(token)
    local i = gameIndex()[token]
    return i and _G["EMOTE" .. i .. "_CMD1"] or ("/" .. token:lower())
end

function Emotes.Label(token)
    local name = ns.EMOTE_NAMES[token]
    if name then return L[name] end
    local cmd = Emotes.Command(token):gsub("^/", "")
    return cmd:sub(1, 1):upper() .. cmd:sub(2)
end

function Emotes.HasIcon(key)
    return type(key) == "string" and ns.ICON_FILES ~= nil and ns.ICON_FILES[key] == true
end

-- The picture's path, or nil when it isn't listed in Media/Emotes/Icons.lua.
function Emotes.IconFile(key)
    if not Emotes.HasIcon(key) then return nil end
    return ICONS .. key .. ".png"
end

function Emotes.TokenIcon(token)
    return Emotes.IconFile(token:lower())
end

-- A short name for a text placeholder on a socket.
function Emotes.Short(label)
    label = label or ""
    if #label <= 9 then return label end
    local first = label:match("^(%S+)")
    if first and #first <= 9 then return first end
    return label:sub(1, 8) .. "."
end

function Emotes.IsAvailable(token)
    local e = featuredBy[token]
    if e and e.faction and e.faction ~= UnitFactionGroup("player") then return false end
    return Emotes.Exists(token)
end

function Emotes.IsFeatured(token) return featuredBy[token] ~= nil end

-- Emotes you can hear without a spoken line of their own: laughs, sobs, clucks,
-- a whistle. The game's voice list leaves them out and it can't be asked, so
-- they're listed here (from the Voice column at
-- warcraft.wiki.gg/wiki/API_DoEmote). Add or remove a token if the game
-- differs.
local SOUNDS = {
    "APOLOGIZE", "APPLAUD", "BEG", "BORED", "CACKLE", "CHICKEN", "CHUCKLE", "CRY", "DRINK", "EAT",
    "GIGGLE", "GLOAT", "GUFFAW", "KISS", "LAUGH", "MOO", "MOURN", "OOPS", "ROAR", "ROFL", "RUDE",
    "SIGH", "TAUNT", "THREATEN", "VIOLIN", "WHISTLE", "WHOA", "YAWN", "YW",
}

-- Emotes that make a sound: our featured voice lines, SOUNDS, and the game's
-- own voice list.
local voiced
function Emotes.HasVoice(token)
    if not voiced then
        voiced = {}
        for _, e in ipairs(Emotes.featured) do
            if e.kind == "voice" then voiced[e.token] = true end
        end
        for _, t in ipairs(SOUNDS) do voiced[t] = true end
        if type(TextEmoteSpeechList) == "table" then
            for _, t in ipairs(TextEmoteSpeechList) do
                if type(t) == "string" then voiced[t] = true end
            end
        end
    end
    return voiced[token] == true
end

-- The speaker for voice emotes: the game's own voice chat speaker, or Daylight
-- UI's voice icon on a client without it.
Emotes.SPEAKER_ATLAS = "voicechat-icon-speaker"
function Emotes.HasSpeakerAtlas()
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(Emotes.SPEAKER_ATLAS) ~= nil
end

-- Puts the speaker on a texture.
function Emotes.SetSpeaker(tex)
    if Emotes.HasSpeakerAtlas() then
        tex:SetAtlas(Emotes.SPEAKER_ATLAS)
    else
        tex:SetTexture(ns.API.Media("ui-voice.png"))
    end
end

-- A small speaker for a line of text, in its own colors unless r, g, b (0-1)
-- tint it.
function Emotes.VoiceTag(size, r, g, b)
    size = size or 12
    local R, G, B = floor((r or 1) * 255), floor((g or 1) * 255), floor((b or 1) * 255)
    if Emotes.HasSpeakerAtlas() then
        return string.format("|A:%s:%d:%d:0:0:%d:%d:%d|a", Emotes.SPEAKER_ATLAS, size, size, R, G, B)
    end
    return string.format("|T%s:%d:%d:0:0:32:32:0:32:0:32:%d:%d:%d|t", ns.API.Media("ui-voice.png"),
        size, size, R, G, B)
end

-- "token:WAVE" / "custom:3" -> { kind, token?, id?, label, icon, text?,
-- command? } or nil.
function Emotes.Resolve(entry)
    if type(entry) ~= "string" then return nil end
    local kind, value = entry:match("^(%a+):(.+)$")
    if kind == "token" then
        local label = Emotes.Label(value)
        return { kind = "token", token = value, label = label, short = Emotes.Short(label),
                 icon = Emotes.TokenIcon(value), command = Emotes.Command(value),
                 voice = Emotes.HasVoice(value) }
    elseif kind == "custom" then
        local c = ns.db and ns.db.custom[value]
        if not c then return nil end
        local label = c.label or L["Custom"]
        return { kind = "custom", id = value, label = label, short = Emotes.Short(label), text = c.text,
                 icon = Emotes.IconFile(c.icon), command = "/e" }
    end
end

-- Lists for the picker. Each entry: { entry, label, icon, command }.
function Emotes.FeaturedList()
    local out = {}
    for _, e in ipairs(Emotes.featured) do
        if Emotes.IsAvailable(e.token) then
            out[#out + 1] = { entry = "token:" .. e.token, label = Emotes.Label(e.token),
                              icon = Emotes.TokenIcon(e.token), command = Emotes.Command(e.token),
                              voice = Emotes.HasVoice(e.token) }
        end
    end
    return out
end

local allCache
function Emotes.AllList()
    if allCache then return allCache end
    local out = {}
    for token in pairs(gameIndex()) do
        if Emotes.IsAvailable(token) then
            out[#out + 1] = { entry = "token:" .. token, label = Emotes.Label(token),
                              icon = Emotes.TokenIcon(token), command = Emotes.Command(token),
                              voice = Emotes.HasVoice(token) }
        end
    end
    if #out == 0 then return Emotes.FeaturedList() end
    table.sort(out, function(a, b) return a.label:lower() < b.label:lower() end)
    allCache = out
    return out
end

function Emotes.CustomList()
    local out = {}
    for id, c in pairs(ns.db and ns.db.custom or {}) do
        out[#out + 1] = { entry = "custom:" .. id, id = id, label = c.label or L["Custom"],
                          icon = Emotes.IconFile(c.icon), command = c.text or "" }
    end
    table.sort(out, function(a, b) return a.label:lower() < b.label:lower() end)
    return out
end

-- Picture keys a custom emote can pick from: every one listed in
-- Media/Emotes/Icons.lua.
function Emotes.IconChoices()
    local out = {}
    for key, on in pairs(ns.ICON_FILES or {}) do
        if on == true then out[#out + 1] = key end
    end
    table.sort(out)
    return out
end
