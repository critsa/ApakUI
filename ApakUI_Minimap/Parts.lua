--[[ The things round the map (artboard "Minimap buttons and icons Components"): the zone header,
the tracking button, the calendar, the mail icon, the zoom buttons and the group finder eye.
They are the game's own frames and buttons, only dressed with our pictures and put where the
mockup has them (clicks, tooltips and events stay the game's), except the header, which is ours.
Placed from the middle of the map, in points, so they follow its size. --]]

local _, ns = ...
local Parts = ns.Parts
local PAD = 2

local function Piece(name)
	return Parts[name]
end

-- A picture of the sheet on a texture; returns its size without the room round it.
local function Put(texture, name)
	local piece = Piece(name)
	texture:SetTexture(ns.Media.Parts)
	texture:SetTexCoord(piece[1], piece[2], piece[3], piece[4])
	return piece[5] - 2 * PAD, piece[6] - 2 * PAD
end

-- Hides the game's own pictures of a button (it sets them again now and then: alpha, not removal).
local GETTERS = { 'GetNormalTexture', 'GetPushedTexture', 'GetDisabledTexture', 'GetHighlightTexture' }
local function Quiet(button, on)
	for _, getter in ipairs(GETTERS) do
		local texture = button[getter] and button[getter](button)
		if texture then
			texture:SetAlpha(on and 0 or 1)
		end
	end
end

local function Quiet1(texture, on)
	if texture then
		texture:SetAlpha(on and 0 or 1)
	end
end

local art = {} -- frame -> our texture
ns.dressed = art       -- (the grabber leaves these alone)

-- Our picture on one of the game's frames, over everything else of it.
local function Art(frame, name)
	local texture = art[frame]
	if not texture then
		texture = frame:CreateTexture(nil, 'BACKGROUND', nil, 7) -- under the game's own text (the calendar's day)
		art[frame] = texture
	end
	local w, h = Put(texture, name)
	texture:ClearAllPoints()
	texture:SetAllPoints(frame)
	return texture, w, h
end

local function At(frame, point, x, y)
	frame:ClearAllPoints()
	frame:SetPoint(point, Minimap, 'CENTER', x, y)
end

------------------------------------------------------------------------ the header

local header
local function Header()
	if header then
		return header
	end
	header = CreateFrame('Frame', nil, Minimap)
	header:SetFrameLevel(Minimap:GetFrameLevel() + 6) -- (over the difficulty badge, at +5, which is over the map and its blips)
	header.texture = header:CreateTexture(nil, 'BACKGROUND')
	header.texture:SetAllPoints()
	header.text = header:CreateFontString(nil, 'ARTWORK')
	header.text:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
	header.text:SetTextColor(1, 0.9, 0)
	header.text:SetPoint('LEFT', 8, 0)
	header.text:SetPoint('RIGHT', -8, 0)
	header.text:SetWordWrap(false)
	return header
end

local function ZoneText()
	if header and header:IsShown() then
		header.text:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
		header.text:SetText(GetMinimapZoneText() or '')
	end
end

------------------------------------------------------------------------ the parts

local function Calendar(button)
	local pending = _G.CalendarGetNumPendingInvites and _G.CalendarGetNumPendingInvites() or 0
	Art(button, pending > 0 and 'calendarEvent' or 'calendar')
end

------------------------------------------------------------------------ the difficulty badge

-- The game's difficulty ids by kind of badge (7.3.5).
local KIND = {
	[7] = 'LFR', [17] = 'LFR',
	[1] = 'Normal', [3] = 'Normal', [4] = 'Normal', [9] = 'Normal', [14] = 'Normal',
	[2] = 'Heroic', [5] = 'Heroic', [6] = 'Heroic', [15] = 'Heroic',
	[16] = 'Mythic', [23] = 'Mythic', [8] = 'Mythic',
}

local BADGE_TUCK = 8 -- how far the top of the badge goes up behind the header (px, above the header's bottom edge)
local badge
local function Badge()
	if badge then
		return badge
	end
	badge = CreateFrame('Frame', nil, Minimap)
	badge:SetFrameLevel(Minimap:GetFrameLevel() + 5) -- (over the map and its border / blips; under the header, at +6: the top of the badge goes behind it)
	badge.texture = badge:CreateTexture(nil, 'BACKGROUND')
	badge.texture:SetAllPoints()
	badge.text = badge:CreateFontString(nil, 'OVERLAY')
	badge.text:SetPoint('BOTTOM', 0, 5)
	return badge
end

-- What the badge shows: the kind and the number (the game's own rules: a flexible raid counts the
-- people in it, between 10 and 30; a Mythic raid is always 20; a Mythic+ shows "+").
local function Difficulty()
	-- The garrison and the order hall are zones of your own, not instances: the game still gives them an instance type and a
	-- difficulty (a "Normal 40 players" raid), which made the badge show there.
	local inGarrison = _G.C_Garrison and _G.C_Garrison.IsPlayerInGarrison
	if inGarrison and (inGarrison(_G.LE_GARRISON_TYPE_6_0 or 2) or inGarrison(_G.LE_GARRISON_TYPE_7_0 or 3)) then
		return nil
	end
	local _, kind, id, _, maxPlayers = GetInstanceInfo()
	if kind ~= 'party' and kind ~= 'raid' then
		return nil
	end
	local look = KIND[id]
	if not look then
		return nil
	end
	local number
	if id == 14 or id == 15 then
		number = math.min(30, math.max(10, GetNumGroupMembers() or 0))
	elseif id == 7 or id == 17 then
		number = 30
	elseif id == 16 then
		number = 20
	elseif id == 8 then
		number = (maxPlayers or 5) .. '+'
	else
		number = maxPlayers or 5
	end
	return look, tostring(number)
end

local function UpdateBadge()
	local frame = badge
	if not frame then
		return
	end
	local look, number = Difficulty()
	if not (look and ns.Flag('parts') and ns.Flag('difficulty')) then
		frame:Hide()
		return
	end
	Put(frame.texture, 'diff' .. look)
	frame.text:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
	frame.text:SetText(number)
	frame:Show()
end

------------------------------------------------------------------------ the Order Hall button

local RING = 42 -- the size of the ring's picture (its room included) on the game's 53 px button

-- Our thin silver ring (made from the group finder eye's) over the gold border baked into the Order Hall's picture. The Garrison's
-- picture (a faction crest) is not that round button: it stays as the game has it.
local function OrderHallRing()
	local button = _G.GarrisonLandingPageMinimapButton
	if not button then
		return
	end
	local kind = _G.C_Garrison and _G.C_Garrison.GetLandingPageGarrisonType and _G.C_Garrison.GetLandingPageGarrisonType()
	local on = ns.Flag('parts') and ns.Flag('orderHall') and kind == (_G.LE_GARRISON_TYPE_7_0 or 3)
	local ring = button.apakRing
	if not ring then
		if not on then
			return
		end
		ring = button:CreateTexture(nil, 'ARTWORK', nil, 7) -- over the button's picture, under the game's glows
		ring:SetTexture(ns.Media.HallRing)
		ring:SetSize(RING, RING)
		ring:SetPoint('CENTER', -0.5, 0.5) -- (the game's picture sits half a point up and left of the button's middle)
		button.apakRing = ring
	end
	ring:SetShown(on and true or false)
end

-- (the game chooses the picture later than we dress: Order Hall or Garrison)
if _G.GarrisonLandingPageMinimapButton_UpdateIcon then
	hooksecurefunc('GarrisonLandingPageMinimapButton_UpdateIcon', function()
		if ns.db then
			OrderHallRing()
		end
	end)
end

local function OrderHall(R, show)
	-- The game's own button (only our ring on it), top left inside the frame: as far from the top and the left edge as
	-- the group finder eye is from the bottom and the left (see below). Its ring is bigger (radius 18.8, the eye's 15.5),
	-- so its middle sits 3.3 further in; and the ring is half a point up and left of the button's middle.
	local button = _G.GarrisonLandingPageMinimapButton
	if not button then
		return
	end
	if art[button] then
		art[button]:Hide()
	end
	Quiet(button, false)
	OrderHallRing()
	local d = math.cos(math.rad(45)) * R * 1.09 - 3.3
	At(button, 'CENTER', -d + 0.5, d - 0.5)
end

-- Every picture of the tracking button that is not ours is hidden (the tracking spell's own icon
-- and its overlay: the names differ between versions).
function ns.HideOtherRegions()
	for _, frame in ipairs({ _G.MiniMapTracking, _G.MiniMapTrackingButton }) do
		if frame and frame.GetRegions then
			for _, region in ipairs({ frame:GetRegions() }) do
				if region ~= art[frame] and region.GetObjectType and region:GetObjectType() == 'Texture' then
					region:SetAlpha(0)
				end
			end
		end
	end
end

--- Dresses and places the parts after a setting changed.
function ns.ApplyParts()
	local db = ns.db
	local D = db.size or 160
	local R = D / 2
	local W = math.max(150, D * 1.03) -- the header's width: the shape's, a little more
	local show = ns.Flag('parts')

	-- The header stands a gap above the map's border (the frame is bigger than the shape: it holds the border);
	-- the tracking, calendar and mail buttons hang from its bottom edge, so a smaller gap moves them down into the map.
	local side = Minimap:GetWidth()
	local H = side / 2 + (db.headerGap or 0) -- the header's bottom edge, from the middle of the map
	local BTN = 26 -- the search and calendar buttons: as tall as the row

	-- the header
	local frame = Header()
	frame:SetShown(show and ns.Flag('header'))
	if frame:IsShown() then
		Put(frame.texture, 'header')
		frame:SetSize(W - 2 * (BTN + 3), 26) -- the row: search | zone name | calendar
		At(frame, 'BOTTOM', 0, H)
		ZoneText()
	end
	for _, name in ipairs({ 'MinimapZoneTextButton' }) do
		local zone = _G[name]
		if zone then
			zone:SetAlpha(show and ns.Flag('header') and 0 or 1)
			if not (show and ns.Flag('header')) then
				At(zone, 'BOTTOM', 0, H) -- the game's own zone name, on the map's top
			end
		end
	end

	-- the tracking button (the game's menu opens on a click)
	local tracking = _G.MiniMapTracking
	if tracking then
		local on = show and ns.Flag('tracking')
		Quiet1(_G.MiniMapTrackingBackground, on)
		Quiet1(_G.MiniMapTrackingIcon, on)
		Quiet1(_G.MiniMapTrackingButtonBorder, on)
		Quiet1(_G.MiniMapTrackingIconOverlay, on)
		if _G.MiniMapTrackingButton then
			Quiet(_G.MiniMapTrackingButton, on)
		end
		if on then
			ns.HideOtherRegions()
			tracking:SetSize(BTN, BTN)
			At(tracking, 'BOTTOMLEFT', -W / 2, H)
			local button = _G.MiniMapTrackingButton
			if button then
				button:ClearAllPoints()
				button:SetAllPoints(tracking)
				Art(button, 'tracking')
				art[button]:Show()
			end
		else
			tracking:SetSize(BTN, BTN)
			At(tracking, 'BOTTOMLEFT', -W / 2, H) -- the game's own button, where the dressed one would be
			if _G.MiniMapTrackingButton and art[_G.MiniMapTrackingButton] then
				art[_G.MiniMapTrackingButton]:Hide()
			end
		end
	end

	-- the calendar
	local calendar = _G.GameTimeFrame
	if calendar then
		local on = show and ns.Flag('calendar')
		Quiet(calendar, on)
		-- The game cuts the clickable area in from the edges (made for its bigger round button): on our size only a
		-- corner was left. The whole button takes the click.
		calendar:SetHitRectInsets(0, 0, 0, 0)
		if on then
			calendar:SetSize(BTN, BTN)
			At(calendar, 'BOTTOMRIGHT', W / 2, H)
			Calendar(calendar)
			art[calendar]:Show()
			-- The day: black, bold, on the white page (the buttons reset the colour of the text when they
			-- change state: a font of our own for every state).
			if not ns.dayFont and CreateFont then
				ns.dayFont = CreateFont('ApakUIMinimapDayFont')
				ns.dayFont:SetFont(STANDARD_TEXT_FONT, 11, '') -- no outline
				ns.dayFont:SetTextColor(0, 0, 0)
			end
			if ns.dayFont then
				calendar:SetNormalFontObject(ns.dayFont)
				calendar:SetHighlightFontObject(ns.dayFont)
				calendar:SetDisabledFontObject(ns.dayFont)
			end
			local text = calendar.GetFontString and calendar:GetFontString()
			if text then
				text:ClearAllPoints()
				text:SetPoint('CENTER', calendar, 'CENTER', 0, -3)
			end
		else
			calendar:SetSize(BTN, BTN)
			At(calendar, 'BOTTOMRIGHT', W / 2, H)
			if art[calendar] then
				art[calendar]:Hide()
			end
		end
	end

	-- the clock (when the game shows one): only the time on a plain dark background, at the bottom of the map, on
	-- top of the south arrow, so it follows the map's size (the game leaves it hanging where it was)
	local clock = _G.TimeManagerClockButton
	if clock then
		local on = show and ns.Flag('clock')
		Quiet(clock, on)
		for _, region in ipairs({ clock:GetRegions() }) do -- its border and pictures (not the time itself)
			if region ~= clock.apakBack and region.GetObjectType and region:GetObjectType() == 'Texture' then
				region:SetAlpha(on and 0 or 1)
			end
		end
		if on then
			if not clock.apakBack then
				clock.apakBack = clock:CreateTexture(nil, 'BACKGROUND')
				clock.apakBack:SetColorTexture(0, 0, 0, 0.55)
			end
			local ticker = _G.TimeManagerClockTicker
			clock.apakBack:ClearAllPoints()
			if ticker then
				clock.apakBack:SetPoint('TOPLEFT', ticker, 'TOPLEFT', -6, 3)
				clock.apakBack:SetPoint('BOTTOMRIGHT', ticker, 'BOTTOMRIGHT', 6, -3)
			else
				clock.apakBack:SetAllPoints(clock)
			end
			clock.apakBack:Show()
			clock:SetFrameLevel(Minimap:GetFrameLevel() + 4)
			At(clock, 'BOTTOM', 0, -R + 8)
		else
			At(clock, 'BOTTOM', 0, -R + 8)
			if clock.apakBack then
				clock.apakBack:Hide()
			end
		end
	end

	-- the mail (the game shows it only when there is new mail)
	local mail = _G.MiniMapMailFrame
	if mail then
		local on = show and ns.Flag('mail')
		Quiet1(_G.MiniMapMailBorder, on)
		if on then
			mail:SetSize(34, 24)
			At(mail, 'CENTER', -math.cos(math.rad(45)) * R * 1.09, 0) -- middle left, in line with the group finder eye
			local icon = _G.MiniMapMailIcon
			if icon then
				Put(icon, 'mailNew')
				icon:ClearAllPoints()
				icon:SetAllPoints(mail)
				icon:SetAlpha(1)
			end
		else
			At(mail, 'CENTER', -math.cos(math.rad(45)) * R * 1.09, 0)
		end
	end

	-- the zoom buttons: on the right, below the middle
	for _, spec in ipairs({
		{ _G.MinimapZoomIn, 'zoomIn', 52, 1.17 }, { _G.MinimapZoomOut, 'zoomOut', 38, 1.15 },
	}) do
		local button, name, angle, k = unpack(spec)
		if button then
			local on = show and ns.Flag('zoom')
			Quiet(button, on)
			if on then
				local texture, w, h = Art(button, name)
				button:SetSize(w + 8, h + 8) -- a little room to click
				texture:ClearAllPoints()
				texture:SetSize(w, h)
				texture:SetPoint('CENTER')
				texture:Show()
				At(button, 'CENTER', math.cos(math.rad(angle)) * R * k, -math.sin(math.rad(angle)) * R * k)
			else
				At(button, 'CENTER', math.cos(math.rad(angle)) * R * k, -math.sin(math.rad(angle)) * R * k)
				if art[button] then
					art[button]:Hide()
				end
			end
		end
	end

	-- the difficulty badge: a banner hanging from the header, right of the middle (its top goes behind the header)
	local frame2 = Badge()
	frame2:SetSize(36, 40)
	At(frame2, 'TOP', R * 0.5, H + BADGE_TUCK)
	local mini = _G.MiniMapInstanceDifficulty
	if mini then
		mini:SetAlpha(show and ns.Flag('difficulty') and 0 or 1) -- the game's own badge goes
		if not (show and ns.Flag('difficulty')) then
			At(mini, 'BOTTOM', R * 0.5, R * 0.87 + 4)
		end
	end
	local guild = _G.GuildInstanceDifficulty
	if guild then
		guild:SetAlpha(show and ns.Flag('difficulty') and 0 or 1)
	end
	UpdateBadge()
	OrderHall(R, show)

	-- the group finder eye, at the lower left
	local eye = _G.QueueStatusMinimapButton
	if eye then
		local on = show and ns.Flag('lfg')
		Quiet1(_G.QueueStatusMinimapButtonBorder, on)
		if eye.Eye then
			Quiet1(eye.Eye, on)
		end
		if on then
			eye:SetSize(34, 34)
			At(eye, 'CENTER', -math.cos(math.rad(45)) * R * 1.09, -math.sin(math.rad(45)) * R * 1.09)
			-- the moving eye under, the ring over it
			local ring = Art(eye, 'lfgRing')
			ring:Show()
			if not eye.apakEye and ns.CreateEye then
				eye.apakEye = ns.CreateEye(eye, 'BACKGROUND', 5)
			end
			if eye.apakEye then
				eye.apakEye.texture:ClearAllPoints()
				eye.apakEye.texture:SetPoint('CENTER')
				eye.apakEye.texture:SetSize(28, 28)
				eye.apakEye.texture:Show()
				eye.apakEye.driver:Show()
			end
		else
			At(eye, 'CENTER', -math.cos(math.rad(45)) * R * 1.09, -math.sin(math.rad(45)) * R * 1.09)
			if art[eye] then
				art[eye]:Hide()
			end
			if eye.apakEye then
				eye.apakEye.texture:Hide()
				eye.apakEye.driver:Hide()
			end
		end
	end

	-- the icon grabber under the map
	if ns.ApplyGrabber then
		ns.ApplyGrabber()
	end
end

-- The game puts the tracking picture back when the tracking changes: hidden again.
if _G.MiniMapTracking_Update then
	hooksecurefunc('MiniMapTracking_Update', function()
		if ns.Flag('parts') and ns.Flag('tracking') then
			Quiet1(_G.MiniMapTrackingIcon, true)
			ns.HideOtherRegions()
		end
	end)
end

local events = CreateFrame('Frame')
for _, event in ipairs({ 'PLAYER_ENTERING_WORLD', 'ZONE_CHANGED', 'ZONE_CHANGED_INDOORS', 'ZONE_CHANGED_NEW_AREA',
	'CALENDAR_UPDATE_PENDING_INVITES', 'UPDATE_INSTANCE_INFO', 'PLAYER_DIFFICULTY_CHANGED', 'GROUP_ROSTER_UPDATE' }) do
	events:RegisterEvent(event)
end
events:SetScript('OnEvent', function(_, event)
	if event == 'CALENDAR_UPDATE_PENDING_INVITES' then
		if _G.GameTimeFrame and art[_G.GameTimeFrame] and ns.Flag('calendar') then
			Calendar(_G.GameTimeFrame)
		end
	elseif event == 'UPDATE_INSTANCE_INFO' or event == 'PLAYER_DIFFICULTY_CHANGED' or event == 'GROUP_ROSTER_UPDATE' then
		UpdateBadge()
	else
		ZoneText()
		UpdateBadge()
	end
end)
