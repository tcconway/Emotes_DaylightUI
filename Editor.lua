-- The settings' own drawings (Daylight UI "custom" rows): the key capture row,
-- the controller's, the two sets' slot editors (each a wheel like the real one)
-- and custom emotes.
-- Everything is drawn with DaylightUI.API widgets so it sits in the page like
-- its own rows.
local _, ns = ...
if ns.off then return end
local L, API = ns.L, ns.API

local Editor = {}
ns.Editor = Editor

local floor, min, max = math.floor, math.min, math.max

-- Daylight UI's rows sit this far in from the card's edges; the custom rows
-- match.
local PAD = 14

local function ink(name)
    local c = API.Colors()[name] or { 1, 1, 1 }
    return c[1], c[2], c[3]
end

local function text(parent, size, color, justify)
    local fs = API.Text(parent, size or "body", justify)
    fs:SetTextColor(ink(color or "TEXT"))
    return fs
end

-- Asks the options window to lay out again after a row changed height (not a
-- promised call).
local function relayout()
    local panel = DaylightUI.OptionsPanel
    if type(panel) == "table" and type(panel.Refresh) == "function" then pcall(panel.Refresh) end
end

-- Changes the words on an API.Button / Tab / Chip after it's made.
local function buttonText(b, s)
    local fs = b.text or (b.GetFontString and b:GetFontString())
    if fs then fs:SetText(s) elseif b.SetText then b:SetText(s) end
end

local function tooltip(owner, title, lines)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 1, 1)
    for _, line in ipairs(lines or {}) do GameTooltip:AddLine(line, 0.76, 0.71, 0.62, true) end
    GameTooltip:Show()
end

-- ---------------------------------------------------------------------
-- Key row: "Wheel key  [ Middle Mouse ]  Clear"
-- ---------------------------------------------------------------------

local keyRow

local function stopCapture(b)
    b.capturing = false
    b.pending, b.pendingKey = nil, nil
    ns.Keys.capturing = false
    ns.Keys.Quiet()
    b:EnableKeyboard(false)
    if not InCombatLockdown() then pcall(b.SetPropagateKeyboardInput, b, true) end
    Editor.UpdateKeyRow()
end

-- A line under the key row after setting a key: why it wasn't used (a clash),
-- or what the key did before. It stays until the next key is set.
local keyMessage

local function finishCapture(b, chord)
    stopCapture(b)
    if not chord then return end
    if ns.Keys.Clashes(chord) then
        keyMessage = ns.Keys.ClashText(chord)
    else
        local ok, info = ns.Keys.Bind(chord)
        if ok then
            keyMessage = info and string.format(L["It was bound to %s, which has no key now."], info) or nil
        else
            keyMessage = info
        end
    end
    Editor.UpdateKeyRow()
end

function Editor.BuildKeyRow(row)
    keyRow = row
    row.title = text(row, "body", "TEXT")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -6)
    row.title:SetText(L["Wheel key"])
    -- The note gets its own line under the buttons, so a narrow card can't
    -- overlap them.
    row.note = text(row, "small", "LABEL", "LEFT")
    row.note:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -34)
    row.note:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.note:SetWordWrap(true)
    row.note:SetText(L["Also listed under Key Bindings > AddOns."])
    row.warn = text(row, "small", "WARN", "LEFT")
    row.warn:SetPoint("TOPLEFT", row.note, "BOTTOMLEFT", 0, -4)
    row.warn:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.warn:SetWordWrap(true)
    row.warn:Hide()

    local clear = API.Button(row, L["Clear"], 24)
    clear:SetSize(70, 24)
    clear:SetPoint("TOPRIGHT", row, "TOPRIGHT", -PAD, -4)
    clear:SetScript("OnClick", function()
        local ok, why = ns.Keys.Clear()
        if not ok and why then ns.Print(why) end
        Editor.UpdateKeyRow()
    end)
    row.clear = clear

    local b = API.Button(row, "", 24)
    b:SetSize(130, 24)
    b:SetPoint("RIGHT", clear, "LEFT", -8, 0)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self, button)
        if self.capturing then
            if (button == "LeftButton" or button == "RightButton") and not self.pending then stopCapture(self) end
            return
        end
        if button ~= "LeftButton" then return end
        if InCombatLockdown() then
            ns.Print(L["Keys can't be changed in combat."])
            return
        end
        self.capturing = true
        keyMessage = nil
        -- The wheel stays shut while a key is being set
        ns.Keys.capturing = true
        pcall(self.SetPropagateKeyboardInput, self, false)
        self:EnableKeyboard(true)
        Editor.UpdateKeyRow()
    end)
    -- The key is read on its way down but only bound once it's let go, while
    -- this button still holds the keyboard: otherwise the same press (its
    -- repeat or its key-up) would reach the new binding and open the wheel.
    b:SetScript("OnKeyDown", function(self, key)
        if not self.capturing then return end
        if key == "ESCAPE" then stopCapture(self) return end
        local chord = ns.Keys.ChordForKey(key)
        if ns.keyTest then
            ns.Print(string.format("key=%s chord=%s alt=%s ctrl=%s shift=%s meta=%s", tostring(key), tostring(chord),
                tostring(IsAltKeyDown()), tostring(IsControlKeyDown()), tostring(IsShiftKeyDown()),
                tostring(IsMetaKeyDown and IsMetaKeyDown())))
        end
        if chord and not self.pending then
            self.pending, self.pendingKey = chord, key
            buttonText(self, ns.Keys.Display(chord))
        end
    end)
    b:SetScript("OnKeyUp", function(self, key)
        if self.capturing and self.pending and key == self.pendingKey then
            finishCapture(self, self.pending)
        end
    end)
    -- Hooks keep API.Button's own hover and press looks.
    b:HookScript("OnMouseDown", function(self, button)
        if not self.capturing or self.pending then return end
        local chord = ns.Keys.ChordForMouse(button)
        if chord then self.pending, self.pendingKey = chord, button end
    end)
    b:HookScript("OnMouseUp", function(self, button)
        if self.capturing and self.pending and button == self.pendingKey then
            finishCapture(self, self.pending)
        end
    end)
    b:HookScript("OnHide", function(self) if self.capturing then stopCapture(self) end end)
    b:HookScript("OnEnter", function(self)
        tooltip(self, L["Wheel key"], { L["Click, then press the key (or Middle, Button 4 or Button 5 on the mouse)."],
                                        L["Esc stops listening."] })
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    row.capture = b
    -- A new Secondary Emotes key, or a key changed under Key Bindings, can
    -- bring or lift a clash.
    if not Editor.keyListening then
        Editor.keyListening = true
        ns.OnChanged(function() Editor.UpdateKeyRow() end)
    end
    Editor.UpdateKeyRow()
end

-- The warning shown under the key row now, or nil.
local function keyWarning()
    if keyMessage then return keyMessage end
    local current = ns.Keys.Current()
    if current and ns.Keys.Clashes(current) then
        return ns.Keys.ClashText(current) .. " " .. L["Until then, you can't reach your Secondary Emotes with it."]
    end
end

function Editor.KeyRowHeight()
    if not keyWarning() then return 56 end
    -- The warning may wrap in a half-width card: measure it when it's been
    -- drawn.
    local h = keyRow and keyRow.warn:IsShown() and keyRow.warn:GetStringHeight() or 24
    return 60 + math.max(12, math.ceil(h))
end


function Editor.UpdateKeyRow()
    if not keyRow then return end
    local b = keyRow.capture
    if b.capturing then
        buttonText(b, L["Press a key..."])
    else
        buttonText(b, ns.Keys.Display(ns.Keys.Current()))
    end
    local warn = keyWarning()
    local wasShown, oldText = keyRow.warn:IsShown(), keyRow.warn:GetText()
    keyRow.warn:SetTextColor(ink("WARN"))
    keyRow.warn:SetText(warn or "")
    keyRow.warn:SetShown(warn ~= nil)
    if wasShown ~= (warn ~= nil) or (warn and warn ~= oldText) then relayout() end
end

-- ---------------------------------------------------------------------
-- Controller row: "Wheel button  [ Left stick press ]  Clear"
-- ---------------------------------------------------------------------

local padRow
-- A line under the row after setting a button, as under the key row.
local padMessage

local function stopPadCapture(b)
    b.capturing, b.pending = false, nil
    ns.Keys.capturing = false
    ns.Keys.Quiet()
    if not InCombatLockdown() then
        pcall(b.EnableGamePadButton, b, false)
        b:EnableKeyboard(false)
        pcall(b.SetPropagateKeyboardInput, b, true)
    end
    Editor.UpdatePadRow()
end

function Editor.BuildPadRow(row)
    padRow = row
    row.title = text(row, "body", "TEXT")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -6)
    row.title:SetText(L["Wheel button"])
    row.note = text(row, "small", "LABEL", "LEFT")
    row.note:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -34)
    row.note:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.note:SetWordWrap(true)
    row.warn = text(row, "small", "WARN", "LEFT")
    row.warn:SetPoint("TOPLEFT", row.note, "BOTTOMLEFT", 0, -4)
    row.warn:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.warn:SetWordWrap(true)
    row.warn:Hide()

    local clear = API.Button(row, L["Clear"], 24)
    clear:SetSize(70, 24)
    clear:SetPoint("TOPRIGHT", row, "TOPRIGHT", -PAD, -4)
    clear:SetScript("OnClick", function()
        local ok, why = ns.Pad.Bind(nil)
        padMessage = nil
        if not ok and why then ns.Print(why) end
        Editor.UpdatePadRow()
    end)

    local b = API.Button(row, "", 24)
    b:SetSize(130, 24)
    b:SetPoint("RIGHT", clear, "LEFT", -8, 0)
    b:SetScript("OnClick", function(self)
        if self.capturing then
            if not self.pending then stopPadCapture(self) end
            return
        end
        if InCombatLockdown() then
            ns.Print(L["Keys can't be changed in combat."])
            return
        end
        if not self.EnableGamePadButton then return end
        self.capturing, padMessage = true, nil
        ns.Keys.capturing = true
        -- The keyboard only for Esc
        pcall(self.SetPropagateKeyboardInput, self, false)
        self:EnableKeyboard(true)
        pcall(self.EnableGamePadButton, self, true)
        Editor.UpdatePadRow()
    end)
    b:SetScript("OnKeyDown", function(self, key)
        if self.capturing and key == "ESCAPE" then stopPadCapture(self) end
    end)
    -- As with the key: read on its way down, bound once it's let go. Returning
    -- false keeps the press from the game.
    pcall(b.SetScript, b, "OnGamePadButtonDown", function(self, button)
        if not self.capturing then return true end
        if button == "PAD2" then
            stopPadCapture(self)
        elseif ns.Pad.Allowed(button) then
            if not self.pending then
                self.pending = button
                buttonText(self, ns.Pad.Name(button))
            end
        else
            padMessage = string.format(L["%s can't open the wheel. Press another button."], ns.Pad.Name(button))
            Editor.UpdatePadRow()
        end
        return false
    end)
    pcall(b.SetScript, b, "OnGamePadButtonUp", function(self, button)
        if not self.capturing or button ~= self.pending then return true end
        stopPadCapture(self)
        local ok, info = ns.Pad.Bind(button)
        if ok then
            padMessage = info and string.format(L["It was %s. It opens the wheel now."], info) or nil
        else
            padMessage = info
        end
        Editor.UpdatePadRow()
        return false
    end)
    b:HookScript("OnHide", function(self) if self.capturing then stopPadCapture(self) end end)
    -- A fight starting: the last moment it may give the keyboard back
    b:RegisterEvent("PLAYER_REGEN_DISABLED")
    b:SetScript("OnEvent", function(self) if self.capturing then stopPadCapture(self) end end)
    b:HookScript("OnEnter", function(self)
        tooltip(self, L["Wheel button"], { L["Click, then press a button on the controller. A, B and the triggers can't be used."],
                                           L["B or Esc stops listening."] })
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    row.capture = b
    Editor.UpdatePadRow()
end

function Editor.PadRowHeight()
    if not padRow then return 72 end
    local h = 40 + max(12, math.ceil(padRow.note:GetStringHeight() or 0))
    if padRow.warn:IsShown() then h = h + 4 + max(12, math.ceil(padRow.warn:GetStringHeight() or 0)) end
    return h
end

function Editor.UpdatePadRow()
    if not padRow then return end
    local b = padRow.capture
    if not (b.capturing and b.pending) then
        buttonText(b, b.capturing and L["Press a button..."] or ns.Pad.Name(ns.Pad.Button()))
    end
    -- The triggers as this controller names them
    padRow.note:SetText(string.format(
        L["Hold it, aim with the right stick, let go. Hold %s for your Secondary Emotes, %s to leave your target out. B cancels."],
        ns.Pad.Name(ns.Pad.SECONDARY), ns.Pad.Name(ns.Pad.NO_TARGET)))
    local warn = padRow.warn
    local wasShown, oldText = warn:IsShown(), warn:GetText()
    warn:SetTextColor(ink("WARN"))
    warn:SetText(padMessage or "")
    warn:SetShown(padMessage ~= nil)
    if wasShown ~= (padMessage ~= nil) or (padMessage and padMessage ~= oldText) then relayout() end
end

-- ---------------------------------------------------------------------
-- Set editors: one per set (Emotes, Secondary Emotes), each with its slot
-- count, ring of slots and emote picker. Editor.SetRow(id) gives a custom row's
-- build/update/height.
-- ---------------------------------------------------------------------

local SETS_HEIGHT = 380
local RING_AREA = 300
-- The chosen slot's size, as when it's aimed at on the wheel
local LIT_GROW = 1.15
local ROW_H = 26

local function newSetEditor(setId)
local ed = { set = setId, slot = 1, filter = "common", query = "" }

-- With nothing typed: the picked filter's list. Typing searches every emote,
-- custom ones too, whatever the filter; names and commands that start with the
-- words come first.
local function currentList()
    local q = ed.query
    if q == "" then
        if ed.filter == "custom" then return ns.Emotes.CustomList() end
        if ed.filter == "all" then return ns.Emotes.AllList() end
        return ns.Emotes.FeaturedList(ed.filter)
    end
    local out, later = {}, {}
    for _, list in ipairs({ ns.Emotes.CustomList(), ns.Emotes.AllList() }) do
        for _, item in ipairs(list) do
            local label, command = item.label:lower(), (item.command or ""):lower()
            if label:find(q, 1, true) == 1 or command:gsub("^/", ""):find(q, 1, true) == 1 then
                out[#out + 1] = item
            elseif label:find(q, 1, true) or command:find(q, 1, true) then
                later[#later + 1] = item
            end
        end
    end
    for _, item in ipairs(later) do out[#out + 1] = item end
    return out
end

local function paintRing()
    local set = ns.GetSet(ed.set)
    if not set then return end
    if ed.slot > set.count then ed.slot = set.count end
    -- Drawn as the real wheel is: its sizes, its centre, and the pointer at the
    -- chosen slot.
    for i, s in ipairs(ed.ring.sockets) do s.grow = i == ed.slot and LIT_GROW or 1 end
    ns.Ring.Layout(ed.ring, ed.set, ns.RADIUS, ns.ICON_SIZE, ed.slot)
    ns.Ring.LayoutChrome(ed.chrome, ns.RADIUS, ns.Ring.SocketSize(ns.ICON_SIZE))
    ns.Ring.PaintChrome(ed.chrome, ed.set)
    ed.pointAtSlot()
    ed.count:SetText(tostring(set.count))

    -- The centre: the slot's emote (a speaker above it when it makes a sound),
    -- then its number.
    local entry = ns.Emotes.Resolve(set.slots[ed.slot])
    local slot = string.format(L["Slot %d"], ed.slot)
    local voice = entry ~= nil and entry.voice == true
    ed.slotTitle:SetText(entry and entry.label or slot)
    ed.slotTitle:SetTextColor(ink(entry and "VALUE" or "LABEL"))
    ed.slotHint:SetText(entry and slot or L["pick from the list"])
    ed.slotTitle:SetWidth(ed.chrome.hub - 12)
    ed.slotHint:SetWidth(ed.chrome.hub - 16)
    ed.slotTitle:SetPoint("CENTER", ed.area, "CENTER", 0, voice and 2 or 8)
    ed.slotHint:SetPoint("CENTER", ed.area, "CENTER", 0, voice and -15 or -9)
    ed.speaker:SetShown(voice)
end

local function paintList()
    local list = currentList()
    ed.items = list
    local set = ns.GetSet(ed.set)
    local current = set and set.slots[ed.slot]
    local width = ed.scroll:GetWidth()
    for i, item in ipairs(list) do
        local r = ed.rows[i]
        if not r then
            r = CreateFrame("Button", nil, ed.child)
            r:SetHeight(ROW_H)
            -- The slot's own emote: an accent fill with a solid bar down its
            -- left edge.
            r.fill = r:CreateTexture(nil, "BACKGROUND", nil, -1)
            r.fill:SetAllPoints()
            r.mark = r:CreateTexture(nil, "ARTWORK")
            r.mark:SetPoint("TOPLEFT")
            r.mark:SetPoint("BOTTOMLEFT")
            r.mark:SetWidth(3)
            r.light = r:CreateTexture(nil, "BACKGROUND")
            r.light:SetAllPoints()
            r.light:SetColorTexture(1, 1, 1, 0.06)
            r.light:SetAlpha(0)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(18, 18)
            r.icon:SetPoint("LEFT", 6, 0)
            r.label = text(r, "body", "TEXT", "LEFT")
            r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
            r.cmd = text(r, "small", "LABEL", "RIGHT")
            r.cmd:SetPoint("RIGHT", -8, 0)
            r.cmd:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
            r.cmd:SetWordWrap(false)
            r:SetScript("OnEnter", function(self) API.Light(self.light, true) end)
            r:SetScript("OnLeave", function(self) API.Light(self.light, false) end)
            r:SetScript("OnClick", function(self)
                if not self.item then return end
                if IsShiftKeyDown() then
                    ns.Perform(self.item.entry)
                else
                    ns.SetSlot(ed.set, ed.slot, self.item.entry)
                end
            end)
            ed.rows[i] = r
        end
        r.item = item
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", ed.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
        r:SetWidth(max(50, width))
        r.icon:SetTexture(item.icon)
        r.icon:SetShown(item.icon ~= nil)
        r.label:ClearAllPoints()
        if item.icon then r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0) else r.label:SetPoint("LEFT", r, "LEFT", 8, 0) end
        r.label:SetText(item.label)
        local cmd = item.command or ""
        if item.voice then cmd = cmd .. "  " .. ns.Emotes.VoiceTag(12) end
        r.cmd:SetText(cmd)
        local chosen = item.entry == current
        r.fill:SetShown(chosen)
        r.mark:SetShown(chosen)
        if chosen then
            local ar, ag, ab = API.Accent()
            r.fill:SetColorTexture(ar, ag, ab, 0.22)
            r.mark:SetColorTexture(ar, ag, ab, 1)
            r.label:SetTextColor(ink("VALUE"))
            r.icon:SetVertexColor(ink("VALUE"))
            r.cmd:SetTextColor(ink("TEXT"))
        else
            r.label:SetTextColor(ink("TEXT"))
            r.icon:SetVertexColor(ink("TEXT"))
            r.cmd:SetTextColor(ink("LABEL"))
        end
        r:Show()
    end
    for i = #list + 1, #ed.rows do ed.rows[i]:Hide() end
    ed.child:SetSize(max(50, width), max(1, #list * ROW_H))
    -- An empty list says why: no custom emotes made yet (and where to make
    -- one), or no match.
    local none = ed.query == "" and ed.filter == "custom"
    ed.empty:SetShown(#list == 0)
    ed.emptyHelp:SetShown(#list == 0)
    ed.empty:SetText(none and L["No custom emotes yet"] or L["No emotes found"])
    ed.emptyHelp:SetText(none and L["Write your own in the Custom emotes tab at the top of this page. They'll show up here, ready to put on the wheel."]
        or L["Try another word, or write your own in the Custom emotes tab."])
    if ed.bar and ed.bar.Update then ed.bar.Update() end
end

-- Brings the slot's emote into view, in the middle of the list, when it's
-- scrolled out of it.
local function showChosen()
    local set = ns.GetSet(ed.set)
    local current = set and set.slots[ed.slot]
    if not current then return end
    for i, item in ipairs(ed.items or {}) do
        if item.entry == current then
            local view, at = ed.scroll:GetHeight(), ed.scroll:GetVerticalScroll()
            local top = (i - 1) * ROW_H
            if top < at or top + ROW_H > at + view then
                local most = max(0, #ed.items * ROW_H - view)
                ed.scroll:SetVerticalScroll(min(most, max(0, top - (view - ROW_H) / 2)))
                if ed.bar and ed.bar.Update then ed.bar.Update() end
            end
            return
        end
    end
end

local function paintChips()
    -- A search covers everything, so All is lit until the box is empty again.
    local on = ed.query ~= "" and "all" or ed.filter
    for key, chip in pairs(ed.chips) do chip.SetOn(key == on) end
end

local function update()
    if not ed.row or not ns.db then return end
    paintRing()
    paintChips()
    paintList()
end

local function socketScripts(s)
    s:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    s:RegisterForDrag("LeftButton")
    s:SetScript("OnClick", function(self, button)
        local set = ns.GetSet(ed.set)
        if button == "RightButton" then
            ns.SetSlot(ed.set, self.index, nil)
        elseif IsShiftKeyDown() then
            if set and set.slots[self.index] then ns.Perform(set.slots[self.index]) end
        else
            ed.slot = self.index
            update()
            showChosen()
        end
    end)
    s:SetScript("OnDragStart", function(self)
        ed.dragFrom = self.index
        self:SetAlpha(0.5)
    end)
    s:SetScript("OnDragStop", function(self)
        self:SetAlpha(1)
        local from = ed.dragFrom
        ed.dragFrom = nil
        if not from then return end
        for i, other in ipairs(ed.ring.sockets) do
            if other:IsShown() and other:IsMouseOver() and i ~= from then
                ns.SwapSlots(ed.set, from, i)
                if ed.slot == from then ed.slot = i end
                return
            end
        end
    end)
    s:SetScript("OnEnter", function(self)
        local entry = self.entry
        tooltip(self, entry and entry.label or string.format(L["Slot %d"], self.index), {
            L["Click: choose its emote from the list."],
            L["Drag: move it to another slot."],
            L["Right-click: clear.  Shift-click: try it."],
        })
    end)
    s:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function build(row)
    ed.row = row

    -- Slot count: Slots [-] 8 [+]
    local plus = API.Button(row, "+", 22)
    plus:SetSize(26, 22)
    plus:SetPoint("TOPLEFT", row, "TOPLEFT", PAD + RING_AREA - 26, -2)
    ed.count = text(row, "body", "VALUE", "CENTER")
    ed.count:SetWidth(26)
    ed.count:SetPoint("RIGHT", plus, "LEFT", -4, 0)
    local minus = API.Button(row, "-", 22)
    minus:SetSize(26, 22)
    minus:SetPoint("RIGHT", ed.count, "LEFT", -4, 0)
    local countLabel = text(row, "small", "LABEL", "RIGHT")
    countLabel:SetPoint("RIGHT", minus, "LEFT", -8, 0)
    countLabel:SetText(L["Slots"])
    plus:SetScript("OnClick", function()
        local set = ns.GetSet(ed.set)
        if set then ns.SetCount(ed.set, set.count + 1) end
    end)
    minus:SetScript("OnClick", function()
        local set = ns.GetSet(ed.set)
        if set then ns.SetCount(ed.set, set.count - 1) end
    end)

    -- Load: a preset fills this set. Previous, once there is one, puts back
    -- what the set held before the last load.
    local load = API.Button(row, L["Load"], 22)
    load:SetSize(72, 22)
    load:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -2)
    load:SetScript("OnClick", function(self)
        local keys, words, loaded, here = {}, {}, {}, nil
        if ns.HasPrevious(ed.set) then
            keys[1], words.previous = "previous", L["Previous"]
        end
        for _, p in ipairs(ns.PRESETS) do
            keys[#keys + 1] = p.id
            words[p.id] = L[p.label]
        end
        -- What the set already holds is ticked (a promised option) and dimmed
        -- so it can't be picked (hints: Daylight UI's own, not promised; if it
        -- goes, the row only looks like the rest, and picking it does nothing).
        for _, key in ipairs(keys) do
            if ns.IsPresetLoaded(ed.set, key) then
                loaded[key] = true
                here = here or key
            end
        end
        API.Menu(self, keys, words, here, function(key)
            if not ns.LoadPreset(ed.set, key) then return end
            ed.slot = 1
            update()
            showChosen()
        end, 120, { hints = loaded })
    end)
    load:HookScript("OnEnter", function(self)
        tooltip(self, L["Load"], {
            L["Fills this wheel with 8 emotes in one go: Default, Social, Party or Fun."],
            L["Previous puts back what it held before."],
            L["Your custom emotes stay in the list."],
        })
    end)
    load:HookScript("OnLeave", function() GameTooltip:Hide() end)

    -- The ring of slots, laid out like the wheel.
    local area = CreateFrame("Frame", nil, row)
    area:SetSize(RING_AREA, RING_AREA)
    area:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -36)
    ed.ring = ns.Ring.New(area, "Button")
    ed.ring:SetAllPoints(area)
    for _, s in ipairs(ed.ring.sockets) do socketScripts(s) end
    ed.area = area
    ed.chrome = ns.Ring.NewChrome(area)
    ed.slotTitle = text(area, "head", "VALUE", "CENTER")
    ed.slotTitle:SetWordWrap(false)
    ed.slotHint = text(area, "small", "LABEL", "CENTER")
    ed.slotHint:SetWordWrap(false)
    ed.speaker = area:CreateTexture(nil, "OVERLAY")
    ed.speaker:SetSize(16, 16)
    ed.speaker:SetPoint("CENTER", area, "CENTER", 0, 21)
    ns.Emotes.SetSpeaker(ed.speaker)

    -- The pointer swings to the chosen slot, then its updates stop.
    local function swing(self, elapsed)
        local set = ns.GetSet(ed.set)
        local _, _, angle = ns.Ring.Spot(ed.slot, set and set.count or 8, ns.RADIUS)
        if ns.Ring.StepPointer(ed.chrome, angle, min(elapsed, 0.05), API.MotionOn()) then
            self:SetScript("OnUpdate", nil)
        end
    end
    ed.pointAtSlot = function() area:SetScript("OnUpdate", swing) end

    -- The picker: search, filters and the list.
    local right = CreateFrame("Frame", nil, row)
    right:SetPoint("TOPLEFT", row, "TOPLEFT", PAD + RING_AREA + 24, -2)
    right:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -PAD, 24)
    ed.search = API.Input(right, { search = true, hint = L["Search emotes"], onChange = function(t)
        local q = (t or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        if q == ed.query then return end
        ed.query = q
        if not ed.scroll then return end
        ed.scroll:SetVerticalScroll(0)
        paintChips()
        paintList()
    end })
    ed.search:SetPoint("TOPLEFT", right, "TOPLEFT", 0, 0)
    ed.search:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, 0)

    ed.chips = {}
    local prevChip
    for _, f in ipairs({ { "common", L["Common"] }, { "party", L["Party"] }, { "fun", L["Fun"] },
                             { "all", L["All"] }, { "custom", L["Custom"] } }) do
        local chip = API.Chip(right, f[2])
        if chip.FitWidth then chip.FitWidth() end
        if prevChip then chip:SetPoint("LEFT", prevChip, "RIGHT", 6, 0)
        else chip:SetPoint("TOPLEFT", ed.search, "BOTTOMLEFT", 0, -8) end
        chip:SetScript("OnClick", function()
            -- Picking a list ends a search.
            ed.filter = f[1]
            ed.query = ""
            ed.search:SetText("")
            ed.search:ClearFocus()
            ed.scroll:SetVerticalScroll(0)
            paintChips()
            paintList()
        end)
        ed.chips[f[1]] = chip
        prevChip = chip
    end

    ed.scroll = CreateFrame("ScrollFrame", nil, right)
    ed.scroll:SetPoint("TOPLEFT", ed.chips.common, "BOTTOMLEFT", 0, -8)
    ed.scroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -8, 0)
    ed.child = CreateFrame("Frame", nil, ed.scroll)
    ed.child:SetSize(100, 100)
    ed.scroll:SetScrollChild(ed.child)
    ed.scroll:SetScript("OnSizeChanged", function() paintList() end)
    ed.bar = API.Scroll(ed.scroll)
    ed.rows = {}
    -- Held to the list's width at both sides, so it wraps instead of running
    -- over the wheel.
    ed.empty = text(right, "head", "TEXT", "CENTER")
    ed.empty:SetPoint("TOPLEFT", ed.scroll, "TOPLEFT", 16, -56)
    ed.empty:SetPoint("TOPRIGHT", ed.scroll, "TOPRIGHT", -16, -56)
    ed.empty:SetWordWrap(true)
    ed.emptyHelp = text(right, "body", "LABEL", "CENTER")
    ed.emptyHelp:SetPoint("TOPLEFT", ed.empty, "BOTTOMLEFT", 0, -8)
    ed.emptyHelp:SetPoint("TOPRIGHT", ed.empty, "BOTTOMRIGHT", 0, -8)
    ed.emptyHelp:SetWordWrap(true)
    ed.emptyHelp:SetSpacing(3)

    -- Under the list, flush with its right edge.
    local hint = text(row, "small", "LABEL", "RIGHT")
    hint:SetPoint("TOPLEFT", right, "BOTTOMLEFT", 0, -6)
    hint:SetPoint("TOPRIGHT", right, "BOTTOMRIGHT", 0, -6)
    hint:SetWordWrap(false)
    hint:SetText(L["Shift-click an emote from the list above to try it."])

    ns.OnChanged(function() if row:IsVisible() then update() end end)
    update()
end

return { build = build, update = update, height = function() return SETS_HEIGHT end }
end

local setEditors = {}
function Editor.SetRow(setId)
    setEditors[setId] = setEditors[setId] or newSetEditor(setId)
    return setEditors[setId]
end

-- ---------------------------------------------------------------------
-- Custom emotes: a list and a form
-- ---------------------------------------------------------------------

local cu = { editing = nil, icon = nil }
local CU_ROW = 28
local ICON_CELL = 30

local function iconColumns(width)
    return max(6, floor((max(width, 300)) / ICON_CELL))
end

local function customHeight()
    local list = ns.db and ns.Emotes.CustomList() or {}
    local width = (cu.row and cu.row:GetWidth() or 600) - 2 * PAD
    local cols = iconColumns(width)
    local iconRows = max(1, math.ceil(#ns.Emotes.IconChoices() / cols))
    local listH = max(1, #list) * CU_ROW
    return listH + 12 + 30 + 34 + 34 + 18 + iconRows * ICON_CELL + 44
end

local function fillForm(id)
    cu.editing = id
    local c = id and ns.db.custom[id]
    cu.name:SetText(c and c.label or "")
    cu.text:SetText(c and c.text or "")
    cu.icon = c and c.icon or nil
    buttonText(cu.save, id and L["Save"] or L["Add emote"])
    cu.cancel:SetShown(id ~= nil)
    Editor.UpdateCustom()
end

local function paintIcons()
    local width = cu.row:GetWidth() - 2 * PAD
    if width <= 0 then width = 600 end
    local cols = iconColumns(width)
    local choices = ns.Emotes.IconChoices()
    cu.noIcons:SetShown(#choices == 0)
    for i, key in ipairs(choices) do
        local b = cu.icons[i]
        if not b then
            b = CreateFrame("Button", nil, cu.iconArea)
            b:SetSize(ICON_CELL - 4, ICON_CELL - 4)
            b.bg = b:CreateTexture(nil, "BACKGROUND")
            b.bg:SetAllPoints()
            b.bg:SetColorTexture(1, 1, 1, 0.05)
            b.tex = b:CreateTexture(nil, "ARTWORK")
            b.tex:SetPoint("CENTER")
            b.tex:SetSize(ICON_CELL - 10, ICON_CELL - 10)
            b:SetScript("OnClick", function(self)
                -- Click again for none
                cu.icon = (cu.icon ~= self.key) and self.key or nil
                paintIcons()
            end)
            cu.icons[i] = b
        end
        b.key = key
        b.tex:SetTexture(ns.Emotes.IconFile(key))
        local col, rowN = (i - 1) % cols, floor((i - 1) / cols)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", cu.iconArea, "TOPLEFT", col * ICON_CELL, -rowN * ICON_CELL)
        if key == cu.icon then
            local ar, ag, ab = API.Accent()
            b.tex:SetVertexColor(ar, ag, ab)
            b.bg:SetColorTexture(ar, ag, ab, 0.18)
        else
            b.tex:SetVertexColor(ink("LABEL"))
            b.bg:SetColorTexture(1, 1, 1, 0.05)
        end
        b:Show()
    end
    for i = #choices + 1, #cu.icons do cu.icons[i]:Hide() end
    cu.iconArea:SetHeight(max(1, math.ceil(#choices / cols)) * ICON_CELL)
end

function Editor.UpdateCustom()
    if not cu.row or not ns.db then return end
    local list = ns.Emotes.CustomList()
    for i, item in ipairs(list) do
        local r = cu.rows[i]
        if not r then
            r = CreateFrame("Frame", nil, cu.row)
            r:SetHeight(CU_ROW)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(18, 18)
            r.icon:SetPoint("LEFT", 4, 0)
            r.label = text(r, "body", "VALUE", "LEFT")
            r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
            r.label:SetWidth(140)
            r.label:SetWordWrap(false)
            r.del = API.Link(r)
            r.del:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            r.del.SetLabel(L["Delete"])
            r.edit = API.Link(r)
            r.edit:SetPoint("RIGHT", r.del, "LEFT", -12, 0)
            r.edit.SetLabel(L["Edit"])
            r.say = text(r, "small", "LABEL", "LEFT")
            r.say:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
            r.say:SetPoint("RIGHT", r.edit, "LEFT", -12, 0)
            r.say:SetWordWrap(false)
            r.edit:SetScript("OnClick", function(self) fillForm(self:GetParent().id) end)
            r.del:SetScript("OnClick", function(self)
                local id = self:GetParent().id
                if cu.editing == id then fillForm(nil) end
                ns.RemoveCustom(id)
                relayout()
            end)
            cu.rows[i] = r
        end
        r.id = item.id
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", cu.row, "TOPLEFT", PAD, -(i - 1) * CU_ROW)
        r:SetPoint("TOPRIGHT", cu.row, "TOPRIGHT", -PAD, -(i - 1) * CU_ROW)
        r.icon:SetTexture(item.icon)
        r.icon:SetShown(item.icon ~= nil)
        r.icon:SetVertexColor(ink("TEXT"))
        r.label:SetText(item.label)
        r.say:SetText(item.command)
        r:Show()
    end
    for i = #list + 1, #cu.rows do cu.rows[i]:Hide() end
    cu.none:SetShown(#list == 0)

    cu.form:ClearAllPoints()
    cu.form:SetPoint("TOPLEFT", cu.row, "TOPLEFT", PAD, -(max(1, #list) * CU_ROW + 12))
    cu.form:SetPoint("BOTTOMRIGHT", cu.row, "BOTTOMRIGHT", -PAD, 0)
    paintIcons()
end

function Editor.BuildCustom(row)
    cu.row = row
    cu.rows, cu.icons = {}, {}
    cu.none = text(row, "body", "LABEL", "LEFT")
    cu.none:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -6)
    cu.none:SetText(L["Write your own: \"waves goodbye to %t\" sends that as an emote, %t being your target."])

    local form = CreateFrame("Frame", nil, row)
    cu.form = form
    local title = text(form, "body", "TEXT", "LEFT")
    title:SetPoint("TOPLEFT", form, "TOPLEFT", 0, -6)
    title:SetText(L["New custom emote"])

    cu.name = API.Input(form, { hint = L["Name (shown on the wheel)"] })
    cu.name:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    cu.name:SetWidth(200)
    cu.text = API.Input(form, { hint = L["What it says, e.g. waves goodbye to %t"], maxLetters = 240 })
    cu.text:SetPoint("LEFT", cu.name, "RIGHT", 10, 0)
    cu.text:SetPoint("RIGHT", form, "RIGHT", -10, 0)

    local iconLabel = text(form, "small", "LABEL", "LEFT")
    iconLabel:SetPoint("TOPLEFT", cu.name, "BOTTOMLEFT", 0, -12)
    iconLabel:SetText(L["Picture (optional)"])
    cu.iconArea = CreateFrame("Frame", nil, form)
    cu.iconArea:SetPoint("TOPLEFT", iconLabel, "BOTTOMLEFT", 0, -6)
    cu.iconArea:SetPoint("RIGHT", form, "RIGHT", 0, 0)
    cu.iconArea:SetHeight(ICON_CELL)
    cu.noIcons = text(cu.iconArea, "small", "OFF", "LEFT")
    cu.noIcons:SetPoint("LEFT", cu.iconArea, "LEFT", 0, 0)
    cu.noIcons:SetText(L["No pictures yet: add them to Media/Emotes (see Icons.lua there). The name shows meanwhile."])

    cu.save = API.Button(form, L["Add emote"], 24)
    cu.save:SetSize(120, 24)
    cu.save:SetPoint("TOPLEFT", cu.iconArea, "BOTTOMLEFT", 0, -10)
    cu.save:SetScript("OnClick", function()
        local name = (cu.name:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local say = (cu.text:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if name == "" or say == "" then
            ns.Print(L["A custom emote needs a name and what it says."])
            return
        end
        if cu.editing then
            ns.UpdateCustom(cu.editing, name, say, cu.icon)
        else
            ns.AddCustom(name, say, cu.icon)
        end
        cu.name:ClearFocus()
        cu.text:ClearFocus()
        fillForm(nil)
        relayout()
    end)
    cu.cancel = API.Button(form, L["Cancel"], 24)
    cu.cancel:SetSize(90, 24)
    cu.cancel:SetPoint("LEFT", cu.save, "RIGHT", 8, 0)
    cu.cancel:SetScript("OnClick", function() fillForm(nil) end)
    cu.cancel:Hide()

    -- Hooked, not set: the row belongs to Daylight UI's page and may have its
    -- own handler.
    row:HookScript("OnSizeChanged", function() if cu.row:IsVisible() then paintIcons() end end)
    ns.OnChanged(function() if row:IsVisible() then Editor.UpdateCustom() end end)
    Editor.UpdateCustom()
end

function Editor.CustomHeight() return customHeight() end
