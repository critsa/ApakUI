--[[ Dresses the game's own action buttons with the mockup's art (artboard "Action Bars").

Not our own buttons: the native ones keep doing everything (keybinds, cooldowns, secure
clicks); this only adds textures on top of them and hides the old frame art. So it works in
combat, costs next to nothing, and can't break the bars.

  - outline         plain 1.5 px lines with a rounded or cut (bevel) corner tile at each corner (ns.Shapes), over the icon
  - corners         four dark pieces over the icon's square corners (ns.Shapes.Mask), so the picture is rounded / cut too
  - empty buttons   a picture (wings, alliance, horde) in place of the game's empty slot
  - gold tint       while a button is pressed or active (a spell waiting to be cast); the outline turns gold
  - red tint        a spell that can't be cast: out of range (replaces the game's red tint); the outline turns red
  - blue tint       a spell that can't be cast for lack of mana (replaces the game's blue tint); the outline turns blue
--]]

local _, ns = ...
local Core = ApakUI

ns.db = Core:GetModuleDB('Actionbars', ns.Defaults)
Core.Actionbars = ns
if ns.db.empty == 'auto' then -- (the "My faction" choice is gone)
	ns.db.empty = 'wings'
end
-- Unit Frames 03: one look (a plain outline with rounded or cut corners); the old looks, shadow, glows and the metal frame are gone.
ns.db.overlay, ns.db.corners, ns.db.border, ns.db.shadow, ns.db.roundFrame, ns.db.frameBorder, ns.db.frameScale = nil, nil, nil, nil, nil, nil, nil
local Shapes = ns.Shapes
if ns.db.bagStyleV ~= 2 then -- the satchel is the default big bag now (it is as big as the backpack)
	ns.db.bagStyle, ns.db.bagStyleV = 'B', 2
end
if ns.db.side ~= nil then -- one statue for both sides became one for each
	ns.db.sideLeft, ns.db.sideRight, ns.db.side = ns.db.side, ns.db.side, nil
end
for _, Side in ipairs({ 'Left', 'Right' }) do -- the statues were put relative to the bar: now from the screen
	local oldX, oldY = ns.db['side' .. Side .. 'X'], ns.db['side' .. Side .. 'Y']
	if oldX ~= nil or oldY ~= nil then
		local sign = Side == 'Left' and -1 or 1 -- the old +x was "away from the bar"
		ns.db['side' .. Side .. 'PosX'] = sign * (255 + (oldX or 0))
		ns.db['side' .. Side .. 'PosY'] = oldY or 0
		ns.db['side' .. Side .. 'X'], ns.db['side' .. Side .. 'Y'] = nil, nil
	end
end
if ns.db.sideFace ~= nil then
	ns.db.sideLeftFace, ns.db.sideRightFace, ns.db.sideFace = ns.db.sideFace, ns.db.sideFace, nil
end

local buttons = {} -- the skinned ones

-- Textures ------------------------------------------------------------------------

-- A setting of the bar a button is on (its own, else the common one).
local function Opt(button, key)
	return ns.Get(button.apakBar, key)
end

-- Which piece an empty button shows (nil: nothing).
local function EmptyPiece(button)
	local choice = Opt(button, 'empty')
	return (choice == 'wings' or choice == 'alliance' or choice == 'horde') and choice or nil
end

-- A button ---------------------------------------------------------------------------

-- Sizes and images: when the settings or the button's size change.
-- The texts on a button: the key, the number of items, the macro name. Simple style: the key
-- top right, the number bottom right, the macro name hidden; each can be shown, sized and outlined.
local function StyleText(button, name, flags, suffix, show, size, point, x, y)
	local text = _G[name .. suffix]
	if not text then
		return
	end
	text:SetAlpha(show and 1 or 0)
	if show then
		text:SetFont(STANDARD_TEXT_FONT, size, flags)
		text:ClearAllPoints()
		text:SetPoint(point, button, point, x, y)
	end
end

local function Text(button)
	local name = button:GetName()
	if not name then
		return
	end
	local outline = Opt(button, 'textOutline')
	local flags = outline == 'thick' and 'THICKOUTLINE' or (outline == 'none' and '' or 'OUTLINE')
	StyleText(button, name, flags, 'HotKey', Opt(button, 'showHotkey'), Opt(button, 'hotkeySize') or 12, 'TOPRIGHT', -3, -3)
	StyleText(button, name, flags, 'Count', Opt(button, 'showCount'), Opt(button, 'countSize') or 14, 'BOTTOMRIGHT', -3, 3)
	StyleText(button, name, flags, 'Name', Opt(button, 'showName'), Opt(button, 'nameSize') or 10, 'BOTTOM', 0, 3)
end

-- The colour of the buttons' border chosen on the Buttons tab (a table { r, g, b }), or nil: the art's own.
local function BorderTint(button)
	local c = Opt(button, 'borderColor')
	return c and c.r and c.g and c.b and c or nil
end

-- The outline takes the colour of the state (pressed: gold, out of range: red, no mana: blue), else the bar's own colour or the default.
local function Ring(button)
	local colors = ns.RoundColor
	local own = BorderTint(button)
	local c = own or colors.ring -- (own is { r, g, b } by name: SetColor reads both kinds)
	-- (an empty button keeps the border: the plain colour of the outline, not a state's)
	button.apakEmptyBorder:SetColor(c)
	if button.apakPressed then
		c = colors.gold
	elseif button.apakRedOn then
		c = colors.red
	elseif button.apakBlueOn then
		c = colors.blue
	end
	button.apakBorder:SetColor(c)
end

-- The game's extras are drawn at fixed sizes, larger than the button: at small spacing they spill over the neighbours.
local AUTOCAST_ART = 64 / 35 -- (the gold corners take 35 of the 64 px of their picture)
local SHINE_ROOM = 41 -- (the button width at which the game's 28 px sparkle path has room for its 13 px sparkles)

-- (a pet button carries two: the one inherited from every action button, never shown, and its own named one, which the
-- game shows. So the named one is asked first.)
local function AutoCastable(button)
	return _G[(button:GetName() or '') .. 'AutoCastable'] or button.AutoCastable
end

local function FitAutoCast(button, width, line)
	local corners = AutoCastable(button)
	if corners then
		local size = (width - 2 * line) * AUTOCAST_ART
		corners:SetSize(size, size)
	end
	local shine = _G[(button:GetName() or '') .. 'Shine'] or button.AutoCastShine
	if shine then
		shine:SetScale(math.min(1, width / SHINE_ROOM))
	end
end

-- A flyout button (pet calls, portals...): the game puts the arrow outside the button. Ours keeps it inside the edge.
local FLYOUT_SIDE = { LEFT = 'LEFT', RIGHT = 'RIGHT', DOWN = 'BOTTOM' }

local function FlyoutArrow(button)
	local arrow = button.apakSkinned and button.FlyoutArrow
	if arrow and arrow:IsShown() then
		local side = FLYOUT_SIDE[button:GetAttribute('flyoutDirection') or 'UP'] or 'TOP'
		arrow:ClearAllPoints()
		arrow:SetPoint(side, button, side, 0, 0)
	end
end

local function Layout(button)
	-- Everything is drawn for a 36 px button and scaled with the real one: the same look at any button size.
	local width = button:GetWidth()
	local scale = (width and width > 0 and width or 36) / 36
	local style = Opt(button, 'cornerStyle') == 'bevel' and 'bevel' or 'radius'
	local n = Shapes.Whole(Opt(button, 'cornerSize') or 3)
	local line = Shapes.THICK * scale
	button.apakBorder:Set(button, style, n, scale)
	button.apakEmptyBorder:Set(button, style, n, scale)
	local empty = EmptyPiece(button)
	if empty then -- the picture sits inside the outline like an icon and gets the same rounded / cut corners
		Shapes.Plate(button.apakEmptyArt, empty, button, line)
	end
	-- The icon sits inside the outline, its edges trimmed.
	local icon = button.apakIcon
	if icon then
		icon:ClearAllPoints()
		icon:SetPoint('TOPLEFT', button, 'TOPLEFT', line, -line)
		icon:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', -line, line)
		icon:SetTexCoord(0.04, 0.96, 0.04, 0.96) -- (a lighter crop than 0.07: more of the picture shows)
		button.apakRedFill:SetAllPoints(icon) -- (the solid red / blue / gold over the picture)
		button.apakBlueFill:SetAllPoints(icon)
		button.apakGoldFill:SetAllPoints(icon)
		-- The cooldown's swipe covers exactly the icon, not the outline (the game centres it on the
		-- button, one pixel low).
		local cooldown = button.cooldown or _G[(button:GetName() or '') .. 'Cooldown']
		if cooldown then
			cooldown:ClearAllPoints()
			cooldown:SetPoint('TOPLEFT', icon, 'TOPLEFT')
			cooldown:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT')
		end
	end
	-- The dark pieces over the icon's corners: what is left of the outline's corner inside it (the icon's own corner is
	-- inset by the line: a radius shrinks by the line, a 45 degree cut by (2 - sqrt 2) x the line).
	-- (a bevel's piece reaches 0.4 px under the outline, so no thin seam shows between the two)
	local inner = style == 'bevel' and (n * scale - 0.586 * line + 0.4 * scale) or (n * scale - line)
	button.apakMask:Set(icon or button, style, math.max(0, inner), ns.RoundColor.dark)
	button.apakEmptyMask:Set(button.apakEmptyArt, style, math.max(0, inner), ns.RoundColor.dark)
	FitAutoCast(button, 36 * scale, line)
	Ring(button)
	Text(button)
end

local function HasAction(button)
	if button.apakStance then
		return true -- a stance button is there to be used
	end
	if button.apakPet then
		return GetPetActionInfo(button:GetID()) ~= nil -- (a pet button has no action slot)
	end
	local action = button.action
	return action and _G.HasAction(action) and true or false
end

local GAME_MARKS = { 'NewActionTexture', 'SpellHighlightTexture' } -- (made once, not per update)

-- What shows: the border with something in the slot, the picture without; the game's own
-- frame art stays hidden.
local function Refresh(button)
	local has = HasAction(button)
	local empty = EmptyPiece(button)
	local normal = button:GetNormalTexture()
	if normal then
		normal:SetAlpha(0) -- the game's own slot art is never shown: ours stands in (or nothing)
	end
	if button.apakFloating then
		button.apakFloating:SetAlpha(0)
	end
	local checked = button:GetCheckedTexture()
	if checked then
		checked:SetAlpha(0) -- the gold glow replaces the game's yellow one
	end
	button.apakBorder:SetShown(has)
	button.apakMask:SetShown(has) -- (rounds / cuts the icon's corners)
	-- The game hides an empty button unless the bars' grid is shown (while a spell is held, or
	-- with "Always Show Action Bars"). The picture stands on a frame of its own on the bar, so
	-- it shows in both cases, and goes with the bar when that is turned off.
	-- An empty button keeps the outline; the picture inside is the setting (none: transparent).
	local slot = not has and not button.apakExtra -- (the extra action button has no empty slot: it just goes)
	button.apakEmpty:SetShown(slot)
	button.apakEmptyArt:SetShown(empty ~= nil)
	button.apakEmptyMask:SetShown(slot and empty ~= nil)
	-- The new-spell and on-bar marks (a yellow outline on the buttons while a spell is held).
	for index = 1, #GAME_MARKS do
		local mark = button[GAME_MARKS[index]]
		if mark then
			mark:SetAlpha(0)
		end
	end
end

-- Colours a gold / red / blue fill, only when it differs from what the fill already has.
local function Tint(texture, c, alpha)
	if texture.apakColor ~= c or texture.apakAlpha ~= alpha then
		texture.apakColor, texture.apakAlpha = c, alpha
		texture:SetColorTexture(c[1], c[2], c[3], alpha)
	end
end

-- Pressed or active: the outline is gold and (if wanted) the picture is tinted gold.
local function Press(button, on)
	button.apakPressed = on and true or false
	local tint = on and Opt(button, 'clickOverlay') ~= false
	button.apakGoldFill:SetShown(tint and true or false)
	if tint then
		Tint(button.apakGoldFill, ns.RoundColor.gold, 0.35)
	end
	Ring(button)
end

local function Gold(button)
	Press(button, HasAction(button) and (button:GetButtonState() == 'PUSHED' or button:GetChecked()))
end

-- A harmful spell (also a macro that casts one) while the target is something I cannot attack (a friend, myself, an
-- unattackable neutral): the game answers "out of range" for it, which is no use to show.
local function NotMeantForTarget(action)
	if not UnitExists('target') or UnitCanAttack('player', 'target') or not (GetActionInfo and GetSpellInfo and IsHarmfulSpell) then
		return false
	end
	local kind, id = GetActionInfo(action)
	if kind == 'macro' and GetMacroSpell then
		id = GetMacroSpell(id)
		kind = id and 'spell' or kind
	end
	if kind ~= 'spell' or not id then
		return false
	end
	local name = GetSpellInfo(id)
	return name and IsHarmfulSpell(name) and true or false
end

-- The red glow (out of range) and the blue one (no mana); the game's own tint (red, blue) goes.
local function Unable(button)
	local red, blue = false, false
	local action = button.action
	if button.apakStance then
		action = nil
	end
	if action and _G.HasAction(action) then
		local usable, noMana = IsUsableAction(action)
		local inRange = IsActionInRange(action)
		button.apakOutRange = inRange == false -- (what this paint saw: compared with the game's range checks below)
		-- A harmful spell on a target I cannot attack: the game says "out of range" even next to it (the spell is not meant
		-- for it): that is not "too far", so no red. A target that can be attacked and is far: red, as the game says.
		red = inRange == false and not NotMeantForTarget(action)
		blue = (not red) and noMana and true or false
		-- The game's own red / blue tint goes (ours replaces it), also a stale one the game did not take off again.
		if (red or blue or usable) and button.apakIcon then
			button.apakIcon:SetVertexColor(1, 1, 1)
		end
	end
	-- The outline turns red / blue (Ring) and, if wanted, a solid colour covers the whole picture (its opacity is a setting).
	button.apakRedOn, button.apakBlueOn = red, blue
	local fill = (red or blue) and Opt(button, 'unableFill') and true or false
	button.apakRedFill:SetShown(fill and red)
	button.apakBlueFill:SetShown(fill and blue)
	if fill then
		local c = red and ns.RoundColor.red or ns.RoundColor.blue
		local alpha = (Opt(button, 'unableFillAlpha') or 60) / 100
		local texture = red and button.apakRedFill or button.apakBlueFill
		Tint(texture, c, alpha)
	end
	Ring(button)
end

-- One look per frame -----------------------------------------------------------------
-- The game asks for redraws all the time, often several times for the same button within one frame. A request only marks
-- the button (or all of them); one pass then repaints each marked button once. A button that is not on the screen is
-- skipped: it is marked again when it appears.
local painter = CreateFrame('Frame')
painter:Hide()
local allGold, allUnable = false, false
ns.painter = painter -- (the simulator runs a pass by hand)

painter:SetScript('OnUpdate', function(self)
	self:Hide()
	local everyGold, everyUnable = allGold, allUnable
	allGold, allUnable = false, false
	for _, button in ipairs(buttons) do
		local gold = everyGold or button.apakDirtyGold
		local unable = everyUnable or button.apakDirtyUnable
		button.apakDirtyGold, button.apakDirtyUnable = false, false
		if (gold or unable) and button:IsVisible() then
			if gold then
				Gold(button)
			end
			if unable then
				Unable(button)
			end
		end
	end
end)

-- (the game changes a button's state after our hooks have run, e.g. a click released off the button: a frame later is right)
local function GoldSoon(button)
	button.apakDirtyGold = true
	painter:Show()
end

local function UnableSoon(button)
	button.apakDirtyUnable = true
	painter:Show()
end

-- Grey while on cooldown -------------------------------------------------------------

local GCD = 1.5 -- a cooldown this short is the global one: no grey for it

-- When this button's cooldown ends, or nil: it is not on one (or the setting is off). An ability with charges only
-- has a cooldown here once none are left.
local function CooldownEnd(button, now)
	if button.apakStance or not Opt(button, 'cooldownGrey') then
		return nil
	end
	local start, duration, enable
	if button.apakPet then
		if _G.GetPetActionCooldown then
			start, duration, enable = GetPetActionCooldown(button:GetID())
		end
	elseif button.action and _G.GetActionCooldown then
		start, duration, enable = GetActionCooldown(button.action)
	end
	if start and start > 0 and duration and duration > GCD and enable ~= 0 and start + duration > now then
		return start + duration
	end
end

-- Looks at every button once per frame at most, after a cooldown event or when the next cooldown runs out (the game
-- sends nothing reliable at that moment). Hidden, so costing nothing, while nothing is on cooldown.
local cooling = CreateFrame('Frame')
cooling:Hide()
local coolDirty, coolNext = false, nil

function ns.Cooldowns()
	local now = GetTime()
	coolDirty, coolNext = false, nil
	for _, button in ipairs(buttons) do
		if button:IsVisible() then
			local ends = CooldownEnd(button, now)
			local grey = ends ~= nil
			if ends and (not coolNext or ends < coolNext) then
				coolNext = ends
			end
			-- (a button never greyed by us is left as the game has it: it greys unusable pet buttons itself)
			if button.apakIcon and (grey or button.apakGrey) and button.apakGrey ~= grey then
				button.apakGrey = grey
				button.apakIcon:SetDesaturated(grey)
			end
		end
	end
	cooling:SetShown(coolNext ~= nil)
end

local function CoolSoon()
	coolDirty = true
	cooling:Show()
end

cooling:SetScript('OnUpdate', function()
	if coolDirty or not coolNext or GetTime() >= coolNext then
		ns.Cooldowns()
	end
end)

local coolEvents = CreateFrame('Frame')
for _, event in ipairs({ 'ACTIONBAR_UPDATE_COOLDOWN', 'SPELL_UPDATE_CHARGES', 'PET_BAR_UPDATE_COOLDOWN',
	'ACTIONBAR_SLOT_CHANGED', 'ACTIONBAR_PAGE_CHANGED', 'UPDATE_BONUS_ACTIONBAR', 'PLAYER_ENTERING_WORLD' }) do
	coolEvents:RegisterEvent(event)
end
coolEvents:SetScript('OnEvent', CoolSoon)

local function Skin(button)
	local name = button:GetName()
	if not name or button.apakSkinned then
		return
	end
	button.apakSkinned = true
	button.apakStance = name:find('^StanceButton') and true or false
	button.apakPet = name:find('^PetActionButton') and true or false
	button.apakExtra = name:find('^ExtraActionButton') and true or false
	button.apakBar = ns.BarKeys[(name:gsub('%d+$', ''))]
	button.apakIcon = _G[name .. 'Icon']
	-- The game's square marks (the yellow "checked" glow, the new-spell / spell-on-bar marks, the dark pressed square) would
	-- show outside our rounded / cut shape: they lose their picture for good (we draw the gold ourselves). The mouse-over
	-- glow becomes a plain light veil (the corner pieces cut it to the shape).
	for _, getter in ipairs({ 'GetCheckedTexture', 'GetPushedTexture' }) do
		local texture = button[getter] and button[getter](button)
		if texture then
			texture:SetTexture(nil)
		end
	end
	for _, key in ipairs(GAME_MARKS) do
		if button[key] then
			button[key]:SetTexture(nil)
		end
	end
	local hover = button.GetHighlightTexture and button:GetHighlightTexture()
	if hover then
		hover:SetColorTexture(1, 1, 1, 0.15)
		hover:ClearAllPoints()
		hover:SetAllPoints(button.apakIcon or button)
	end
	button.apakFloating = _G[name .. 'FloatingBG']

	button.apakEmpty = CreateFrame('Frame', nil, button:GetParent() or UIParent)
	button.apakEmpty:SetAllPoints(button)
	button.apakEmpty:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
	button.apakEmptyArt = button.apakEmpty:CreateTexture(nil, 'BACKGROUND')
	-- An empty button: the picture, its dark corners, the outline over it.
	button.apakEmptyMask = Shapes.Mask(button.apakEmpty, 'OVERLAY', 0)
	button.apakEmptyBorder = Shapes.Border(button.apakEmpty, 'OVERLAY', 1)
	button.apakEmpty:Hide()
	-- Over the icon and the cooldown: the tints, the dark corners and the outline (their own frame, a level up).
	local art = CreateFrame('Frame', nil, button)
	art:SetAllPoints()
	art:SetFrameLevel(button:GetFrameLevel() + 3)
	button.apakArt = art
	-- Over the icon, from the bottom up: the solid blue / red / gold over the picture, the dark corners, the outline.
	button.apakBlueFill = art:CreateTexture(nil, 'ARTWORK', nil, 4)
	button.apakRedFill = art:CreateTexture(nil, 'ARTWORK', nil, 5)
	button.apakGoldFill = art:CreateTexture(nil, 'ARTWORK', nil, 6)
	button.apakBlueFill:Hide()
	button.apakRedFill:Hide()
	button.apakGoldFill:Hide()
	button.apakMask = Shapes.Mask(art, 'OVERLAY', 0)
	button.apakBorder = Shapes.Border(art, 'OVERLAY', 1)
	-- Above our outline: the autocast corners and the flyout arrow. The game's flyout frame and shadow (bigger than the
	-- button) never show: the game only shows / hides them, so clear is enough.
	local corners = AutoCastable(button)
	if corners then
		corners:SetParent(art)
		corners:SetDrawLayer('OVERLAY', 2)
	end
	if button.FlyoutArrow then
		button.FlyoutArrow:SetParent(art)
		button.FlyoutArrow:SetDrawLayer('OVERLAY', 3)
	end
	for _, key in ipairs({ 'FlyoutBorder', 'FlyoutBorderShadow' }) do
		if button[key] then
			button[key]:SetAlpha(0)
		end
	end

	button:HookScript('OnMouseDown', function(self)
		if HasAction(self) then -- an empty button does not light up
			Press(self, true)
		end
	end)

	button:HookScript('OnMouseUp', Gold)
	button:HookScript('OnMouseUp', GoldSoon)
	button:HookScript('OnLeave', GoldSoon)
	button:HookScript('OnSizeChanged', Layout)
	hooksecurefunc(button, 'SetButtonState', Gold)
	-- It appears (a bar turned on, another page, an encounter): what was skipped while it was hidden.
	button:HookScript('OnShow', function(self)
		if self.apakExtra then -- (the extra action button comes and goes with the encounter)
			Refresh(self)
		end
		GoldSoon(self)
		UnableSoon(self)
		CoolSoon()
	end)

	buttons[#buttons + 1] = button
	Layout(button)
	Refresh(button)
	Gold(button)
	Unable(button)
	FlyoutArrow(button)
end

-- The zone ability button (garrison, order hall zones) ---------------------------
-- Not an action button (no action slot, no states of ours): only the same outline and corners.

local zone -- once dressed

local function ZoneArt()
	local normal = zone:GetNormalTexture() or zone.NormalTexture
	if normal then
		normal:SetAlpha(0)
	end
end

local function ZoneLayout()
	local width = zone:GetWidth()
	local scale = (width and width > 0 and width or 36) / 36
	local style = ns.db.cornerStyle == 'bevel' and 'bevel' or 'radius'
	local n = Shapes.Whole(ns.db.cornerSize or 3)
	local line = Shapes.THICK * scale
	zone.apakBorder:Set(zone, style, n, scale)
	local icon = zone.Icon
	if icon then
		icon:ClearAllPoints()
		icon:SetPoint('TOPLEFT', zone, 'TOPLEFT', line, -line)
		icon:SetPoint('BOTTOMRIGHT', zone, 'BOTTOMRIGHT', -line, line)
		icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)
		if zone.Cooldown then
			zone.Cooldown:ClearAllPoints()
			zone.Cooldown:SetPoint('TOPLEFT', icon, 'TOPLEFT')
			zone.Cooldown:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT')
		end
	end
	local inner = style == 'bevel' and (n * scale - 0.586 * line + 0.4 * scale) or (n * scale - line)
	zone.apakMask:Set(icon or zone, style, math.max(0, inner), ns.RoundColor.dark)
	zone.apakBorder:SetColor(BorderTint(zone) or ns.RoundColor.ring)
	if zone.Count then -- above our frame, so the number is not covered
		zone.Count:SetParent(zone.apakArt)
	end
	ZoneArt()
end

local function SkinZone()
	local button = _G.ZoneAbilityFrame and _G.ZoneAbilityFrame.SpellButton
	if zone or not button then
		return
	end
	zone = button
	local art = CreateFrame('Frame', nil, zone)
	art:SetAllPoints()
	art:SetFrameLevel(zone:GetFrameLevel() + 3)
	zone.apakArt = art
	zone.apakMask = Shapes.Mask(art, 'OVERLAY', 0)
	zone.apakBorder = Shapes.Border(art, 'OVERLAY', 1)
	local pushed = zone.GetPushedTexture and zone:GetPushedTexture()
	if pushed then
		pushed:SetTexture(nil)
	end
	local hover = zone.GetHighlightTexture and zone:GetHighlightTexture()
	if hover then
		hover:SetColorTexture(1, 1, 1, 0.15)
		hover:ClearAllPoints()
		hover:SetAllPoints(zone.Icon or zone)
	end
	zone:HookScript('OnShow', ZoneArt)
	if _G.ZoneAbilityFrame_Update then
		hooksecurefunc('ZoneAbilityFrame_Update', ZoneArt) -- (the game redraws the button)
	end
	ZoneLayout()
end

-- Everything ------------------------------------------------------------------------

local function EachButton(fn)
	if _G.ExtraActionButton1 then
		fn(_G.ExtraActionButton1)
	end
	for _, prefix in ipairs(ns.Bars) do
		for index = 1, 12 do
			local button = _G[prefix .. index]
			if button then
				fn(button)
			end
		end
	end
	-- The stance bar and the pet bar: up to ten buttons.
	for index = 1, 10 do
		local button = _G['StanceButton' .. index]
		if button then
			fn(button)
		end
		button = _G['PetActionButton' .. index]
		if button then
			fn(button)
		end
	end
end

--- Dresses the buttons that are not yet (out of combat: it makes frames and textures).
function ns.Skin()
	if InCombatLockdown() then
		ns.pending = true
		return
	end
	EachButton(Skin)
	SkinZone()
	CoolSoon()
	if ns.SkinBars then
		ns.SkinBars()
	end
	if ns.ApplySide then
		ns.ApplySide()
	end
	if ns.ApplyMenu then
		ns.ApplyMenu()
	end
end

--- After a setting changed: only images and visibility, so it works in combat too.
function ns.ApplySkin()
	if ns.ApplyBars then
		ns.ApplyBars()
	end
	if ns.ApplySide then
		ns.ApplySide()
	end
	if ns.ApplyMenu then
		ns.ApplyMenu()
	end
	for _, button in ipairs(buttons) do
		Layout(button)
		Refresh(button)
		Gold(button)
		Unable(button)
	end
	if zone then
		ZoneLayout()
	end
	ns.Cooldowns()
end

-- The game redraws a button's state now and then: ours follows.
hooksecurefunc('ActionButton_Update', function(button)
	if button.apakSkinned then
		Refresh(button)
		UnableSoon(button)
		CoolSoon() -- (another ability may be in the slot now)
	end
end)
-- The game colours its own slot frame here (and while a spell is held): a colour with no opacity given makes that
-- hidden picture opaque again, and it showed on top of the icon. Hidden again at once.
local function HideSlotArt(button)
	local normal = button.apakSkinned and button:GetNormalTexture()
	if normal then
		normal:SetAlpha(0)
	end
end
if _G.ActionButton_ShowGrid then
	hooksecurefunc('ActionButton_ShowGrid', HideSlotArt)
end
hooksecurefunc('ActionButton_UpdateUsable', function(button)
	if button.apakSkinned then
		HideSlotArt(button)
		UnableSoon(button)
	end
end)
-- Walking in or out of range sends no event: the game looks five times a second and only colours the key text. Our red
-- follows that look; the button is painted again only when the answer differs from what it was painted with.
if _G.ActionButton_UpdateRangeIndicator then
	hooksecurefunc('ActionButton_UpdateRangeIndicator', function(button, checksRange, inRange)
		if button.apakSkinned and (checksRange and not inRange and true or false) ~= (button.apakOutRange or false) then
			UnableSoon(button)
		end
	end)
end
-- The game puts the key text back where it likes when it changes it: ours again.
if _G.ActionButton_UpdateHotkeys then
	hooksecurefunc('ActionButton_UpdateHotkeys', function(button)
		if button.apakSkinned then
			Text(button)
		end
	end)
end
hooksecurefunc('ActionButton_UpdateState', function(button)
	if button.apakSkinned then
		GoldSoon(button)
	end
end)
if _G.StanceBar_UpdateState then -- the stance buttons' own "active" state
	hooksecurefunc('StanceBar_UpdateState', function()
		for index = 1, 10 do
			local button = _G['StanceButton' .. index]
			if button and button.apakSkinned then
				GoldSoon(button)
			end
		end
	end)
end

if _G.ActionButton_UpdateFlyout then
	hooksecurefunc('ActionButton_UpdateFlyout', FlyoutArrow) -- (on mouse over, on opening, on another spell)
end

-- The pet buttons change with the pet (new abilities, a stance toggled): ours follows.
if _G.PetActionBar_Update then
	hooksecurefunc('PetActionBar_Update', function()
		for index = 1, 10 do
			local button = _G['PetActionButton' .. index]
			if button and button.apakSkinned then
				Refresh(button)
				GoldSoon(button)
				button.apakGrey = nil -- (the game has just set the pet picture's grey its own way)
			end
		end
		CoolSoon()
	end)
end

local casts = CreateFrame('Frame')
casts:RegisterEvent('CURRENT_SPELL_CAST_CHANGED')
casts:RegisterEvent('ACTIONBAR_UPDATE_STATE')
-- Only our own casts (and our vehicle's) change our buttons: the others' are not heard at all.
for _, event in ipairs({ 'UNIT_SPELLCAST_STOP', 'UNIT_SPELLCAST_FAILED', 'UNIT_SPELLCAST_INTERRUPTED',
	'UNIT_SPELLCAST_SUCCEEDED' }) do
	casts:RegisterUnitEvent(event, 'player', 'vehicle')
end
casts:SetScript('OnEvent', function()
	allGold = true
	painter:Show()
end)

-- The red (out of range) and the blue (no mana) follow the game's redraws, but the game does not redraw a button for every
-- change (another target, a new zone such as an order hall, the end of a fight): a button then kept the old state until
-- the mouse went over it. These events look at every button again, once per frame however many arrive.
local unableEvents = CreateFrame('Frame')
for _, event in ipairs({ 'PLAYER_TARGET_CHANGED', 'PLAYER_ENTERING_WORLD', 'ZONE_CHANGED_NEW_AREA', 'ACTIONBAR_UPDATE_USABLE',
	'PLAYER_REGEN_ENABLED', 'PLAYER_REGEN_DISABLED', 'UPDATE_SHAPESHIFT_FORM', 'ACTIONBAR_SLOT_CHANGED' }) do
	unableEvents:RegisterEvent(event)
end
unableEvents:SetScript('OnEvent', function()
	allUnable = true
	painter:Show()
end)

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:RegisterEvent('UPDATE_SHAPESHIFT_FORMS') -- the stance bar gets other buttons
events:SetScript('OnEvent', function(_, event)
	if event == 'UPDATE_SHAPESHIFT_FORMS' then
		return ns.ApplyBars and ns.ApplyBars()
	end
	if event == 'PLAYER_REGEN_ENABLED' and not ns.pending then
		return
	end
	ns.pending = false
	ns.Skin()
	ns.ApplySkin()
end)

Core:OnProfileChanged(function()
	ns.db = Core:GetModuleDB('Actionbars', ns.Defaults)
	ns.ApplySkin()
end)

ns.Skin()
