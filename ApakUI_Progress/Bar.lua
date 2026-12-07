--[[ A progress bar.

One plate, three fills (the empty colour, the bonus, the value) and thin black lines that cut the fills into segments.
That is about twenty textures for a bar of twenty segments (the game's way is two status bars a segment). The
fills are plain textures cut to a width, with the picture cut with them so it does not stretch.
A bar draws only when it is told to (Bar:Update): the events only mark it as needing that (see Main.lua). --]]

local _, ns = ...
local Core = ApakUI
local Modes = ns.Modes

local Bar = {}
Bar.__index = Bar
ns.Bar = Bar

local PLATE = { 0, 0, 0, 1 }
local PLATE_UNLOCKED = { 0.2, 0.35, 0.6, 1 } -- while the frames are unlocked: the bar can be dragged

-- Building ------------------------------------------------------------------------------

--- A bar for the settings `db` that can show `modes` (a list of mode names).
function Bar.New(key, db, modes)
	local bar = setmetatable({ key = key, db = db, modes = modes, dividers = {}, out = {} }, Bar)
	local frame = CreateFrame('Frame', nil, UIParent)
	frame:SetFrameStrata('BACKGROUND')
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	bar.frame = frame
	-- A new screen size or UI scale: the place is worked out again, so the bar stays inside the screen.
	frame:RegisterEvent('DISPLAY_SIZE_CHANGED')
	frame:RegisterEvent('UI_SCALE_CHANGED')
	frame:SetScript('OnEvent', function() bar:Place() end)

	bar.plate = frame:CreateTexture(nil, 'BACKGROUND')
	bar.plate:SetAllPoints()
	bar.plate:SetColorTexture(unpack(PLATE))
	bar.track = frame:CreateTexture(nil, 'ARTWORK', nil, 0) -- the bar when it is empty
	bar.bonus = frame:CreateTexture(nil, 'ARTWORK', nil, 1)
	bar.value = frame:CreateTexture(nil, 'ARTWORK', nil, 2)

	-- A button over all of it: a click changes the mode, the mouse over shows the text and the full opacity, a drag
	-- (only while unlocked) moves the bar.
	local click = CreateFrame('Button', nil, frame)
	click:SetAllPoints()
	click:SetFrameStrata('LOW')
	click:RegisterForClicks('AnyUp')
	click:RegisterForDrag('LeftButton')
	click:SetScript('OnClick', function() bar:NextMode() end)
	click:SetScript('OnEnter', function() bar:SetHover(true) end)
	click:SetScript('OnLeave', function() bar:SetHover(false) end)
	click:SetScript('OnDragStart', function()
		if ns.unlocked then
			frame:StartMoving()
		end
	end)
	click:SetScript('OnDragStop', function() bar:Dropped() end)
	bar.click = click

	bar.text = click:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	bar.text:SetPoint('CENTER')
	local _, size, flags = bar.text:GetFont()
	bar.fontSize, bar.fontFlags = size, flags

	bar:Apply()
	return bar
end

--- Everything from the settings: size, place, pictures, text. (A change of a setting comes here.)
function Bar:Apply()
	self:Layout()
	self:Place()
	self:ApplyMedia()
	self:ApplyAlpha()
	self.plate:SetColorTexture(unpack(ns.unlocked and PLATE_UNLOCKED or PLATE))
	self:Update()
end

-- The width of the bar and the segments: the whole bar is `width`, `n` segments with `spacing` between them.
-- A segment is never thinner than a pixel (a narrow bar gets fewer of them).
function Bar:Layout()
	local db, frame = self.db, self.frame
	local pad, spacing = db.padding, db.spacing
	local width, height = math.max(1, db.width), math.max(1, db.height)
	local n = math.max(1, math.floor(db.segments + 0.5))
	if n > 1 then
		n = math.max(1, math.min(n, math.floor((width + spacing) / (1 + spacing))))
	end
	self.width, self.n, self.segment = width, n, (width - spacing * (n - 1)) / n
	self.fill = nil -- (the fills are cut again)

	frame:SetSize(width + 2 * pad, height + 2 * pad)
	frame:SetScale(db.scale > 0 and db.scale or 1)
	for _, texture in ipairs({ self.track, self.bonus, self.value }) do
		texture:ClearAllPoints()
		texture:SetPoint('TOPLEFT', pad, -pad)
		texture:SetPoint('BOTTOMLEFT', pad, pad)
	end
	self.track:SetWidth(width)

	-- The lines between the segments (made once, then only moved and shown).
	for index = 1, math.max(n - 1, #self.dividers) do
		local line = self.dividers[index]
		if index < n and spacing > 0 then
			if not line then
				line = frame:CreateTexture(nil, 'ARTWORK', nil, 3)
				line:SetColorTexture(0, 0, 0, 1)
				self.dividers[index] = line
			end
			line:ClearAllPoints()
			line:SetPoint('TOPLEFT', pad + index * self.segment + (index - 1) * spacing, -pad)
			line:SetPoint('BOTTOMLEFT', pad + index * self.segment + (index - 1) * spacing, pad)
			line:SetWidth(spacing)
			line:Show()
		elseif line then
			line:Hide()
		end
	end
end

-- The offset (px) that keeps a bar of `size` px wholly on a screen of `screen` px, when it hangs from the point at
-- `fraction` (0 = left / bottom edge, 0.5 = middle, 1 = right / top edge) of the screen. A bar bigger than the screen
-- is centred on it.
local function Inside(offset, size, screen, fraction)
	local room = screen - size
	if room <= 0 then
		return (0.5 - fraction) * room
	end
	return math.max(-fraction * room, math.min((1 - fraction) * room, offset))
end

--- Where the bar stands: its point on the same point of the screen, the offset in screen px.
-- Always inside the screen: a saved place from a bigger screen (or UI scale) is drawn at the nearest place that fits,
-- and the setting itself is left as it is, so the bar goes back when the screen is big enough again.
function Bar:Place()
	local db, frame = self.db, self.frame
	local scale = db.scale > 0 and db.scale or 1
	local point = db.point or 'TOP'
	local fx = point:find('LEFT') and 0 or point:find('RIGHT') and 1 or 0.5
	local fy = point:find('BOTTOM') and 0 or point:find('TOP') and 1 or 0.5
	local width, height = (frame:GetWidth() or 0) * scale, (frame:GetHeight() or 0) * scale
	local x = Inside(db.x, width, UIParent:GetWidth(), fx)
	local y = Inside(db.y, height, UIParent:GetHeight(), fy)
	frame:ClearAllPoints()
	frame:SetPoint(point, UIParent, point, x / scale, y / scale)
end

function Bar:ApplyMedia()
	local path = ns.MediaPath('statusbar', self.db.texture)
	for _, texture in ipairs({ self.track, self.bonus, self.value }) do
		texture:SetTexture(path)
	end
	self.text:SetFont(ns.MediaPath('font', self.db.font), self.fontSize, self.fontFlags)
	self.fill = nil -- (the widths and the pictures' cut are made again)
end

function Bar:ApplyAlpha()
	local db = self.db
	self.frame:SetAlpha(self.hover and db.opacity or db.opacity * db.fade)
end

function Bar:SetHover(on)
	self.hover = on
	self:ApplyAlpha()
	self.text:SetShown(on or self.db.alwaysText)
end

--- After a drag: the settings get where the bar was dropped.
function Bar:Dropped()
	local frame, db = self.frame, self.db
	frame:StopMovingOrSizing()
	local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
	if left then
		left, right, bottom, top = left * ratio, right * ratio, bottom * ratio, top * ratio
		local point = db.point
		local function At(width, height)
			return (point:find('LEFT') and 0) or (point:find('RIGHT') and width) or width / 2,
				(point:find('BOTTOM') and 0) or (point:find('TOP') and height) or height / 2
		end
		local fx, fy = At(right - left, top - bottom)
		local ux, uy = At(UIParent:GetWidth(), UIParent:GetHeight())
		db.x, db.y = math.floor(left + fx - ux + 0.5), math.floor(bottom + fy - uy + 0.5)
	end
	self:Place()
	if ns.OnDropped then
		ns.OnDropped(self) -- (the settings window shows the new numbers)
	end
end

-- Modes ---------------------------------------------------------------------------------

--- The mode the bar shows now: the one that is active (the last of the list first) when it switches by itself,
-- else the one it was left on.
function Bar:ResolveMode()
	local modes, db = self.modes, self.db
	if #modes > 1 then
		if db.auto then
			for index = #modes, 1, -1 do
				if Modes[modes[index]].active() then
					return modes[index]
				end
			end
		else
			for _, mode in ipairs(modes) do
				if mode == db.mode then
					return mode
				end
			end
		end
	end
	return modes[1]
end

--- A click: the next mode. A bar that switches by itself stops doing that (or the click would do nothing).
function Bar:NextMode()
	local modes = self.modes
	if #modes < 2 then
		return
	end
	local current = self.mode
	for index, mode in ipairs(modes) do
		if mode == current then
			self.db.mode = modes[index % #modes + 1]
			break
		end
	end
	self.db.auto = false
	self:Update()
end

-- Drawing -------------------------------------------------------------------------------

-- The width a part of the bar has when `fraction` of it is filled: the segments before the one it ends in are full,
-- that one is filled by its share (so a bar cut in segments fills segment by segment, gaps not counted).
local function Width(self, fraction)
	local n, segment, spacing = self.n, self.segment, self.db.spacing
	if n == 1 then
		return fraction * self.width
	end
	local position = fraction * n
	local whole = math.floor(position)
	if whole >= n then
		return self.width
	end
	return whole * (segment + spacing) + (position - whole) * segment
end

local function Fill(self, texture, fraction)
	local width = Width(self, fraction)
	if width < 0.5 then
		texture:Hide()
		return
	end
	texture:SetWidth(width)
	texture:SetTexCoord(0, width / self.width, 0, 1)
	texture:Show()
end

local buffer = {}

local function Number(value, compress)
	local format = compress and _G.AbbreviateLargeNumbers or _G.BreakUpLargeNumbers
	return format and format(value) or tostring(math.floor(value))
end

--- The text: label, value / max, what is left, the bonus, the percent, as far as the settings show them.
local function BuildText(self, out, value, max)
	local display, compress = self.db.display, self.db.compress
	local label = out.label
	if out.empty then
		return label or ''
	end
	local count = 0
	local function Add(text)
		count = count + 1
		buffer[count] = text
	end
	if label and display.label then
		Add(label .. ':')
	end
	if display.value then
		Add(display.max and (Number(value, compress) .. ' / ' .. Number(max, compress)) or Number(value, compress))
	end
	if display.remaining and value < max then
		Add('-' .. Number(max - value, compress))
	end
	if out.bonus > 0 and display.bonus then
		Add('(+' .. Number(out.bonus, compress) .. ')')
	end
	if out.note and display.label then
		Add('(' .. out.note .. ')')
	end
	if display.percent and max ~= 0 then
		Add(string.format('%.1f%%', value / max * 100))
	end
	return table.concat(buffer, ' ', 1, count)
end

--- Reads what the mode has now and draws it.
function Bar:Update()
	local mode = self:ResolveMode()
	self.mode = mode
	local out = self.out
	Modes[mode].read(out)

	local max = math.max(tonumber(out.max) or 0, 1)
	local value = math.min(math.max(tonumber(out.value) or 0, 0), max)
	local bonus = tonumber(out.bonus) or 0
	out.bonus = bonus

	local color, bonusColor = out.color, out.bonusColor
	local r, g, b, a = color.r, color.g, color.b, color.a or 1
	self.value:SetVertexColor(r, g, b, a)
	self.track:SetVertexColor(r / 2, g / 2, b / 2, a / 2)
	if bonusColor then
		self.bonus:SetVertexColor(bonusColor.r, bonusColor.g, bonusColor.b, bonusColor.a or 1)
	end

	-- (the fills are cut only when what they show changed)
	local fill = self.fill
	local bonusTo = (out.bonusFill and bonus > 0 and bonusColor) and math.min(value + bonus, max) or 0
	if not fill or fill.value ~= value or fill.max ~= max or fill.bonusTo ~= bonusTo then
		fill = fill or {}
		fill.value, fill.max, fill.bonusTo = value, max, bonusTo
		self.fill = fill
		Fill(self, self.value, value / max)
		Fill(self, self.bonus, bonusTo / max)
		Fill(self, self.track, 1)
	end
	self.text:SetText(BuildText(self, out, value, max))
	self.text:SetShown(self.hover or self.db.alwaysText)
end
