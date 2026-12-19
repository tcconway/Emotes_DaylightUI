-- The emote wheel, and the ring drawing it shares with the settings (sample and
-- editor).
--
-- Press the key: the wheel opens and stays. Aim at a socket (anywhere in its
-- slice of the ring counts) and left-click to perform it. Hold the Secondary
-- Emotes key (Shift by default) to show the Secondary Emotes (set B); let go
-- for the Emotes (set A). Right-click on the wheel or Esc closes. Clicks
-- outside the wheel go to the game (target someone while it's open). In "Hold &
-- release" mode the key-up performs the aimed emote, or cancels. Opened with a
-- controller (state.pad, see Pad.lua) it's always Hold & release, aimed with
-- the right stick.
local _, ns = ...
if ns.off then return end
local L, API = ns.L, ns.API

local TAU = math.pi * 2
local HALF_PI = math.pi / 2
local sqrt, atan2, floor, min, max = math.sqrt, math.atan2, math.floor, math.min, math.max
local cos, sin = math.cos, math.sin

local function ink(name)
    local c = API.Colors()[name] or { 1, 1, 1 }
    return c[1], c[2], c[3]
end

local function card(name)
    local c = API.CardColors()[name] or { 0.1, 0.1, 0.1, 0.9 }
    return c[1], c[2], c[3], c[4] or 1
end

local function motion() return API.MotionOn() end

-- An angle in (-pi, pi], for springs that take the short way round.
local function wrap(a)
    a = (a + math.pi) % TAU
    if a < 0 then a = a + TAU end
    return a - math.pi
end

local function easeOutBack(t)
    local c1 = 1.4
    local c3 = c1 + 1
    t = t - 1
    return 1 + c3 * t * t * t + c1 * t * t
end

-- ---------------------------------------------------------------------
-- Ring: sockets on a circle. Shared by the wheel, the options sample and the
-- editor.
-- ---------------------------------------------------------------------

local Ring = {}
ns.Ring = Ring

Ring.SOCKET_RATIO = 1.55     -- socket size per icon size

function Ring.SocketSize(iconSize) return floor(iconSize * Ring.SOCKET_RATIO + 0.5) end

-- Slot i's spot: slot 1 at the top, then clockwise.
function Ring.Spot(i, n, radius)
    local a = HALF_PI - (i - 1) * TAU / n
    return cos(a) * radius, sin(a) * radius, a
end

-- Which slot a direction falls in: dx, dy from the center (y up).
function Ring.SlotAt(dx, dy, n)
    local t = (HALF_PI - atan2(dy, dx)) % TAU
    local step = TAU / n
    return floor((t + step / 2) / step) % n + 1
end

-- Daylight UI's pictures for a socket: a ring at rest, its lit (bevelled) ring
-- when aimed at.
local RING_REST, RING_LIT = "socket-ring-thin.png", "socket-ring-thin-lit.png"
-- The hub keeps the heavier ring.
local HUB_RING = "socket-ring-normal-lit.png"
-- Those rings fill only the middle of their picture (pixels 50-205 of 256).
-- Cropped to it, a ring drawn at a disc's size sits on the disc's edge instead
-- of floating inside it.
local RING_CROP_LO, RING_CROP_HI = 49 / 256, 207 / 256
local function cropRing(tex) tex:SetTexCoord(RING_CROP_LO, RING_CROP_HI, RING_CROP_LO, RING_CROP_HI) end
-- The middle of the thin cursor ring's line lies 0.824 of the way out from its
-- centre: sized by it, the line runs right under the pointer.
local TRACK_FILL = 0.824

-- The hover trace, after Daylight UI's buttons: two accent lines grow round the
-- socket's ring from its top-left, one each way, a bright gleam riding each
-- head, and meet at its bottom-right. They draw back, quicker, when the aim
-- moves on (on in SLOW, back in NORMAL). Own code, made for a circle.
local Trace = {}
local TRACE_SEGS = 36  -- pieces round the whole circle (half on each line)
local TRACE_START = math.pi * 0.75       -- top-left
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GLEAM = { 1, 0.95, 0.85 }

-- An aimed socket's color: the accent, or the Secondary Emotes' color on their
-- ring (Ring.Layout notes the set on the ring that holds the sockets).
local function socketTint(s)
    local ring = s:GetParent()
    if ring and ring.setId == "B" then return ns.SetColor("B") end
    return API.Accent()
end

local function traceDraw(t)
    local s = t.socket
    local w = s:GetWidth()
    -- On the thin ring: it fills 6 of the cropped picture's 158 pixels, 1.5 in
    -- from the edge.
    local thick = max(1.5, w * 6 / 158)
    local r = w / 2 - w * 1.5 / 158 - thick / 2
    local p = t.p
    local half = TRACE_SEGS / 2
    local step = math.pi / half
    local ar, ag, ab = socketTint(s)
    for side = 1, 2 do
        -- 1: clockwise over the top; 2: the other way round
        local dir = side == 1 and -1 or 1
        for k = 1, half do
            local seg = t.segs[(side - 1) * half + k]
            local f = min(1, max(0, p * half - (k - 1)))
            if f <= 0 then
                seg:Hide()
            else
                local a = TRACE_START + dir * step * ((k - 1) + f / 2)
                seg:ClearAllPoints()
                seg:SetPoint("CENTER", t, "CENTER", cos(a) * r, sin(a) * r)
                seg:SetSize(step * r * f + 0.8, thick)
                seg:SetRotation(a + HALF_PI)
                seg:SetVertexColor(ar, ag, ab, 1)
                seg:Show()
            end
        end
        local g = t.gleams[side]
        local a = TRACE_START + dir * math.pi * p
        g:ClearAllPoints()
        g:SetPoint("CENTER", t, "CENTER", cos(a) * r, sin(a) * r)
        local size = max(10, thick * 4.5)
        g:SetSize(size, size)
        -- Bright while the lines run; gone as they meet, and with motion off.
        g:SetAlpha(t.animate and p > 0 and 0.9 * min(1, (1 - p) * 5) or 0)
    end
end

local function traceUpdate(t, elapsed)
    local goal = t.on and 1 or 0
    if t.q ~= goal then
        local dur = t.on and API.Speed.SLOW or API.Speed.NORMAL
        t.q = t.on and min(1, t.q + elapsed / dur) or max(0, t.q - elapsed / dur)
    end
    t.p = 1 - (1 - t.q) * (1 - t.q)          -- eases out
    traceDraw(t)  -- every frame: the socket grows and pops under it
    if t.q == 0 and not t.on then t:Hide() end
end

function Trace.For(s)
    if s.trace then return s.trace end
    local t = CreateFrame("Frame", nil, s)
    t:SetAllPoints(s)
    t:SetFrameLevel(s:GetFrameLevel() + 2)
    t.socket, t.segs, t.gleams = s, {}, {}
    for i = 1, TRACE_SEGS do
        local seg = t:CreateTexture(nil, "OVERLAY", nil, 6)
        seg:SetTexture(WHITE)
        seg:Hide()
        t.segs[i] = seg
    end
    for i = 1, 2 do
        local g = t:CreateTexture(nil, "OVERLAY", nil, 7)
        g:SetTexture(API.Media("glow.png"))
        g:SetBlendMode("ADD")
        g:SetVertexColor(GLEAM[1], GLEAM[2], GLEAM[3])
        g:SetAlpha(0)
        t.gleams[i] = g
    end
    t.q, t.p, t.on = 0, 0, false
    t:Hide()
    t:SetScript("OnUpdate", traceUpdate)
    s.trace = t
    return t
end

-- Traces the socket on or draws it back. instant: jump there (a fresh layout,
-- motion off).
function Trace.Set(s, on, instant)
    if not on and not s.trace then return end
    local t = Trace.For(s)
    t.on = on and true or false
    t.animate = API.MotionOn() and not instant
    if not t.animate then
        t.q = t.on and 1 or 0
        t.p = t.q
        if t.on then t:Show(); traceDraw(t) else t:Hide() end
        return
    end
    t:Show()
end


-- A socket: shadow, disc, ring, icon (or its name) and a speaker badge for
-- emotes with a spoken line. kind = "Frame" or "Button".
function Ring.NewSocket(parent, kind)
    local s = CreateFrame(kind or "Frame", nil, parent)
    -- A soft shadow just under it, so it sits on the screen rather than
    -- floating.
    s.shadow = s:CreateTexture(nil, "BACKGROUND", nil, -2)
    s.shadow:SetTexture(API.Media("shape-circle-shadow.png"))
    s.shadow:SetVertexColor(0, 0, 0, 0.55)
    s.disc = s:CreateTexture(nil, "BORDER")
    s.disc:SetTexture(API.Media("socket-disc.png"))
    s.disc:SetAllPoints()
    s.ring = s:CreateTexture(nil, "ARTWORK")
    s.ring:SetTexture(API.Media(RING_REST))
    s.ring:SetAllPoints()
    cropRing(s.ring)
    s.icon = s:CreateTexture(nil, "OVERLAY")
    s.icon:SetPoint("CENTER")
    s.word = API.Text(s, "tiny", "CENTER") -- the name, until a picture is added
    s.word:SetPoint("CENTER")
    s.word:SetWordWrap(true)
    s.word:SetNonSpaceWrap(false)
    s.plus = s:CreateFontString(nil, "OVERLAY")
    s.plus:SetFont(API.Font(), 16, "")
    s.plus:SetPoint("CENTER", 0, 1)
    s.plus:SetText("+")
    -- The speaker badge, on the rim at the top right.
    s.badge = CreateFrame("Frame", nil, s)
    s.badge:SetFrameLevel(s:GetFrameLevel() + 3)
    s.badge.disc = s.badge:CreateTexture(nil, "BACKGROUND")
    s.badge.disc:SetTexture(API.Media("socket-disc.png"))
    s.badge.disc:SetAllPoints()
    s.badge.ring = s.badge:CreateTexture(nil, "BORDER")
    s.badge.ring:SetTexture(API.Media("socket-ring-thin.png"))
    s.badge.ring:SetAllPoints()
    cropRing(s.badge.ring)
    s.badge.icon = s.badge:CreateTexture(nil, "ARTWORK")
    ns.Emotes.SetSpeaker(s.badge.icon)     -- in its own colors, never tinted
    s.badge.icon:SetPoint("CENTER")
    s.badge:Hide()
    s.size, s.iconSize, s.grow = 40, 26, 1
    return s
end

-- Draws a socket at its current grow factor (sizes, never SetScale, so the spot
-- stays put). pop scales the drawing a little more while it pops in.
function Ring.SizeSocket(s, size, iconSize, grow, pop)
    s.size, s.iconSize, s.grow = size or s.size, iconSize or s.iconSize, grow or s.grow
    local g = s.grow * (pop or 1)
    local w = s.size * g
    s:SetSize(w, w)
    s.icon:SetSize(s.iconSize * g, s.iconSize * g)
    s.shadow:ClearAllPoints()
    s.shadow:SetPoint("CENTER", s, "CENTER", 0, -max(1, w * 0.04))
    s.shadow:SetSize(w * 1.22, w * 1.22)
    s.word:SetWidth(max(10, w - 8))
    local b = max(12, floor(s.size * 0.34 + 0.5)) * g
    s.badge:SetSize(b, b)
    s.badge.icon:SetSize(b * 0.62, b * 0.62)
    s.badge:ClearAllPoints()
    s.badge:SetPoint("CENTER", s, "CENTER", w * 0.36, w * 0.36)
end

-- entry: a resolved emote or nil (an empty slot). lit: aimed at.
-- instant: a fresh layout, so the trace jumps rather than drawing on or back.
function Ring.PaintSocket(s, entry, lit, dim, instant)
    s.entry = entry
    lit = lit and entry ~= nil
    local r, g, b, a = card("window")
    s.disc:SetVertexColor(r, g, b, min(1, (a or 1) + 0.05))
    if entry and entry.icon and ns.Get("showIcons") then
        s.icon:SetTexture(entry.icon)
        s.icon:Show()
        s.word:Hide()
        s.plus:Hide()
    elseif entry then
        s.icon:Hide()
        s.word:SetText(entry.short or entry.label)
        s.word:Show()
        s.plus:Hide()
    else
        s.icon:Hide()
        s.word:Hide()
        s.plus:SetShown(not dim)
    end
    s.shadow:SetShown(entry ~= nil)
    s.ring:SetTexture(API.Media(lit and RING_LIT or RING_REST))
    cropRing(s.ring)

    -- Aimed at, a socket lights in its set's color, as do the hub's rim and the
    -- pointer.
    local ar, ag, ab = socketTint(s)
    Trace.Set(s, lit, instant)

    local br, bg, bb = card("window")
    s.badge.disc:SetVertexColor(br, bg, bb, 1)
    s.badge:SetShown(entry ~= nil and entry.voice == true)
    if lit then
        -- The ring stays dim; the trace draws the color over it.
        local lr, lg, lb = ink("LABEL")
        s.ring:SetVertexColor(lr, lg, lb, 0.2)
        s.icon:SetVertexColor(ar, ag, ab, 1)
        s.word:SetTextColor(ar, ag, ab, 1)
        s.badge.ring:SetVertexColor(ar, ag, ab, 1)
    else
        local lr, lg, lb = ink("LABEL")
        -- Dim at rest, like the edge of Daylight UI's buttons; the trace lights
        -- it on hover.
        s.ring:SetVertexColor(lr, lg, lb, entry and 0.2 or 0.12)
        local tr, tg, tb = ink("TEXT")
        s.icon:SetVertexColor(tr, tg, tb, 1)
        s.word:SetTextColor(tr, tg, tb, 1)
        s.plus:SetTextColor(lr, lg, lb, 0.6)
        s.badge.ring:SetVertexColor(lr, lg, lb, 0.2)
    end
end

-- A ring frame holding up to MAX_SLOTS sockets.
function Ring.New(parent, kind)
    local ring = CreateFrame("Frame", nil, parent)
    ring.sockets = {}
    for i = 1, ns.MAX_SLOTS do
        ring.sockets[i] = Ring.NewSocket(ring, kind)
        ring.sockets[i].index = i
    end
    return ring
end

-- Lays the set's sockets out. Returns n.
function Ring.Layout(ring, setId, radius, iconSize, lit)
    local set = ns.GetSet(setId)
    local n = set and set.count or 8
    local size = Ring.SocketSize(iconSize)
    ring.n, ring.radius, ring.socketSize, ring.iconSize, ring.setId = n, radius, size, iconSize, setId
    for i, s in ipairs(ring.sockets) do
        if i <= n then
            local x, y = Ring.Spot(i, n, radius)
            s:ClearAllPoints()
            s:SetPoint("CENTER", ring, "CENTER", x, y)
            Ring.SizeSocket(s, size, iconSize, s.grow or 1)
            Ring.PaintSocket(s, ns.Emotes.Resolve(set and set.slots[i]), lit == i, nil, true)
            s:Show()
        else
            s:Hide()
        end
    end
    return n
end

-- What sits round the sockets: a faint disc behind them all, the centre circle
-- (hub), and the pointer on its track. The wheel and the settings' two wheels
-- share it, so they look the same.
function Ring.NewChrome(frame)
    local c = { frame = frame, angle = HALF_PI, vel = 0, alpha = 0, orbit = 60, hub = 120 }
    local function tex(file, layer, sub, y)
        local t = frame:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(API.Media(file))
        t:SetPoint("CENTER", frame, "CENTER", 0, y or 0)
        return t
    end
    -- Soft at its edge
    c.backing = tex("shape-circle-shadow.png", "BACKGROUND", -8)
    c.track = tex("cursor-ring-thin.png", "BACKGROUND", 1)
    c.shadow = tex("shape-circle-shadow.png", "BACKGROUND", 2, -3)
    c.disc = tex("socket-disc.png", "BACKGROUND", 3)
    c.rim = tex(HUB_RING, "BORDER", 0)
    cropRing(c.rim)
    c.glow = tex("glow.png", "ARTWORK", 0)  -- the pointer's light...
    c.glow:SetBlendMode("ADD")
    c.dot = tex("socket-disc.png", "ARTWORK", 1)  -- ...and its core
    Ring.HidePointer(c)
    return c
end

function Ring.LayoutChrome(c, radius, size)
    local inner = max(24, radius - size * 0.5 - 8)
    local hub = max(min(56, inner * 1.5), (inner - 16) * 2)
    local dotSize = max(8, size * 0.22)
    c.hub = hub
    c.glow:SetSize(size * 1.15, size * 1.15)
    c.dot:SetSize(dotSize, dotSize)
    -- The pointer travels just outside the hub, clear of the sockets even when
    -- one grows.
    c.orbit = hub / 2 + dotSize / 2 + 3
    c.track:SetSize(c.orbit * 2 / TRACK_FILL, c.orbit * 2 / TRACK_FILL)
    c.disc:SetSize(hub, hub)
    c.rim:SetSize(hub, hub)
    c.shadow:SetSize(hub * 1.2, hub * 1.2)
    local back = 2 * (radius + size * 0.5 + 16)
    c.backing:SetSize(back, back)
end

function Ring.PaintChrome(c, setId)
    local ar, ag, ab = API.Accent()
    -- The pointer takes the set's color: the accent, or the Secondary Emotes'.
    local pr, pg, pb = ar, ag, ab
    if setId == "B" then pr, pg, pb = ns.SetColor("B") end
    c.glow:SetVertexColor(pr, pg, pb)
    c.dot:SetVertexColor(pr, pg, pb)
    local lr, lg, lb = ink("LABEL")
    c.track:SetVertexColor(lr, lg, lb, 0.16)
    local r, g, b, a = card("window")
    c.disc:SetVertexColor(r, g, b, a)
    c.backing:SetVertexColor(r, g, b, a * 0.45)
    c.shadow:SetVertexColor(0, 0, 0, 0.6)
    -- The hub's rim wears the same color, a little dimmer for the Emotes.
    if setId == "B" then
        local cr, cg, cb = ns.SetColor("B")
        c.rim:SetVertexColor(cr, cg, cb, 1)
    else
        c.rim:SetVertexColor(ar, ag, ab, 0.7)
    end
end

function Ring.HidePointer(c)
    c.alpha, c.vel = 0, 0
    c.glow:SetAlpha(0)
    c.dot:SetAlpha(0)
end

-- Springs the pointer toward angle (nil: it fades out). strength: how bright.
-- Returns true once it has come to rest.
function Ring.StepPointer(c, angle, dt, animate, strength)
    local alphaTo = angle and 1 or 0
    local diff = 0
    if angle then
        if animate then
            diff = wrap(angle - c.angle)
            c.vel = c.vel + (diff * 170 - c.vel * 20) * dt
            c.angle = wrap(c.angle + c.vel * dt)
        else
            c.angle, c.vel = angle, 0
        end
    end
    c.alpha = animate and (c.alpha + (alphaTo - c.alpha) * min(1, dt * 10)) or alphaTo
    local px, py = cos(c.angle) * c.orbit, sin(c.angle) * c.orbit
    c.glow:ClearAllPoints()
    c.glow:SetPoint("CENTER", c.frame, "CENTER", px, py)
    c.dot:ClearAllPoints()
    c.dot:SetPoint("CENTER", c.frame, "CENTER", px, py)
    local a = c.alpha * (strength or 1)
    c.glow:SetAlpha(a * 0.8)
    c.dot:SetAlpha(a)
    return math.abs(diff) < 0.002 and math.abs(c.vel) < 0.01 and math.abs(alphaTo - c.alpha) < 0.01
end

-- ---------------------------------------------------------------------
-- The wheel
-- ---------------------------------------------------------------------

local Wheel = {}
ns.Wheel = Wheel

local TAP_TIME = 0.25
local OUTER_MARGIN = 30

local state = {
    open = false, mode = "press", set = "A", selected = nil,
    openedAt = 0, closedAt = 0, originX = nil, originY = nil, spaceHeld = false, preview = false,
    -- inHub: the mouse is over the centre. leftHub: it has been off it since
    -- the wheel opened. cancel: the centre reads "Cancel" (back over it after
    -- leaving).
    inHub = false, leftHub = false, cancel = false,
    -- noTarget: the no-target key is held. noTargetWait: it's down only as part
    -- of the wheel's own key (Alt-]), so it doesn't count until it has been let
    -- go once.
    noTarget = false, noTargetWait = false,
    -- drag: the left button is down on the centre: { x, y = the mouse then, cx,
    -- cy = the wheel's middle then, moved = it's a drag, no longer a click }.
    drag = nil,
    -- pad: opened with the controller's button. padHeld: that button has been
    -- seen down, so seeing it up means it was let go.
    pad = false, padHeld = false,
}

local function resetHub()
    state.inHub, state.leftHub, state.cancel, state.drag = false, false, false, nil
end
Wheel.state = state

local view, catcher, keys, anchor
local rings = {}
-- The centre circle, the pointer and the rest round the sockets
-- (Ring.NewChrome), and the hub's words.
local chrome, nameText, subText, hubSpeaker, hubClose
-- Closing by itself: when the mouse last moved, and where it was.
local idleSince, idleX, idleY = 0, 0, 0

local function setPropagate(frame, on)
    if InCombatLockdown() then return end
    pcall(frame.SetPropagateKeyboardInput, frame, on)
end

local function geometry()
    local radius = ns.RADIUS
    local iconSize = ns.ICON_SIZE
    local size = Ring.SocketSize(iconSize)
    local extent = 2 * (radius + size * 0.75) + 8
    return radius, iconSize, size, extent
end

local function currentRing() return rings[state.set] end

-- How far out from the middle the wheel takes clicks (and, in press mode,
-- aims): just past the sockets. Beyond it clicks go to the game.
local function reach()
    local radius, _, size = geometry()
    return radius + size * 0.5 + 12
end

local function setCenter()
    if not nameText then return end
    local ring = currentRing()
    local s = state.selected and ring and ring.sockets[state.selected]
    local entry = s and s.entry
    local sub = false
    -- "Secondary Emotes" is wider than the centre: a set's name may take two
    -- lines, an emote's never.
    nameText:SetWordWrap(entry == nil)
    if entry then
        nameText:SetText(entry.label)
        nameText:SetTextColor(ink("VALUE"))
        -- Under the name: only your target, when there is one (never the
        -- /command).
        if UnitExists("target") and state.noTarget then
            sub = true
            subText:SetText(L["No target"])
            subText:SetTextColor(ink("LABEL"))
        elseif UnitExists("target") then
            sub = true
            -- Plain SetText takes the name even when the game keeps it secret.
            -- The target is the one word here that matters at a glance: it gets
            -- the accent.
            local name = UnitName("target")
            subText:SetText(name)
            subText:SetTextColor(API.Accent())
        else
            subText:SetText("")
        end
    else
        -- "Cancel" over the centre, else just the set's name.
        if state.cancel then
            nameText:SetText(L["Cancel"])
            nameText:SetTextColor(ink("BAD"))
        else
            nameText:SetText(state.set == "A" and L["Emotes"] or L["Secondary Emotes"])
            nameText:SetTextColor(ink("LABEL"))
        end
        subText:SetText("")
    end
    -- Stacked in the middle: the speaker (an emote you can hear), the name, the
    -- target.
    local speaker = entry ~= nil and entry.voice == true
    -- Cancel looks unlike the rest: red, an x above it, and the hub's rim in
    -- red too while the mouse is over it.
    local cancel = entry == nil and state.cancel == true
    local nameY, subY, speakerY = 0, -9, 0
    if cancel then
        nameY = -6
    elseif speaker and sub then
        speakerY, nameY, subY = 21, 2, -15
    elseif speaker then
        speakerY, nameY = 10, -7
    elseif sub then
        nameY, subY = 8, -9
    end
    nameText:ClearAllPoints()
    nameText:SetPoint("CENTER", view, "CENTER", 0, nameY)
    subText:ClearAllPoints()
    subText:SetPoint("CENTER", view, "CENTER", 0, subY)
    hubSpeaker:ClearAllPoints()
    hubSpeaker:SetPoint("CENTER", view, "CENTER", 0, speakerY)
    hubSpeaker:SetShown(speaker)
    subText:SetShown(sub)
    hubClose:ClearAllPoints()
    hubClose:SetPoint("CENTER", view, "CENTER", 0, 10)
    hubClose:SetVertexColor(ink("BAD"))
    hubClose:SetShown(cancel)
    Ring.PaintChrome(chrome, state.set)
    if cancel then chrome.rim:SetVertexColor(ink("BAD")) end
end

local function selectSlot(i)
    if state.selected == i then return end
    local ring = currentRing()
    if ring then
        local old = state.selected and ring.sockets[state.selected]
        if old then Ring.PaintSocket(old, old.entry, false) end
        local new = i and ring.sockets[i]
        if new and not new.entry then i, new = nil, nil end
        if new then
            Ring.PaintSocket(new, new.entry, true)
            if state.pad then ns.Pad.Buzz() end
        end
    end
    state.selected = i
    setCenter()
end

local function showSet(id, instant)
    if state.set == id and not instant then return end
    local prev = state.selected
    selectSlot(nil)
    state.set = id
    for setId, ring in pairs(rings) do
        local to = setId == id and 1 or 0
        if instant or not motion() then ring:SetAlpha(to) else API.Fade(ring, to, "FAST") end
    end
    -- Sockets of the set coming in pop out again.
    local ring = rings[id]
    for i, s in ipairs(ring.sockets) do
        s.appear = (instant or not motion()) and 1 or 0.4
        s.delay = 0
        s.grow = 1
    end
    Ring.PaintChrome(chrome, state.set)
    setCenter()
    if prev then state.selected = nil end
end

local function isDown(mod)
    if mod == "SPACE" then return state.spaceHeld end
    if mod == "SHIFT" then return IsShiftKeyDown() end
    if mod == "CTRL" then return IsControlKeyDown() end
    if mod == "ALT" then return IsAltKeyDown() end
    return false
end

local function altHeld()
    if state.pad then return ns.Pad.Held(ns.Pad.SECONDARY) end
    return isDown(ns.Get("altKey"))
end

-- Whether the emote should leave your target out (ns.NoTargetKey is held, or
-- the controller's right trigger).
local function noTargetHeld()
    if state.pad then return ns.Pad.Held(ns.Pad.NO_TARGET) end
    local down = isDown(ns.NoTargetKey())
    if not down then state.noTargetWait = false end
    return down and not state.noTargetWait
end

-- The wheel's key was just pressed: a no-target key that is part of it doesn't
-- count yet.
local function armNoTarget()
    state.noTargetWait = ns.Keys.Holds(ns.NoTargetKey())
    state.noTarget = noTargetHeld()
end

-- Where the cursor is, in the wheel's units.
local function cursor()
    local eff = view:GetEffectiveScale()
    local x, y = GetCursorPosition()
    return x / eff, y / eff
end

-- The slot aimed at, the mouse's angle, and whether it's over the centre
-- (nothing aimed at).
local function aim()
    local ring = currentRing()
    if not ring or not ring.n then return nil end
    if state.pad then
        -- The stick at rest is the centre.
        local x, y = ns.Pad.Aim()
        if not x then return nil, nil, true end
        return Ring.SlotAt(x, y, ring.n), atan2(y, x)
    end
    local x, y = cursor()
    local cx, cy
    if state.originX then cx, cy = state.originX, state.originY else cx, cy = view:GetCenter() end
    if not cx then return nil end
    local dx, dy = x - cx, y - cy
    local dist = sqrt(dx * dx + dy * dy)
    local radius, _, size = geometry()
    -- Press mode: the whole centre circle is the Cancel button. Hold & release
    -- keeps the small dead zone, so a short flick is enough.
    if dist < (state.mode == "hold" and ns.DEAD_ZONE or chrome.hub / 2) then return nil, nil, true end
    -- Press mode aims only where a click is the wheel's; Hold & release (no
    -- click) reaches further.
    local limit = state.mode == "hold" and radius + size + OUTER_MARGIN or reach()
    if not state.originX and dist > limit then return nil, atan2(dy, dx) end
    return Ring.SlotAt(dx, dy, ring.n), atan2(dy, dx)
end

-- Puts the wheel's middle at x, y (its own units), kept on the screen.
local function moveTo(x, y)
    local half = view:GetWidth() / 2
    local eff, ueff = view:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local w = UIParent:GetWidth() * ueff / eff
    local h = UIParent:GetHeight() * ueff / eff
    x = max(half, min(w - half, x))
    y = max(half, min(h - half, y))
    view:ClearAllPoints()
    view:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
end

-- Dragging the wheel by its centre. A press that hardly moves stays a click
-- (Cancel).
local DRAG_START = 5
local function startDrag()
    local x, y = cursor()
    local cx, cy = view:GetCenter()
    if cx then state.drag = { x = x, y = y, cx = cx, cy = cy, moved = false } end
end

local function updateDrag()
    local d = state.drag
    if not d then return end
    if not IsMouseButtonDown("LeftButton") then      -- its release was missed
        state.drag = nil
        return
    end
    local x, y = cursor()
    local dx, dy = x - d.x, y - d.y
    if not d.moved and dx * dx + dy * dy > DRAG_START * DRAG_START then d.moved = true end
    if d.moved then moveTo(d.cx + dx, d.cy + dy) end
end

-- The button let go: a click cancels, a drag leaves the wheel where it is.
local function endDrag()
    local d = state.drag
    if not d then return end
    state.drag = nil
    if d.moved then
        -- The set's name again, until the mouse leaves the centre
        state.leftHub = false
    else
        Wheel.Close()
    end
end

local function onUpdate(_, elapsed)
    local dt = min(elapsed, 0.05)
    if keys.resetSoon then
        keys.resetSoon = false
        setPropagate(keys, true)
    end
    if state.preview then return end

    -- The button's release went elsewhere (a window opened meanwhile).
    if state.pad then
        if ns.Pad.Held(ns.Pad.Button()) then
            state.padHeld = true
        elseif state.padHeld then
            Wheel.Release()
            return
        end
    end

    updateDrag()

    -- Closing by itself after the mouse rests (press mode only; 0 = never).
    local secs = ns.Get("autoCloseOn") and tonumber(ns.Get("autoClose")) or 0
    if secs > 0 and state.mode == "press" then
        local x, y = GetCursorPosition()
        local now = GetTime()
        if math.abs(x - idleX) + math.abs(y - idleY) > 3 or altHeld() or state.noTarget or state.drag then
            idleSince, idleX, idleY = now, x, y
        elseif now - idleSince >= secs then
            Wheel.Close()
            return
        end
    end

    local want = altHeld() and "B" or "A"
    if want ~= state.set then showSet(want) end

    local slot, angle, inHub
    if state.drag then inHub = true else slot, angle, inHub = aim() end
    state.inHub = inHub == true
    if not state.inHub then state.leftHub = true end
    -- The wheel opens with the mouse in its middle: the set's name shows until
    -- the mouse has left the centre once, then coming back reads Cancel.
    local cancel = state.inHub and state.leftHub and not (state.drag and state.drag.moved)
    local noTarget = noTargetHeld()
    local changed = cancel ~= state.cancel or noTarget ~= state.noTarget
    state.cancel = cancel
    state.noTarget = noTarget
    selectSlot(slot)
    if changed then setCenter() end

    -- Sockets: pop in, grow when aimed at.
    local animate = motion()
    local ring = currentRing()
    for i = 1, ring.n or 0 do
        local s = ring.sockets[i]
        if s.delay and s.delay > 0 then
            s.delay = s.delay - dt
        elseif (s.appear or 1) < 1 then
            s.appear = min(1, (s.appear or 0) + dt / 0.2)
        end
        local appear = s.appear or 1
        local target = (state.selected == i) and 1.15 or 1
        if animate then
            s.grow = s.grow + (target - s.grow) * min(1, dt * 16)
        else
            s.grow = target
        end
        local pop = animate and (0.55 + 0.45 * easeOutBack(appear)) or 1
        Ring.SizeSocket(s, nil, nil, s.grow, pop)
        s:SetAlpha(animate and min(1, appear * 1.6) or 1)
    end

    -- The pointer springs toward the aim, and rests out of sight over the
    -- centre.
    Ring.StepPointer(chrome, angle, dt, animate, state.selected and 1 or 0.55)
end

local function layout()
    if not view then return end
    local radius, iconSize, size, extent = geometry()
    local scale = ns.Get("scale")
    view:SetScale(scale)
    view:SetSize(extent, extent)
    if anchor then anchor:SetSize(extent * scale, extent * scale) end
    for id, ring in pairs(rings) do
        ring:SetAllPoints(view)
        Ring.Layout(ring, id, radius, iconSize, id == state.set and state.selected or nil)
    end
    Ring.LayoutChrome(chrome, radius, size)
    local hub = chrome.hub
    nameText:SetWidth(hub - 12)
    subText:SetWidth(hub - 16)
    local hit = reach() * 2
    catcher:SetSize(hit, hit)
    Ring.PaintChrome(chrome, state.set)
    setCenter()
end
Wheel.Layout = layout

local function place()
    view:ClearAllPoints()
    if ns.Get("openAt") == "fixed" and anchor then
        view:SetPoint("CENTER", anchor, "CENTER", 0, 0)
        return
    end
    -- A controller has no mouse to open at.
    if state.pad then
        view:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        return
    end
    moveTo(cursor())
end

local function keysOn(on)
    if not keys then return end
    if not on then
        keys:EnableKeyboard(false)
        setPropagate(keys, true)
        return
    end
    setPropagate(keys, true)
    -- Only take keys while they can pass through; otherwise the game's keys
    -- would stick.
    local ok, propagates = pcall(keys.GetPropagateKeyboardInput, keys)
    keys:EnableKeyboard(not ok or propagates == true)
end

-- The wheel was closed, whichever way: the controller is the game's again.
local function padDone()
    if not state.pad then return end
    state.pad, state.padHeld = false, false
    ns.Pad.Stop()
end

-- pad: opened with the controller's button.
function Wheel.Open(mode, pad)
    if state.open or not ns.db then return end
    Wheel.Build()
    if state.preview then Wheel.Preview(false) end
    state.mode = mode == "hold" and "hold" or "press"
    state.pad, state.padHeld = pad == true, false
    if state.pad then ns.Pad.Start() end
    state.open = true
    state.openedAt = GetTime()
    state.selected = nil
    state.spaceHeld = false
    armNoTarget()
    resetHub()
    idleSince = GetTime()
    idleX, idleY = GetCursorPosition()
    layout()
    place()
    if state.mode == "hold" and ns.Get("openAt") == "fixed" and not state.pad then
        state.originX, state.originY = cursor()
    else
        state.originX, state.originY = nil, nil
    end
    showSet(altHeld() and "B" or "A", true)
    local animate = motion()
    local ring = currentRing()
    for i, s in ipairs(ring.sockets) do
        s.appear = animate and 0 or 1
        s.delay = animate and (i - 1) * 0.018 or 0
        s.grow = 1
        s.animated = true
    end
    Ring.HidePointer(chrome)
    view:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:Show()
    view:SetAlpha(animate and 0 or 1)
    view:Show()
    if animate then API.Fade(view, 1, "FAST") end
    keysOn(true)
    view:SetScript("OnUpdate", onUpdate)
    setCenter()
end

function Wheel.Close(picked)
    if not state.open then return end
    state.open = false
    padDone()
    resetHub()
    state.closedAt = GetTime()
    catcher:Hide()
    keysOn(false)
    if picked and motion() then
        local s = currentRing().sockets[picked]
        if s then
            s.grow = 1.3
            Ring.SizeSocket(s, nil, nil, 1.3)
        end
        API.Fade(view, 0, "FAST")
        C_Timer.After(API.Speed.FAST + 0.02, function()
            if not state.open and not state.preview then view:Hide() end
        end)
    else
        view:Hide()
    end
    if Wheel.WantsPreview() then Wheel.Preview(true) end
end

function Wheel.IsOpen() return state.open end

-- The key pressed again while the wheel is open (press mode, at the mouse): the
-- wheel jumps to the mouse and pops in there again.
function Wheel.Move()
    if not state.open or state.mode ~= "press" or ns.Get("openAt") ~= "cursor" then return end
    selectSlot(nil)
    armNoTarget()
    resetHub()
    setCenter()
    place()
    idleSince = GetTime()
    idleX, idleY = GetCursorPosition()
    local animate = motion()
    for i, s in ipairs(currentRing().sockets) do
        s.appear = animate and 0 or 1
        s.delay = animate and (i - 1) * 0.018 or 0
        s.grow = 1
    end
    Ring.HidePointer(chrome)
end

local function performSelected()
    local i = state.selected
    local s = i and currentRing().sockets[i]
    if not (s and s.entry) then return false end
    local set = ns.GetSet(state.set)
    local noTarget = noTargetHeld()
    Wheel.Close(i)
    ns.Perform(set and set.slots[i], noTarget)
    return true
end

-- Key-up in Hold & release mode.
function Wheel.Release()
    if not state.open or state.mode ~= "hold" then return end
    if state.selected and performSelected() then return end
    Wheel.Close()
end

-- The controller's button: always Hold & release.
function DaylightUIEmotes_OnPad(keystate)
    if keystate == "down" then
        if not state.open and not ns.Keys.IsQuiet() then Wheel.Open("hold", true) end
    elseif state.open and state.pad then
        Wheel.Release()
    end
end

function DaylightUIEmotes_OnKey(keystate)
    if state.open and state.pad then return end     -- the controller has it
    if keystate == "down" then
        if ns.Keys.IsQuiet() then return end
        if state.open then
            -- Pressed again: move it to the mouse (a held key's repeats don't
            -- count).
            if GetTime() - state.openedAt > 0.15 then Wheel.Move() end
            return
        end
        if GetTime() - state.closedAt < 0.12 then return end
        Wheel.Open(ns.Get("trigger"))
    elseif state.open and state.mode == "hold" then
        -- A tap shorter than TAP_TIME with nothing aimed at simply cancels.
        if not state.selected and GetTime() - state.openedAt < TAP_TIME then
            Wheel.Close()
        else
            Wheel.Release()
        end
    end
end

-- Our own checkbox in unlock mode's "Show in unlock mode" box. There's no
-- promised call for it, so this adds a row to Daylight UI's list of areas
-- (DaylightUI.Movers.AREAS, an internal), just before "Other", which has to
-- stay last. If that list ever changes, the wheel is back under Other.
local MOVER_KEY = "plugin." .. ns.NAME .. ".wheel"
local function addUnlockArea()
    local movers = DaylightUI.Movers
    local areas = type(movers) == "table" and movers.AREAS
    if type(areas) ~= "table" then return end
    local at
    for i, a in ipairs(areas) do
        if type(a) ~= "table" or a.id == MOVER_KEY then return end
        if a.id == "other" then at = i end
    end
    if not at or at ~= #areas then return end
    tinsert(areas, at, { id = MOVER_KEY, label = L["Emote Wheel"], match = "^plugin%." .. ns.NAME .. "%.wheel$" })
end

-- Whether the sample shows: unlock mode, with the wheel's checkbox ticked (read
-- from the same internals; without them, whenever frames are unlocked).
function Wheel.WantsPreview()
    if not API.IsUnlocked() then return false end
    local movers = DaylightUI.Movers
    if type(movers) ~= "table" or type(movers.AreaOf) ~= "function" or type(movers.AreaShown) ~= "function" then
        return true
    end
    local ok, shown = pcall(function() return movers.AreaShown(movers.AreaOf(MOVER_KEY)) end)
    return not ok or shown ~= false
end

-- Unlock mode: a sample of the wheel at its fixed spot, to place it.
function Wheel.Preview(on)
    Wheel.Build()
    if state.open then return end
    state.preview = on and true or false
    if on then
        state.cancel = false
        layout()
        view:ClearAllPoints()
        view:SetPoint("CENTER", anchor, "CENTER", 0, 0)
        view:SetFrameStrata("MEDIUM")
        showSet("A", true)
        for _, s in ipairs(currentRing().sockets) do
            s.appear, s.delay, s.grow, s.animated = 1, 0, 1, false
            s:SetAlpha(1)
        end
        Ring.HidePointer(chrome)
        view:SetAlpha(0.8)
        view:Show()
        view:SetScript("OnUpdate", nil)
    else
        view:Hide()
    end
end

function Wheel.Refresh()
    if not view then return end
    layout()
    if state.open then place() end
end

function Wheel.Restyle()
    if not view then return end
    layout()
end

function Wheel.Build()
    if view then return end

    view = CreateFrame("Frame", "DaylightUIEmotesWheel", UIParent)
    view:SetFrameStrata("FULLSCREEN_DIALOG")
    view:SetClampedToScreen(true)
    view:EnableMouse(false)
    view:Hide()

    -- Clicks on the wheel land here, never on the world. It covers the wheel
    -- only: clicks elsewhere reach the game, so you can target someone while
    -- it's open.
    catcher = CreateFrame("Frame", nil, view)
    catcher:SetPoint("CENTER")
    catcher:SetFrameLevel(view:GetFrameLevel() + 1)
    catcher:EnableMouse(true)
    catcher:Hide()
    catcher:SetScript("OnMouseDown", function(_, button)
        if button == "RightButton" then
            Wheel.Close()
        elseif button == "LeftButton" then
            -- The centre: a click cancels, a drag moves the wheel (Hold &
            -- release only cancels).
            if not performSelected() and state.inHub then
                if state.mode == "press" then startDrag() else Wheel.Close() end
            end
        end
    end)
    catcher:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then endDrag() end
        if state.mode == "hold" and ns.Keys.IsWheelButton(button) then DaylightUIEmotes_OnKey("up") end
    end)

    -- Esc closes it, in combat too
    tinsert(UISpecialFrames, "DaylightUIEmotesWheel")
    view:SetScript("OnHide", function()
        if state.open then
            state.open = false
            padDone()
            state.closedAt = GetTime()
            catcher:Hide()
            keysOn(false)
        end
        view:SetScript("OnUpdate", nil)
    end)

    chrome = Ring.NewChrome(view)

    nameText = API.Text(view, "head", "CENTER")
    nameText:SetPoint("CENTER", view, "CENTER", 0, 8)
    nameText:SetWordWrap(false)
    hubSpeaker = view:CreateTexture(nil, "OVERLAY")
    hubSpeaker:SetSize(16, 16)
    ns.Emotes.SetSpeaker(hubSpeaker)          -- in its own colors
    hubSpeaker:Hide()
    hubClose = view:CreateTexture(nil, "OVERLAY")
    hubClose:SetTexture(API.Media("ui-close.png"))
    hubClose:SetSize(12, 12)
    hubClose:Hide()
    subText = API.Text(view, "small", "CENTER")
    subText:SetPoint("CENTER", view, "CENTER", 0, -9)
    subText:SetWordWrap(false)

    for _, id in ipairs(ns.SETS) do
        local ring = Ring.New(view)
        ring:SetFrameLevel(view:GetFrameLevel() + 2)
        rings[id] = ring
    end

    -- Space (when it's the Secondary Emotes key) and Esc. Every other key
    -- passes through to the game.
    keys = CreateFrame("Frame", nil, view)
    keys:EnableKeyboard(false)
    setPropagate(keys, true)
    keys:SetScript("OnKeyDown", function(self, key)
        local combat = InCombatLockdown()
        if key == "SPACE" and ns.Get("altKey") == "SPACE" then
            -- Out of combat Space only swaps; the game won't let it be held
            -- back in a fight.
            if not combat then
                setPropagate(self, false)
                self.resetSoon = true
            end
            state.spaceHeld = true
        elseif key == "ESCAPE" and not combat then
            -- Keep this Esc from the game (or its menu opens), and close a
            -- frame later: closing now would let keys through again before this
            -- press is done.
            setPropagate(self, false)
            C_Timer.After(0, function() if state.open then Wheel.Close() end end)
        end
    end)
    keys:SetScript("OnKeyUp", function(_, key)
        if key == "SPACE" then state.spaceHeld = false end
    end)
    keys:SetScript("OnHide", function(self) setPropagate(self, true) end)
    keys:RegisterEvent("PLAYER_REGEN_DISABLED")
    keys:SetScript("OnEvent", function(self)
        pcall(self.SetPropagateKeyboardInput, self, true)
        local ok, propagates = pcall(self.GetPropagateKeyboardInput, self)
        if self:IsKeyboardEnabled() and ok and not propagates then self:EnableKeyboard(false) end
    end)
    -- If the button that opened a Hold & release wheel is let go anywhere, it
    -- still counts.
    view:RegisterEvent("GLOBAL_MOUSE_UP")
    view:RegisterEvent("PLAYER_TARGET_CHANGED")
    view:SetScript("OnEvent", function(_, event, button)
        if event == "GLOBAL_MOUSE_UP" and state.open and state.mode == "hold" and ns.Keys.IsWheelButton(button) then
            DaylightUIEmotes_OnKey("up")
        elseif event == "PLAYER_TARGET_CHANGED" and state.open then
            setCenter()  -- a target picked while it's open shows at once
        end
    end)

    -- The fixed spot, placed in /dui unlock.
    anchor = CreateFrame("Frame", "DaylightUIEmotesAnchor", UIParent)
    anchor:SetSize(240, 240)
    anchor:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    anchor:EnableMouse(false)
    ns.me.RegisterMover(anchor, "wheel", L["Emote Wheel"], { "CENTER", UIParent, "CENTER", 0, 0 },
        { page = "Emotes.wheel", setting = "openAt" })

    layout()
end

function Wheel.Init()
    Wheel.Build()
    ns.OnChanged(function()
        if state.open or state.preview then layout() end
    end)
    addUnlockArea()
    local function preview() Wheel.Preview(Wheel.WantsPreview()) end
    ns.me.On("UnlockChanged", preview)
    -- A checkbox ticked or cleared: an internal event, so it goes through
    -- Daylight UI's own On.
    if type(DaylightUI.On) == "function" then pcall(DaylightUI.On, "UnlockAreaChanged", preview) end
    ns.me.On("StyleChanged", function() Wheel.Restyle() end)
    if Wheel.WantsPreview() then Wheel.Preview(true) end
end
