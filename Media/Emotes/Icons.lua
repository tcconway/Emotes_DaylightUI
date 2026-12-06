-- Which emote pictures exist in this folder. The game can't tell an addon whether a file is
-- there, so each picture you add gets one line here. Until then the wheel shows the emote's
-- name as text.
--
-- To add one:
--   1. Save a square PNG (128x128), white on a transparent background
--      (it's tinted in game), as Media/Emotes/<key>.png. The key is the emote's
--      token in lower case: wave.png, dance.png, thank.png ...
--   2. Add the key below:  wave = true,
--   3. /reload
--
-- Pictures for custom emotes can use any key (heart.png -> heart = true); every key listed
-- here can be picked for a custom emote in the settings.
local _, ns = ...

ns.ICON_FILES = {
    -- wave = true,
    -- dance = true,
}
