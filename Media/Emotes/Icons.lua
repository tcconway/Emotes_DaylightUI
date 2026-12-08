-- Which emote pictures exist in this folder. The game can't tell an addon
-- whether a file is there, so each picture you add gets one line here. Until
-- then the wheel shows the emote's name as text.
--
-- To add one:
--   1. Save a square PNG (128x128), white on a transparent background
--      (it's tinted in game), as Media/Emotes/<key>.png. The key is the emote's
--      token in lower case: wave.png, dance.png, thank.png ...
--   2. Add the key below:  wave = true,
--   3. /reload
--
-- Pictures for custom emotes can use any key (heart.png -> heart = true); every
-- key listed here can be picked for a custom emote in the settings.
local _, ns = ...

ns.ICON_FILES = {
    applaud = true,
    attackmytarget = true,
    beg = true,
    bow = true,
    bye = true,
    charge = true,
    cheer = true,
    chicken = true,
    clap = true,
    congratulate = true,
    cry = true,
    dance = true,
    eat = true,
    flee = true,
    flex = true,
    flirt = true,
    follow = true,
    forthealliance = true,
    forthehorde = true,
    healme = true,
    hello = true,
    helpme = true,
    hug = true,
    incoming = true,
    joke = true,
    kiss = true,
    kneel = true,
    laugh = true,
    lean = true,
    no = true,
    nod = true,
    oom = true,
    openfire = true,
    point = true,
    rasp = true,
    roar = true,
    rude = true,
    salute = true,
    shrug = true,
    shy = true,
    sit = true,
    sleep = true,
    stand = true,
    talk = true,
    thank = true,
    train = true,
    wait = true,
    wave = true,
    welcome = true,
}
