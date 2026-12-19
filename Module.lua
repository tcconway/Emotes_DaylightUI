-- Registers the Emotes module with Daylight UI (loaded last).
local _, ns = ...
if ns.off then return end
local L = ns.L

DaylightUI:RegisterModule(ns.NAME, {
    plugin = ns.NAME,
    label = L["Emotes"],
    defaults = ns.DEFAULTS,
    options = ns.OPTIONS,
    OnEnable = function()
        ns.InitDB()
        ns.Keys.Init()
        ns.Pad.Init()
        ns.Wheel.Init()
        if not ns.db.welcomed then
            ns.db.welcomed = true
            if not ns.Keys.Current() then
                ns.Print(L["pick a key for the emote wheel in /dui emotes."])
            end
        end
    end,
    OnSettingChanged = function(_, path)
        if path == "altKey" then ns.Keys.Apply() end
        ns.Wheel.Refresh()
        ns.Changed()
    end,
    OnStyleChanged = function()
        ns.Wheel.Restyle()
        ns.Changed()
    end,
})
