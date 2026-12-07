--[[ The bags and the micro menu (artboard "Action Bars": "inventory Button" and "Micromenu icons").
The game's own buttons get the mockup's pictures and a place at the bottom right of the screen:
- the micro menu: 11 buttons in a row, the first (the character) keeps the portrait;
- the bags: the big backpack (look A or B), an arrow that opens / closes the row of the four
  small bags, which get a round border.
Nothing is replaced: clicks, tooltips and cooldowns stay the game's. These buttons are not
protected, so this works in combat too. --]]

local _, ns = ...
local Menu = ns.Menu
local Media = ns.Media

local MICRO = {
	'CharacterMicroButton', 'SpellbookMicroButton', 'TalentMicroButton', 'AchievementMicroButton',
	'QuestLogMicroButton', 'GuildMicroButton', 'LFDMicroButton', 'CollectionsMicroButton',
	'EJMicroButton', 'StoreMicroButton', 'MainMenuMicroButton',
}
-- The art of each (the character button keeps its portrait on the button background).
local ICON = {
	false, 'spellbook', 'talents', 'achiev', 'quest', 'social', 'grpfinder', 'collections',
	'dungjournal', 'store', 'mainmenu',
}
local MICRO_HEIGHT = 37.4 -- px at 100 % (85 % of the 44 it was: that is the new 100 %); the width follows the background (46 x 66)
local BIG_WIDTH = 44 -- both big bags are as wide as this (the backpack is a little taller)
local SMALL = 30
local GAP = 3
local PRESS = 1 -- how far a pressed micro button sinks (down and right)
local SHADE = 0.6 -- the portrait and the guild crest of a pressed button (they have no dark picture of their own)

local skinned = {}
-- Dressing the micro menu changes the game's own buttons (size, places, pictures, the connection bar), so the
-- setting is read once, when the game loads: on or off, it takes a /reload. Nothing of the game's is touched
-- while it is off.
local MICRO_ON = ns.db.micro and true or false
local BAGS_ON = ns.db.bags and true or false -- (the same for the bags: read once, a /reload)
function ns.TestMicroDressed(on) -- (for the simulator: the settings are only read at load)
	MICRO_ON = on
end
function ns.TestBagsDressed(on)
	BAGS_ON = on
end

-- A piece on a texture: the art only when `trim` (its room of transparent texels is cut off).
local function Put(texture, piece, trim)
	local l, r, t, b = piece[1], piece[2], piece[3], piece[4]
	if trim then
		local dx, dy = (r - l) / piece[5] * Menu.pad, (b - t) / piece[6] * Menu.pad
		l, r, t, b = l + dx, r - dx, t + dy, b - dy
	end
	texture:SetTexture(Media.Menu)
	texture:SetTexCoord(l, r, t, b)
end

-- A piece's size without its room.
local function Size(piece)
	return piece[5] - 2 * Menu.pad, piece[6] - 2 * Menu.pad
end

-- Hides a game texture without removing it (the game sets them again now and then).
local function Quiet(texture)
	if texture then
		texture:SetAlpha(0)
	end
end

-- A button is "pressed" while the mouse holds it down, and while its window is open (the game keeps it pushed).
local function Pressed(button)
	if not button:IsEnabled() then
		return false
	end
	return (button.apakDown or button:GetButtonState() == 'PUSHED') and true or false
end

-- The pressed look: the light icon turns dark and everything that is drawn on the button sinks 1 down and 1 right.
-- Only the pictures move: the button itself (and so the place that answers to the mouse) stays.
local function Press(button)
	if not (MICRO_ON and button.apakBack) then
		return
	end
	local down = Pressed(button)
	local x, y = down and PRESS or 0, down and -PRESS or 0
	local function Cover(texture)
		texture:ClearAllPoints()
		texture:SetPoint('TOPLEFT', button, 'TOPLEFT', x, y)
		texture:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', x, y)
	end
	Cover(button.apakBack)
	for _, dark in ipairs(button.apakDark) do
		Cover(dark)
	end
	if button.apakArt then
		Put(button.apakArt, Menu['micro_' .. (down and 'dark' or 'light') .. '_' .. button.apakIconName], true)
		button.apakArt:ClearAllPoints()
		button.apakArt:SetPoint('CENTER', button, 'CENTER', x, y)
	end
	local portrait = button.apakPortrait
	if portrait then
		portrait:ClearAllPoints()
		portrait:SetPoint('CENTER', button, 'CENTER', x, y)
		portrait:SetVertexColor(down and SHADE or 1, down and SHADE or 1, down and SHADE or 1)
	end
	if button == _G.GuildMicroButton then -- (the crest hangs from the icon, so it moves with it; its colours are the guild's)
		local tabard = _G.GuildMicroButtonTabard
		if tabard and tabard.emblem then
			tabard.emblem:SetAlpha(down and SHADE or 1)
		end
	end
	if button.apakLatency then
		local inset = button:GetWidth() * 0.12
		button.apakLatency:ClearAllPoints()
		button.apakLatency:SetPoint('BOTTOMLEFT', button, 'BOTTOMLEFT', inset + x, y) -- flush with the bottom of the button
		button.apakLatency:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', -inset + x, y)
	end
end

local QuietFlash, GlowOn -- (defined below, with the pulse)

local function SkinMicro(button, index)
	if skinned[button] then
		return
	end
	skinned[button] = true
	Quiet(button:GetNormalTexture())
	Quiet(button:GetPushedTexture())
	Quiet(button:GetDisabledTexture())
	Quiet(button:GetHighlightTexture())
	-- Already pulsing when we dress it (news that came before this loaded): ours takes over.
	local flash = button.Flash or _G[(button:GetName() or '') .. 'Flash']
	local pulsing = flash and flash.IsShown and flash:IsShown()
	QuietFlash(button)
	if pulsing then
		skinned[button] = true
		GlowOn(button)
	end
	button.apakBack = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
	button.apakBack:SetAllPoints()
	-- Two black copies of the background over it make it darker (the setting is their opacity).
	button.apakDark = {}
	for copy = 1, 2 do
		local dark = button:CreateTexture(nil, 'BACKGROUND', nil, 0)
		dark:SetAllPoints()
		dark:SetVertexColor(0, 0, 0)
		button.apakDark[copy] = dark
	end
	if ICON[index] then
		button.apakArt = button:CreateTexture(nil, 'ARTWORK', nil, 1)
		button.apakIconName = ICON[index]
	end
	local function Refresh()
		Press(button)
	end
	button.apakRefresh = Refresh
	button:HookScript('OnMouseDown', function()
		button.apakDown = true
		Refresh()
	end)
	button:HookScript('OnMouseUp', function()
		button.apakDown = false
		Refresh()
		if _G.C_Timer then -- (once more a frame later: the game may let go of the button after us)
			_G.C_Timer.After(0, Refresh)
		end
	end)
	button:HookScript('OnHide', function()
		button.apakDown = false
	end)
	button:HookScript('OnShow', Refresh)
	-- The game pushes a button in while its window is open, and lets it go when it closes.
	if button.SetButtonState then
		hooksecurefunc(button, 'SetButtonState', Refresh)
	end
	if index == 1 then
		local portrait = _G.MicroButtonPortrait
		if portrait then
			button.apakPortrait = portrait
		end
	end
end

-- The guild button with a guild: the game draws a banner (the guild's tabard, 28 x 58, a background and the crest)
-- from the button's top left corner, made for its own tall button; on our button it stood low and half off the screen.
-- Our button already has a banner icon: that stays, and only the CREST goes on it, centred, as big as the icon
-- allows (a square that fits its width and its height). The game's own banner picture is not shown.
local function GuildTabard()
	local tabard, button = _G.GuildMicroButtonTabard, _G.GuildMicroButton
	if not (MICRO_ON and tabard and button) then
		return
	end
	tabard:SetScale(1)
	tabard:ClearAllPoints()
	tabard:SetAllPoints(button)
	tabard:SetAlpha(1)
	if tabard.background then
		tabard.background:SetAlpha(0)
	end
	local art, crest = button.apakArt, tabard.emblem
	if crest and art then
		local size = math.min(art:GetWidth(), art:GetHeight())
		crest:ClearAllPoints()
		crest:SetPoint('CENTER', art, 'CENTER', 0, 0)
		crest:SetSize(size, size)
	end
end

------------------------------------------------------------------------ hints (the yellow panels) and the pulse

-- The game's hint panels ("You have unspent Talent points.") hang from the top of the game's own button, which is a
-- much taller frame than ours: the arrow ended up on the icon. Each panel is put again so that the tip of its arrow
-- touches the top of our button.
local ALERTS = {
	'CharacterMicroButtonAlert', 'SpellbookMicroButtonAlert', 'TalentMicroButtonAlert', 'AchievementMicroButtonAlert',
	'QuestLogMicroButtonAlert', 'GuildMicroButtonAlert', 'LFDMicroButtonAlert', 'CollectionsMicroButtonAlert',
	'EJMicroButtonAlert', 'StoreMicroButtonAlert', 'MainMenuMicroButtonAlert',
}
local fixing = false
local function FixAlert(alert)
	if not MICRO_ON or fixing then
		return
	end
	local name = alert:GetName()
	local button = name and _G[name:gsub('Alert$', '')]
	if not (button and button:IsShown()) then
		return
	end
	fixing = true -- (setting the points must not start this again)
	alert:ClearAllPoints()
	alert:SetPoint('BOTTOM', button, 'TOP', 0, 0)
	-- How far the arrow hangs under the panel: measured, so it follows whatever the game draws.
	local hang = 18
	local arrow = alert.Arrow
	if arrow and arrow.GetBottom and alert:GetBottom() and arrow:GetBottom() then
		hang = math.max(0, alert:GetBottom() - arrow:GetBottom())
	end
	alert:ClearAllPoints()
	alert:SetPoint('BOTTOM', button, 'TOP', 0, hang + 2)
	fixing = false
end

local alertsHooked = false
local function Alerts()
	if not MICRO_ON then
		return
	end
	for _, name in ipairs(ALERTS) do
		local alert = _G[name]
		if alert then
			if not alertsHooked and alert.HookScript then
				alert:HookScript('OnShow', FixAlert)
			end
			if alert:IsShown() then
				FixAlert(alert)
			end
		end
	end
	alertsHooked = true
end

-- The pulse of a button that has news (the game flashes a picture sized for its own button): a gold border that
-- pulses, on our button. It follows the game's own calls, so it ends when the game ends it.
local GOLD = { 1, 0.82, 0.1 }
local function GlowOf(button)
	if button.apakGlow then
		return button.apakGlow
	end
	local glow = CreateFrame('Frame', nil, button)
	glow:SetAllPoints()
	glow:SetFrameLevel(button:GetFrameLevel() + 3)
	glow:EnableMouse(false)
	glow:Hide()
	-- Two rings: a sharp line on the edge and a soft one outside it.
	for ring = 1, 2 do
		local thick = ring == 1 and 1.5 or 2.5
		local push = ring == 1 and 0 or 1.5
		local alpha = ring == 1 and 1 or 0.35
		local function Edge(a, ax, ay, b, bx, by, w, h)
			local edge = glow:CreateTexture(nil, 'OVERLAY', nil, 4)
			edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], alpha)
			edge:SetPoint(a, glow, a, ax, ay)
			edge:SetPoint(b, glow, b, bx, by)
			if w then edge:SetWidth(w) end
			if h then edge:SetHeight(h) end
		end
		Edge('TOPLEFT', -push, push, 'TOPRIGHT', push, push, nil, thick)
		Edge('BOTTOMLEFT', -push, -push, 'BOTTOMRIGHT', push, -push, nil, thick)
		Edge('TOPLEFT', -push, push, 'BOTTOMLEFT', -push, -push, thick, nil)
		Edge('TOPRIGHT', push, push, 'BOTTOMRIGHT', push, -push, thick, nil)
	end
	local group = glow:CreateAnimationGroup()
	group:SetLooping('BOUNCE')
	local fade = group:CreateAnimation('Alpha')
	fade:SetDuration(0.7)
	fade:SetOrder(1)
	if fade.SetFromAlpha then
		fade:SetFromAlpha(1)
		fade:SetToAlpha(0.25)
	else
		fade:SetChange(-0.75)
	end
	glow.group = group
	button.apakGlow = glow
	return glow
end

function GlowOn(button, duration)
	if not (MICRO_ON and button and skinned[button]) then
		return
	end
	local glow = GlowOf(button)
	glow.token = (glow.token or 0) + 1
	glow:Show()
	glow.group:Play()
	local token = glow.token
	if duration and duration > 0 and _G.C_Timer then
		_G.C_Timer.After(duration, function()
			if glow.token == token then
				glow.group:Stop()
				glow:Hide()
			end
		end)
	end
end

local function GlowOff(button)
	local glow = button and button.apakGlow
	if glow then
		glow.token = (glow.token or 0) + 1
		glow.group:Stop()
		glow:Hide()
	end
end

-- The game's own flash picture is not wanted (ours is the pulse).
function QuietFlash(button)
	local flash = button.Flash or _G[(button:GetName() or '') .. 'Flash']
	if flash and flash.SetTexture and not button.apakFlashQuiet then
		button.apakFlashQuiet = true
		flash:SetTexture(nil)
	end
end

if _G.MicroButtonPulse then
	hooksecurefunc('MicroButtonPulse', function(button, duration)
		GlowOn(button, duration)
	end)
end
if _G.MicroButtonPulseStop then
	hooksecurefunc('MicroButtonPulseStop', GlowOff)
end

local function PlaceMicroButtons()
	local db = ns.db
	local height = MICRO_HEIGHT * (db.microSize or 100) / 100
	local backW, backH = Size(Menu.microBack)
	local ratio = backW / backH
	local k = height / backH -- px per texel
	local previous, used = nil, 0
	for index = #MICRO, 1, -1 do
		local button = _G[MICRO[index]]
		if button then
			if MICRO_ON then
				SkinMicro(button, index)
				button:SetSize(height * ratio, height)
				-- The game's buttons only answer to their lower part (they are drawn taller than they
				-- look): the whole picture should.
				if not button.apakInsets then
					button.apakInsets = { button:GetHitRectInsets() }
				end
				button:SetHitRectInsets(0, 0, 0, 0)
				-- Each button hangs from the screen, not from its neighbour: the game's MoveMicroButtons hangs the
				-- group finder from the guild button, and two buttons hanging from each other is an error.
				button:ClearAllPoints()
				button:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', (db.microX or -6) - used, db.microY or 4)
				used = used + button:GetWidth() + (db.microGap or 3)
				previous = button
			else
				-- Not dressed: the game's own buttons, its own size and pictures, but in the place the dressed
				-- menu would have (bottom right, X, Y, the gap), in a row.
				button:ClearAllPoints()
				button:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', (db.microX or -6) - used, db.microY or 4)
				used = used + button:GetWidth() + (db.microGap or 3)
				previous = button
			end
			if skinned[button] then
				local on = MICRO_ON
				button.apakBack:SetShown(on)
				local darkness = math.max(0, math.min(1, (db.microDark or 0) / 100))
				for _, dark in ipairs(button.apakDark) do
					dark:SetShown(on and darkness > 0)
					dark:SetAlpha(darkness)
				end
				if button.apakArt then
					button.apakArt:SetShown(on)
				end
				if not on and button.apakInsets then
					button:SetHitRectInsets(unpack(button.apakInsets))
				end
				if on then
					Put(button.apakBack, Menu.microBack, true)
					for _, dark in ipairs(button.apakDark) do
						Put(dark, Menu.microBack, true)
					end
					if button.apakArt then
						local piece = Menu['micro_dark_' .. button.apakIconName]
						local w, h = Size(piece)
						button.apakArt:SetSize(w * k, h * k)
					end
				end
				-- The game's own pictures come back when this is off.
				for _, getter in ipairs({ 'GetNormalTexture', 'GetPushedTexture', 'GetDisabledTexture', 'GetHighlightTexture' }) do
					local texture = button[getter](button)
					if texture then
						texture:SetAlpha(on and 0 or 1)
					end
				end
				if button.apakPortrait then
					local portrait = button.apakPortrait
					if on then
						portrait:SetSize(height * ratio * 0.74, height * 0.52)
					end
				end
				if on then
					Press(button) -- (places the pictures, pressed or not)
				end
			end
		end
	end
	GuildTabard()
	Alerts()
end

-- The game moves the banner back to the button's corner whenever it updates the buttons: ours again.
for _, name in ipairs({ 'UpdateMicroButtons', 'GuildMicroButton_UpdateTabard' }) do
	if _G[name] then
		hooksecurefunc(name, GuildTabard)
	end
end

-- The connection bar of the main menu button (green / yellow / red). The game's own is a frame with a picture
-- that does not scale or stay put with our button, so it is hidden and the button gets one of its own: a bar
-- along its bottom edge, coloured by the latency (green under 150 ms, yellow under 300, red above).
local latencyAge = 0
local function ColourLatency()
	local menu = _G.MainMenuMicroButton
	if not (menu and menu.apakLatency) then
		return
	end
	local ms = 0
	if _G.GetNetStats then
		local _, _, home, world = _G.GetNetStats()
		ms = math.max(home or 0, world or 0)
	end
	if ms < 150 then
		menu.apakLatency:SetColorTexture(0.1, 0.9, 0.2, 1)
	elseif ms < 300 then
		menu.apakLatency:SetColorTexture(0.95, 0.8, 0.1, 1)
	else
		menu.apakLatency:SetColorTexture(0.9, 0.15, 0.1, 1)
	end
end

local latencyTimer = CreateFrame('Frame')
latencyTimer:SetScript('OnUpdate', function(_, elapsed)
	latencyAge = latencyAge + elapsed
	if latencyAge > 5 then
		latencyAge = 0
		ColourLatency()
	end
end)

-- Everything the game draws for its connection bar: the frame and the picture (a frame or a texture, whichever
-- this client has). Hidden while ours is there, and kept hidden when the game shows it again.
local GAME_LATENCY = { 'MainMenuBarPerformanceBarFrame', 'MainMenuBarPerformanceBar', 'MainMenuBarPerformanceBarFrameButton' }
local function HideGameLatency(hide)
	for _, name in ipairs(GAME_LATENCY) do
		local object = _G[name]
		if object and (hide or object.apakHidden) then -- (never undo what was not done)
			if not object.apakHooked and object.Show then
				object.apakHooked = true
				hooksecurefunc(object, 'Show', function(self)
					if self.apakHidden then
						self:Hide()
					end
				end)
			end
			object.apakHidden = hide
			if object.SetAlpha then
				object:SetAlpha(hide and 0 or 1)
			end
			if hide and object.Hide then
				object:Hide()
			elseif not hide and object.Show then
				object:Show()
			end
		end
	end
end

local function PlaceMicro()
	PlaceMicroButtons()
	local menu = _G.MainMenuMicroButton
	if not menu then
		return
	end
	local on = MICRO_ON
	if not on and not menu.apakLatency then
		return -- off: not a thing of the game's is touched
	end
	if not menu.apakLatency then
		menu.apakLatency = menu:CreateTexture(nil, 'ARTWORK', nil, 3)
	end
	HideGameLatency(on) -- the game's own goes while ours is there
	menu.apakLatency:SetShown(on)
	if on then
		local height = MICRO_HEIGHT * (ns.db.microSize or 100) / 100
		Press(menu) -- (places the bar with the other pictures)
		menu.apakLatency:SetHeight(math.max(2, (ns.db.microSize or 100) / 100 * 3))
		ColourLatency()
	end
end

------------------------------------------------------------------------ bags

local arrow
local function Arrow()
	if arrow then
		return arrow
	end
	local pack = _G.MainMenuBarBackpackButton
	if not pack then
		return
	end
	arrow = CreateFrame('Button', nil, pack:GetParent() or UIParent)
	arrow:SetSize(14, 22)
	arrow:SetFrameLevel(pack:GetFrameLevel())
	arrow.texture = arrow:CreateTexture(nil, 'ARTWORK')
	arrow.texture:SetAllPoints()
	arrow:SetScript('OnClick', function()
		ns.db.bagsOpen = not ns.db.bagsOpen
		ns.ApplyMenu()
	end)
	return arrow
end

-- The backpack as a small bag of its own, first in the row: the game's backpack icon in a silver ring (always
-- silver), a click opens and closes the backpack. (The big bag opens all the bags.)
local backSlot
local function BackpackSlot()
	if backSlot then
		return backSlot
	end
	local pack = _G.MainMenuBarBackpackButton
	if not pack then
		return
	end
	backSlot = CreateFrame('Button', nil, pack:GetParent() or UIParent)
	backSlot:SetFrameLevel(pack:GetFrameLevel())
	backSlot.back = backSlot:CreateTexture(nil, 'BACKGROUND', nil, -1)
	backSlot.back:SetAllPoints()
	Put(backSlot.back, Menu.bagBack, true)
	backSlot.icon = backSlot:CreateTexture(nil, 'ARTWORK')
	backSlot.icon:SetPoint('CENTER')
	backSlot.icon:SetTexture([[Interface\Buttons\Button-Backpack-Up]])
	backSlot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	backSlot.ring = backSlot:CreateTexture(nil, 'OVERLAY', nil, 3)
	backSlot.ring:SetAllPoints()
	Put(backSlot.ring, Menu.bagRing_silver, true)
	backSlot:SetScript('OnClick', function()
		if _G.ToggleBackpack then
			_G.ToggleBackpack()
		end
	end)
	backSlot:SetScript('OnEnter', function(self)
		if _G.ApakUI and _G.ApakUI.OnBagHover then
			_G.ApakUI.OnBagHover(0) -- (the Bags module lights the slots of the backpack, when it is loaded)
		end
		if _G.GameTooltip then
			_G.GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
			_G.GameTooltip:SetText(_G.BACKPACK_TOOLTIP or 'Backpack')
			_G.GameTooltip:Show()
		end
	end)
	backSlot:SetScript('OnLeave', function()
		if _G.ApakUI and _G.ApakUI.OnBagHover then
			_G.ApakUI.OnBagHover(nil)
		end
		if _G.GameTooltip then
			_G.GameTooltip:Hide()
		end
	end)
	return backSlot
end

local function SkinBag(button, small)
	if not button or skinned[button] then
		return
	end
	skinned[button] = true
	Quiet(button:GetNormalTexture())
	if small then
		-- The item quality border (a green one for an uncommon bag) is the game's picture of the slot: it does not
		-- fit our ring and shows as lines inside the icon. The game shows it again whenever it updates the slot.
		local name = button:GetName()
		local border = button.IconBorder or (name and _G[name .. 'IconBorder'])
		if border then
			border:SetAlpha(0)
			if border.Hide then
				border:Hide()
			end
			if border.Show then
				hooksecurefunc(border, 'Show', function(self)
					self:Hide()
				end)
			end
		end
		button.apakBack = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
		button.apakBack:SetAllPoints()
		Put(button.apakBack, Menu.bagBack, true)
		button.apakRing = button:CreateTexture(nil, 'OVERLAY', nil, 3)
		button.apakRing:SetAllPoints()
	else
		-- A click on the big bag opens all the bags (the game's own opens the backpack only). Putting an item in
		-- it (an item on the cursor) and the modified clicks stay the game's.
		local original = button:GetScript('OnClick')
		button:SetScript('OnClick', function(self, mouse, ...)
			local modified = _G.IsShiftKeyDown() or _G.IsControlKeyDown() or _G.IsAltKeyDown()
			if _G.CursorHasItem() or modified then
				if original then
					return original(self, mouse, ...)
				end
			elseif _G.ToggleAllBags then
				_G.ToggleAllBags()
			end
		end)
	end
end

local function PlaceBags()
	local db = ns.db
	local pack = _G.MainMenuBarBackpackButton
	if not pack then
		return
	end
	if not BAGS_ON then
		-- Not dressed: the game's own bags (its size and pictures), but where the dressed bags would be: the
		-- backpack at the corner (bags X, Y), the small bags in a row to its left. Nothing else of the game's is touched.
		pack:ClearAllPoints()
		pack:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', db.bagsX or -6, db.bagsY or 52)
		local before = pack
		for index = 0, 3 do
			local bag = _G['CharacterBag' .. index .. 'Slot']
			if bag then
				bag:ClearAllPoints()
				bag:SetPoint('RIGHT', before, 'LEFT', -GAP, 0)
				before = bag
			end
		end
		return
	end
	local arrowButton = Arrow()
	for index = 0, 3 do
		local bag = _G['CharacterBag' .. index .. 'Slot']
		if bag then
			SkinBag(bag, true)
			Put(bag.apakRing, Menu['bagRing_' .. (db.bagMetal == 'silver' and 'silver' or 'gold')], true)
		end
	end
	SkinBag(pack, false)
	local scale = (db.bagsSize or 100) / 100
	local piece = Menu['bag_' .. (db.bagStyle == 'B' and 'satchel' or 'bpack') .. '_' .. (db.bagMetal == 'silver' and 'silver' or 'gold')]
	local pieceW, pieceH = Size(piece)
	local wide = BIG_WIDTH * scale
	pack:SetSize(wide, wide * pieceH / pieceW)
	pack:ClearAllPoints()
	pack:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', db.bagsX or -6, db.bagsY or 52)
	local count = _G.MainMenuBarBackpackButtonCount -- the number of free slots
	if count then
		count:ClearAllPoints()
		count:SetPoint('BOTTOMRIGHT', pack, 'BOTTOMRIGHT', -4 * scale, 4 * scale)
	end
	local icon = _G.MainMenuBarBackpackButtonIconTexture
	if icon then
		Put(icon, piece, true)
		icon:ClearAllPoints()
		icon:SetAllPoints(pack)
	end
	arrowButton:SetSize(14 * scale, 22 * scale)
	arrowButton:ClearAllPoints()
	arrowButton:SetPoint('RIGHT', pack, 'LEFT', -GAP, 0)
	Put(arrowButton.texture, db.bagsOpen and Menu.arrowOpen or Menu.arrowClosed)
	arrowButton:Show()
	local previous = arrowButton
	local slot = BackpackSlot()
	if slot then
		slot:SetSize(SMALL * scale, SMALL * scale)
		slot:ClearAllPoints()
		slot:SetPoint('RIGHT', previous, 'LEFT', -GAP, 0)
		slot:SetShown(db.bagsOpen and true or false)
		slot.icon:SetSize(SMALL * scale * 0.82, SMALL * scale * 0.82)
		previous = slot
	end
	for index = 0, 3 do
		local bag = _G['CharacterBag' .. index .. 'Slot']
		if bag then
			bag:SetSize(SMALL * scale, SMALL * scale)
			bag:ClearAllPoints()
			bag:SetPoint('RIGHT', previous, 'LEFT', -GAP, 0)
			bag:SetShown(db.bagsOpen and true or false)
			-- The bag's picture sits inside the border.
			local bagIcon = _G['CharacterBag' .. index .. 'SlotIconTexture']
			if bagIcon then
				bagIcon:ClearAllPoints()
				bagIcon:SetPoint('CENTER')
				bagIcon:SetSize(SMALL * scale * 0.82, SMALL * scale * 0.82)
				bagIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			end
			previous = bag
		end
	end
end

--- Dresses the bags and the micro menu after a setting changed.
function ns.ApplyMenu()
	if not Menu then
		return
	end
	PlaceMicro()
	PlaceBags()
end

-- The game moves the micro menu now and then (a vehicle, a pet battle): ours goes back.
if _G.MoveMicroButtons then
	hooksecurefunc('MoveMicroButtons', function()
		PlaceMicro()
	end)
end
if _G.UpdateMicroButtonsParent then
	hooksecurefunc('UpdateMicroButtonsParent', function()
		PlaceMicro()
	end)
end
if _G.UpdateMicroButtons then
	hooksecurefunc('UpdateMicroButtons', function()
		for _, button in pairs(MICRO) do
			local frame = _G[button]
			if frame and frame.apakRefresh then
				frame.apakRefresh()
			end
		end
	end)
end

ns.ApplyMenu()
