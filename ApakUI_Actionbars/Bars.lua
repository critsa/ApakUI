--[[ The backgrounds of the action bars (Unit Frames 03).

A panel behind each bar's buttons, in place of the game's own bar art (the stone strip and the gryphons): a plain
background (the unit frames' #191919) with a 1.5 px outline (#808080), its corners rounded or cut (bevel) by a setting
(ns.Shapes: plain rectangles and lines, only the corners are a picture). It fits a bar of any length. It stands behind
the buttons, anchored to the first and the last one of the bar, and goes away with the bar when that is turned off.
--]]

local _, ns = ...
local Atlas, Media = ns.Atlas, ns.Media

local panels = {} -- one per bar
ns.panels = panels

-- The frame: a plain background and an outline over it, in a frame of its own (`edges`, above the background).
local function Panel(parent)
	local frame = CreateFrame('Frame', nil, parent)
	local edges = CreateFrame('Frame', nil, frame)
	edges:SetAllPoints(frame)
	local fill = ns.Shapes.Fill(frame, 'BACKGROUND', 0)
	local line = ns.Shapes.Border(edges, 'BORDER', 0)
	local style, size, alpha, color = 'radius', 3, 1, nil
	local function Draw()
		local back, ring = ns.RoundColor.dark, color and { color.r, color.g, color.b } or ns.RoundColor.ring
		fill:Set(frame, style, size, back, alpha)
		line:Set(frame, style, size, 1)
		line:SetColor(ring)
	end
	--- The corners: 'radius' (rounded) or 'bevel' (cut), `n` px (0 = square).
	function frame:SetCorner(newStyle, n)
		style, size = newStyle == 'bevel' and 'bevel' or 'radius', ns.Shapes.Whole(n)
		Draw()
	end
	--- The colour of the outline ({ r, g, b }; nil: the default grey).
	function frame:SetBorderColor(c)
		color = c and c.r and c.g and c.b and c or nil
		Draw()
	end
	--- How see-through the background is (0 to 1).
	function frame:SetBackAlpha(value)
		alpha = value
		Draw()
	end
	Draw()
	frame.edges, frame.fill, frame.line = edges, fill, line
	--- The level of the background; the outline's frame goes two above.
	function frame:SetLevel(level)
		level = math.max(0, level)
		self:SetFrameLevel(level)
		edges:SetFrameLevel(level + 2)
	end
	return frame
end
ns.Panel = Panel

-- The game's own bar art: the strip behind the main bar and the two end caps.
local GAME_ART = {
	'MainMenuBarTexture0', 'MainMenuBarTexture1', 'MainMenuBarTexture2', 'MainMenuBarTexture3',
	'MainMenuBarLeftEndCap', 'MainMenuBarRightEndCap', 'MainMenuBarArtFrameBackground',
	'MainMenuBarMaxLevelBar', -- the thin stone line across the screen at the maximum level
	'ActionBarUpButton', 'ActionBarDownButton', 'MainMenuBarPageNumber', -- the page arrows and number
}

--- Makes a panel behind each bar (once; out of combat).
function ns.SkinBars()
	for _, prefix in ipairs(ns.Bars) do
		if not panels[prefix] then
			local first, last = _G[prefix .. 1], _G[prefix .. 12]
			if first and last then
				local panel = Panel(first:GetParent() or UIParent)
				panel:SetLevel(first:GetFrameLevel() - 3)
				panel.first, panel.last = first, last
				panels[prefix] = panel
			end
		end
	end
	-- The stance bar: its own panel, as far as the buttons it has now.
	if not panels.StanceButton and _G.StanceButton1 and _G.StanceButton10 then
		local panel = Panel(_G.StanceButton1:GetParent() or UIParent)
		panel:SetLevel(_G.StanceButton1:GetFrameLevel() - 3)
		panel.first, panel.last, panel.stance = _G.StanceButton1, _G.StanceButton10, true
		panels.StanceButton = panel
	end
	-- The pet bar: ten buttons, its panel too.
	if not panels.PetActionButton and _G.PetActionButton1 and _G.PetActionButton10 then
		local panel = Panel(_G.PetActionButton1:GetParent() or UIParent)
		panel:SetLevel(_G.PetActionButton1:GetFrameLevel() - 3)
		panel.first, panel.last, panel.pet = _G.PetActionButton1, _G.PetActionButton10, true
		panels.PetActionButton = panel
	end
	ns.ApplyBars()
end

-- Where each bar goes ---------------------------------------------------------------------
-- Every bar has an "anchor" setting: 'auto' (the game's own place, or our rows: the bottom bars above the
-- main bar), 'screen', or another bar. With the screen or a bar there is a "relative to" point (nine of
-- them) and an offset. On the screen the bar's own point sits at the same point of the screen (bottom
-- centre: the bar stands on the bottom edge, in the middle). Beside a bar the point says where it goes:
-- Top / Bottom above / below it (left, centred or right aligned), Left / Right beside it, Centre over it.
-- A bar that is anchored by itself does not follow the others and they do not follow it. A bar never goes
-- out of the screen (its frame included): it is pushed against the edge.
-- The first button of the bar is what is placed (the rest is chained to it).
local FIRST = {
	main = 'ActionButton1', bl = 'MultiBarBottomLeftButton1', br = 'MultiBarBottomRightButton1',
	right = 'MultiBarRightButton1', left = 'MultiBarLeftButton1', stance = 'StanceButton1',
	pet = 'PetActionButton1', vehicle = 'MainMenuBarVehicleLeaveButton', -- (the exit-vehicle button is a bar of one)
}
local PREFIX = {}
for prefix, key in pairs(ns.BarKeys) do
	PREFIX[key] = prefix
end
local ORDER = { 'main', 'bl', 'br', 'right', 'left', 'stance', 'pet' } -- (the bars of buttons)
local DEFAULT_VERTICAL = { right = true, left = true }
local ORIGINAL = {} -- where the game put what we moved: put back when a bar goes back to 'auto'
local SCREEN = { -- how much of the bar's width and height stays outside the point it is anchored to
	TOPLEFT = { 0, 0 }, TOP = { 0.5, 0 }, TOPRIGHT = { 1, 0 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 },
	RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 1 }, BOTTOM = { 0.5, 1 }, BOTTOMRIGHT = { 1, 1 },
}

local function Vertical(key)
	local orientation = ns.Get(key, 'orientation')
	if orientation == nil then
		return DEFAULT_VERTICAL[key] and true or false
	end
	return orientation == 'v'
end
ns.Vertical = Vertical

local function Count(key)
	if key == 'vehicle' then
		return 1
	end
	if key == 'pet' then
		return 10
	end
	if key == 'stance' then
		return math.max(GetNumShapeshiftForms and GetNumShapeshiftForms() or 0, 1)
	end
	return 12
end

--- The size of a bar in px: width, height.
local function Extent(key)
	local first = _G[FIRST[key]]
	if not first then
		return 0, 0
	end
	local size = first:GetWidth()
	local count = Count(key)
	local length = count * size + (count - 1) * (ns.Get(key, 'buttonGap') or 6)
	if Vertical(key) then
		return size, length
	end
	return length, size
end

--- 'auto', 'screen' or the key of another bar. A loop (A on B, B on A) falls back to the screen.
local function AnchorOf(key)
	local mode = ns.Get(key, 'anchor') or 'auto'
	local seen, other = { [key] = true }, mode
	while other ~= 'auto' and other ~= 'screen' do
		if seen[other] or not FIRST[other] then
			return 'screen'
		end
		seen[other] = true
		other = ns.Get(other, 'anchor') or 'auto'
	end
	return mode
end
ns.AnchorOf = AnchorOf

local function Mover(key)
	return _G[FIRST[key]] -- the first button, also for the stance bar: its frame's place says nothing about it
end

local function Remember(frame)
	if frame and ORIGINAL[frame] == nil then
		ORIGINAL[frame] = frame:GetPoint() and { frame:GetPoint() } or false
	end
end

local function Margin(key)
	if ns.Get(key, 'background') then
		return ns.Get(key, 'padding') or 6 -- the frame round the buttons has to be on the screen too
	end
	return 0
end
ns.Margin, ns.Extent = Margin, Extent

--- Where a bar is when it is anchored by itself: the left and the top edge of its first button, in screen units
-- (from the bottom left), and its size. nil if the place of the bar it is on is not known yet.
-- Bars meet by their frames (the panel round the buttons), so two bars placed "Top" and "Bottom" of each
-- other touch: the room round the buttons of each is part of the bar.
local function Rect(key)
	local width, height = Extent(key)
	local mode = AnchorOf(key)
	local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
	if mode == 'auto' then
		local first = _G[FIRST[key]]
		local left, top = first and first:GetLeft(), first and first:GetTop()
		if not left then
			return nil
		end
		return left, top, width, height
	end
	local x, y = ns.Get(key, 'posX') or 0, ns.Get(key, 'posY') or 0
	local margin = Margin(key)
	local outerWidth, outerHeight = width + 2 * margin, height + 2 * margin
	local left, top -- of the frame (outer)
	if mode == 'screen' then
		local share = SCREEN[ns.Get(key, 'relative') or 'BOTTOM'] or SCREEN.BOTTOM
		left = screenWidth * share[1] - outerWidth * share[1] + x
		top = screenHeight * (1 - share[2]) + outerHeight * share[2] + y
	else
		local point = ns.Get(key, 'relative') or 'TOPLEFT'
		local share = SCREEN[point] or SCREEN.TOPLEFT
		local targetLeft, targetTop, targetWidth, targetHeight = Rect(mode)
		if targetLeft then
			local targetMargin = Margin(mode)
			targetLeft, targetTop = targetLeft - targetMargin, targetTop + targetMargin
			targetWidth, targetHeight = targetWidth + 2 * targetMargin, targetHeight + 2 * targetMargin
		else
			targetLeft, targetTop, targetWidth, targetHeight = 0, screenHeight, 0, 0
		end
		local dx, dy
		if point == 'CENTER' then
			dx, dy = (targetWidth - outerWidth) / 2, -(targetHeight - outerHeight) / 2
		elseif share[2] ~= 0.5 then -- above or below, aligned left, centred or right
			dx = (targetWidth - outerWidth) * share[1]
			dy = share[2] == 0 and outerHeight or -targetHeight
		else -- beside it, centred
			dx = share[1] == 0 and -outerWidth or targetWidth
			dy = -(targetHeight - outerHeight) / 2
		end
		left, top = targetLeft + dx + x, targetTop + dy + y
	end
	left = math.max(0, math.min(left, screenWidth - outerWidth)) -- never out of the screen
	top = math.max(outerHeight, math.min(top, screenHeight))
	return left + margin, top - margin, width, height
end

--- The frame of a bar (its buttons and the room round them): left, top, width, height in screen units, or nil.
-- The statues stand beside it, so they follow the bar's size, frame and place.
function ns.OuterRect(key)
	if not FIRST[key] then
		return nil
	end
	local left, top, width, height = Rect(key)
	if not left then
		return nil
	end
	local margin = Margin(key)
	return left - margin, top + margin, width + 2 * margin, height + 2 * margin
end

--- Puts a bar by itself: on the screen or beside another bar.
local function PlaceCustom(key)
	local mover = Mover(key)
	local left, top = Rect(key)
	if not (mover and left) then
		return
	end
	Remember(mover)
	mover:ClearAllPoints()
	mover:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left, top)
	mover.apakMoved = true
end

--- Puts a bar back where the game had it (after it was placed by itself).
local function Restore(key)
	local mover = Mover(key)
	if mover and mover.apakMoved then
		mover.apakMoved = false
		if ORIGINAL[mover] then
			mover:ClearAllPoints()
			mover:SetPoint(unpack(ORIGINAL[mover]))
		end
	end
end

-- The stance bar above the bars, at the left: on top of the topmost bar that is showing, so when
-- a MultiBar is hidden it comes down to the next one.
local function PlaceStance()
	local bar = _G.StanceBarFrame
	if not (bar and ns.db.stance) then
		return
	end
	if InCombatLockdown() then
		ns.pending = true
		return
	end
	local mode = AnchorOf('stance')
	if mode ~= 'auto' then
		return PlaceCustom('stance')
	end
	Restore('stance')
	local second, first = _G.MultiBarBottomRight, _G.MultiBarBottomLeft
	local anchor
	if ns.db.stack and second and second:IsShown() then
		anchor = _G.MultiBarBottomRightButton1
	elseif first and first:IsShown() then
		anchor = _G.MultiBarBottomLeftButton1
	else
		anchor = _G.ActionButton1
	end
	if anchor then
		bar:ClearAllPoints()
		bar:SetPoint('BOTTOMLEFT', anchor, 'TOPLEFT', ns.Get('stance', 'posX') or ns.db.stanceX or 0, ns.Get('stance', 'posY') or ns.db.stanceY or 17)
	end
end

-- Where the second bottom bar goes: above the first one, in three rows with the main bar (the
-- Reference UI), or beside it (the game's own: 10 px to the right). The bars are protected: out of
-- combat only, the rest waits for the end of combat.
-- The size of the buttons and the gap between them (the game chains them 6 px apart), and which way a bar
-- runs: every button is put next to the one before. The panels are anchored to the first and the last
-- button, so they follow.
--- The game's own size of this bar's buttons, in px (what 100 % is): 36 for the big bars, 30 for pet / stance.
-- The options show the size in px: px = base * % / 100.
function ns.BaseSize(key)
	local prefix = PREFIX[key]
	local button = prefix and _G[prefix .. 1]
	if button then
		button.apakBase = button.apakBase or button:GetWidth()
		return button.apakBase
	end
	return 36
end

local function SpaceButtons()
	for _, key in ipairs(ORDER) do
		local prefix = PREFIX[key]
		local count = (key == 'stance' or key == 'pet') and 10 or 12
		local vertical = Vertical(key)
		local gap = ns.Get(key, 'buttonGap') or 6
		local size = (ns.Get(key, 'buttonSize') or 100) / 100
		for index = 1, count do -- the size of the buttons (the game's own is the 100 %)
			local button = _G[prefix .. index]
			if button then
				button.apakBase = button.apakBase or button:GetWidth()
				button:SetSize(button.apakBase * size, button.apakBase * size)
			end
		end
		for index = 2, count do
			local button, before = _G[prefix .. index], _G[prefix .. (index - 1)]
			if button and before then
				button:ClearAllPoints()
				if vertical then
					button:SetPoint('TOPLEFT', before, 'BOTTOMLEFT', 0, -gap)
				else
					button:SetPoint('LEFT', before, 'RIGHT', gap, 0)
				end
			end
		end
	end
end

local function PlaceBottomBars()
	local first, second = _G.MultiBarBottomLeft, _G.MultiBarBottomRight
	if InCombatLockdown() then
		ns.pending = true
		return
	end
	SpaceButtons()
	-- The main bar: the game puts its first button at the left of its 1024 px wide frame (the bags
	-- and the micro menu take the right); in the middle of the screen, the others follow it and the
	-- bars above are anchored to it. Its place is kept to put it back.
	local button = _G.ActionButton1
	if button then
		if not ns.original then
			local point, relative, relPoint, x, y = button:GetPoint()
			ns.original = { point, relative, relPoint, x, y }
		end
		ORIGINAL[button] = ns.original
		if AnchorOf('main') == 'auto' then
			button.apakMoved = false
			button:ClearAllPoints()
			if ns.db.center then
				-- (12 buttons of 36 px and 11 gaps, 6 in the game; a column is one button wide)
				local width = button:GetWidth()
				if not Vertical('main') then
					width = 12 * button:GetWidth() + 11 * (ns.Get('main', 'buttonGap') or 6)
				end
				button:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOM', -width / 2, math.max(ns.original[5] or 4, Margin('main')))
			else
				button:SetPoint(unpack(ns.original))
			end
		end
	end
	-- The bottom bars that stay with the others (in rows above the main bar, or side by side).
	if first and second then
		if button and ns.db.stack and AnchorOf('bl') == 'auto' then -- the first bar above the main bar: the same gap
			first:ClearAllPoints()
			first:SetPoint('BOTTOMLEFT', button, 'TOPLEFT', 0, ns.Get('bl', 'barGap') or 17)
		end
		if AnchorOf('br') == 'auto' then
			second:ClearAllPoints()
			if ns.db.stack then
				-- On the first bar's buttons, 17 px above them: the same gap as between the main bar and the first
				-- (the bar's frame is a few px taller than its buttons, which made this gap bigger).
				second:SetPoint('BOTTOMLEFT', _G.MultiBarBottomLeftButton1 or first, 'TOPLEFT', 0, ns.Get('br', 'barGap') or 17)
			else
				second:SetPoint('LEFT', first, 'RIGHT', 10, 0)
			end
		end
	end
	-- The bars that are placed by themselves (after the others: they may be on one of them).
	for _, key in ipairs({ 'main', 'bl', 'br', 'right', 'left' }) do
		if AnchorOf(key) == 'auto' then
			if key ~= 'main' then
				Restore(key)
			end
		else
			PlaceCustom(key)
		end
	end
	-- The pet bar and the exit-vehicle button (also by themselves, on the top bar).
	if ns.db.petBar == false then
		Restore('pet')
	else
		PlaceCustom('pet')
	end
	PlaceCustom('vehicle')
end

--- After a setting changed: pieces, room and visibility (only images and anchors of our own frames).
function ns.ApplyBars()
	PlaceBottomBars()
	PlaceStance()
	local db = ns.db
	for prefix, panel in pairs(panels) do
		local bar = ns.BarKeys[prefix]
		local pad = ns.Get(bar, 'padding') or 6
		local show = ns.Get(bar, 'background') and true or false
		if panel.stance then
			local forms = GetNumShapeshiftForms and GetNumShapeshiftForms() or 0
			panel.last = _G['StanceButton' .. forms]
			show = show and db.stance and panel.last ~= nil
		end
		if panel.pet then
			show = show and db.petBar ~= false
		end
		if panel.last then
			panel:ClearAllPoints()
			panel:SetPoint('TOPLEFT', panel.first, 'TOPLEFT', -pad, pad)
			panel:SetPoint('BOTTOMRIGHT', panel.last, 'BOTTOMRIGHT', pad, -pad)
		end
		panel:SetCorner(ns.Get(bar, 'frameCornerStyle'), ns.Get(bar, 'frameCornerSize') or 3)
		panel:SetBorderColor(ns.Get(bar, 'frameColor'))
		panel:SetBackAlpha((ns.Get(bar, 'backdropAlpha') or 100) / 100)
		panel:SetShown(show)
	end
	-- The game's own art is always hidden while this module is on (without the module, it is all back).
	for _, name in ipairs(GAME_ART) do
		local art = _G[name]
		if art then
			art:SetAlpha(0)
			if art.GetObjectType and art:GetObjectType() == 'Button' then
				art:EnableMouse(false) -- hidden arrows must not be clickable
			end
		end
	end
	if ns.ApplyPetExtras then
		ns.ApplyPetExtras() -- the samples of the pet bar and the exit-vehicle button (unlocked frames)
	end
end

-- The game places some frames by itself now and then: the stance bar follows ours.
if _G.UIParent_ManageFramePositions then
	hooksecurefunc('UIParent_ManageFramePositions', function()
		PlaceBottomBars()
		PlaceStance()
	end)
end
-- The game puts the exit-vehicle button back by its own bar when it shows or hides it: it goes to ours again.
if _G.MainMenuBarVehicleLeaveButton_Update then
	hooksecurefunc('MainMenuBarVehicleLeaveButton_Update', function()
		PlaceBottomBars()
	end)
end
if _G.MultiActionBar_Update then
	hooksecurefunc('MultiActionBar_Update', function()
		PlaceStance()
		ns.ApplyBars()
	end)
end

ns.SkinBars()
