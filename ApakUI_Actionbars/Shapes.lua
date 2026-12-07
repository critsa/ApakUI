--[[ Plain shapes for the action buttons and the bar frames (the Unit Frames 03 look).

Everything here is plain colour lines and rectangles; only the four corners are a picture, because 7.3.5 can neither round
nor cut a plain colour. A corner is either a "radius" (a quarter circle) or a "bevel" (a 45 degree cut) of a whole number of
px (0 = square). The pictures are in Media (made by _ApakUI_Tools/make_actionbar_shapes.py), white, coloured by the game.

  Mask    four pieces laid over a picture's square corners, in the dark of the bar: the picture looks rounded / cut
  Border  an outline of plain lines with a corner tile at each corner (1.5 px at a 36 px button, scaled with the button)
  Fill    a filled rounded / cut rectangle (the bar frame's background): three plain rectangles and four corner pieces
--]]

local _, ns = ...

local MEDIA = [[Interface\AddOns\ApakUI_Actionbars\Media\]]
local Shapes = {}
ns.Shapes = Shapes

local CORNER, FILL, RING, BEVEL = MEDIA .. 'Corner', MEDIA .. 'Fill', MEDIA .. 'Ring', MEDIA .. 'Bevel'
local THICK = 1.5                -- the outline's width, px at a 36 px button
local BEVEL_SIDE = 1.5 * THICK   -- the bevel tile is this much bigger than the cut (see make_actionbar_shapes.py)
local POINTS = { 'TOPLEFT', 'TOPRIGHT', 'BOTTOMLEFT', 'BOTTOMRIGHT' }
Shapes.THICK = THICK

--- A corner size as a whole number of px, 0 to 16.
function Shapes.Whole(size)
	return math.max(0, math.min(16, math.floor((size or 0) + 0.5)))
end

--- Texture coordinates of tile (col, row) of a cols x rows sheet, flipped for corner `i` (1 top left, 2 top right,
-- 3 bottom left, 4 bottom right): the sheets hold the top left corner.
local function Coords(col, row, cols, rows, i)
	local u0, u1, v0, v1 = col / cols, (col + 1) / cols, row / rows, (row + 1) / rows
	if i % 2 == 0 then
		u0, u1 = u1, u0
	end
	if i > 2 then
		v0, v1 = v1, v0
	end
	return u0, u1, v0, v1
end

local function Colour(c, a)
	return c[1] or c.r, c[2] or c.g, c[3] or c.b, a or c[4] or 1
end

--- An empty-button picture (wings / alliance / horde, a piece of Buttons.tga) laid inside the outline of `box`, like an
-- icon: the picture's own square rim is cropped away (RIM texels each side), so only the middle shows and the corner
-- mask / outline can give it the rounded or cut shape.
local RIM = 5
function Shapes.Plate(texture, name, box, line)
	local piece = ns.Atlas[name]
	local du, dv = (piece[2] - piece[1]) / piece[5], (piece[4] - piece[3]) / piece[6]
	texture:SetTexture(ns.Media.Buttons)
	texture:SetTexCoord(piece[1] + du * RIM, piece[2] - du * RIM, piece[3] + dv * RIM, piece[4] - dv * RIM)
	texture:ClearAllPoints()
	texture:SetPoint('TOPLEFT', box, 'TOPLEFT', line, -line)
	texture:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', -line, line)
end

-- Mask ---------------------------------------------------------------------------------
local Mask = {}
Mask.__index = Mask

function Shapes.Mask(parent, layer, sublevel)
	local mask = setmetatable({ shown = true, size = 0, pieces = {} }, Mask)
	for i = 1, 4 do
		local texture = parent:CreateTexture(nil, layer or 'OVERLAY', nil, sublevel or 0)
		texture:SetTexture(CORNER)
		mask.pieces[i] = texture
	end
	return mask
end

--- `box`: the picture the corners are laid over; `size`: the leg / radius of what is cut away, px (may be a fraction).
function Mask:Set(box, style, size, color)
	self.size = size
	local column = style == 'bevel' and 1 or 0
	local r, g, b, a = Colour(color)
	for i, texture in ipairs(self.pieces) do
		texture:SetTexCoord(Coords(column, 0, 2, 1, i))
		texture:ClearAllPoints()
		texture:SetPoint(POINTS[i], box, POINTS[i])
		texture:SetSize(math.max(size, 0.01), math.max(size, 0.01))
		texture:SetVertexColor(r, g, b, a)
		texture:SetShown(self.shown and size > 0.05)
	end
end

function Mask:SetShown(shown)
	shown = shown and true or false
	if shown == self.shown then
		return -- (Set shows the pieces by itself when the size changes)
	end
	self.shown = shown
	for _, texture in ipairs(self.pieces) do
		texture:SetShown(self.shown and self.size > 0.05)
	end
end
function Mask:Show() self:SetShown(true) end
function Mask:Hide() self:SetShown(false) end
function Mask:IsShown() return self.shown end

-- Border -------------------------------------------------------------------------------
local Border = {}
Border.__index = Border

function Shapes.Border(parent, layer, sublevel)
	local border = setmetatable({ shown = true, n = 0, lines = {}, tiles = {}, color = { 1, 1, 1, 1 } }, Border)
	for i = 1, 4 do
		border.lines[i] = parent:CreateTexture(nil, layer or 'OVERLAY', nil, sublevel or 0)
		border.lines[i]:SetColorTexture(1, 1, 1, 1)
		border.tiles[i] = parent:CreateTexture(nil, layer or 'OVERLAY', nil, sublevel or 0)
	end
	return border
end

--- The outline of `box`: `n` = the corner's size at a 36 px button (a whole number, 0 = square), `scale` = how much
-- bigger than a 36 px button the box is (the line and the corners grow with it).
function Border:Set(box, style, n, scale)
	n, scale = Shapes.Whole(n), scale or 1
	self.n = n
	local t, c = THICK * scale, n * scale
	local top, bottom, left, right = self.lines[1], self.lines[2], self.lines[3], self.lines[4]
	local v = math.max(c, t) -- (square: the sides start under the top and bottom lines)
	top:ClearAllPoints()
	top:SetPoint('TOPLEFT', box, 'TOPLEFT', c, 0)
	top:SetPoint('BOTTOMRIGHT', box, 'TOPRIGHT', -c, -t)
	bottom:ClearAllPoints()
	bottom:SetPoint('TOPLEFT', box, 'BOTTOMLEFT', c, t)
	bottom:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', -c, 0)
	left:ClearAllPoints()
	left:SetPoint('TOPLEFT', box, 'TOPLEFT', 0, -v)
	left:SetPoint('BOTTOMRIGHT', box, 'BOTTOMLEFT', t, v)
	right:ClearAllPoints()
	right:SetPoint('TOPLEFT', box, 'TOPRIGHT', -t, -v)
	right:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', 0, v)
	local sheet = style == 'bevel' and BEVEL or RING
	local size = style == 'bevel' and (n + BEVEL_SIDE) * scale or c
	local col, row = (n - 1) % 4, math.floor((n - 1) / 4)
	for i, texture in ipairs(self.tiles) do
		if n >= 1 then
			texture:SetTexture(sheet)
			texture:SetTexCoord(Coords(col, row, 4, 4, i))
			texture:ClearAllPoints()
			texture:SetPoint(POINTS[i], box, POINTS[i])
			texture:SetSize(size, size)
		end
		texture:SetShown(self.shown and n >= 1)
	end
end

-- Called on every redraw of every button: no tables here, and nothing happens while the colour stays the same.
function Border:SetColor(color, alpha)
	local r, g, b, a = Colour(color, alpha)
	if r == self.r and g == self.g and b == self.b and a == self.a then
		return
	end
	self.r, self.g, self.b, self.a = r, g, b, a
	for _, line in ipairs(self.lines) do
		line:SetColorTexture(r, g, b, a)
	end
	for _, tile in ipairs(self.tiles) do
		tile:SetVertexColor(r, g, b, a)
	end
end

function Border:SetShown(shown)
	shown = shown and true or false
	if shown == self.shown then
		return
	end
	self.shown = shown
	for _, line in ipairs(self.lines) do
		line:SetShown(self.shown)
	end
	for _, tile in ipairs(self.tiles) do
		tile:SetShown(self.shown and self.n >= 1)
	end
end
function Border:Show() self:SetShown(true) end
function Border:Hide() self:SetShown(false) end
function Border:IsShown() return self.shown end

-- Fill ---------------------------------------------------------------------------------
local Fill = {}
Fill.__index = Fill

function Shapes.Fill(parent, layer, sublevel)
	local fill = setmetatable({ shown = true, n = 0, bands = {}, corners = {} }, Fill)
	for i = 1, 3 do
		fill.bands[i] = parent:CreateTexture(nil, layer or 'BACKGROUND', nil, sublevel or 0)
		fill.bands[i]:SetColorTexture(1, 1, 1, 1)
	end
	for i = 1, 4 do
		fill.corners[i] = parent:CreateTexture(nil, layer or 'BACKGROUND', nil, sublevel or 0)
		fill.corners[i]:SetTexture(FILL)
	end
	return fill
end

--- A filled rectangle over `box` with rounded / cut corners of `n` px (a whole number, 0 = square).
function Fill:Set(box, style, n, color, alpha)
	n = Shapes.Whole(n)
	self.n = n
	local top, middle, bottom = self.bands[1], self.bands[2], self.bands[3]
	top:ClearAllPoints()
	top:SetPoint('TOPLEFT', box, 'TOPLEFT', n, 0)
	top:SetPoint('BOTTOMRIGHT', box, 'TOPRIGHT', -n, -n)
	middle:ClearAllPoints()
	middle:SetPoint('TOPLEFT', box, 'TOPLEFT', 0, -n)
	middle:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', 0, n)
	bottom:ClearAllPoints()
	bottom:SetPoint('TOPLEFT', box, 'BOTTOMLEFT', n, n)
	bottom:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', -n, 0)
	local column = style == 'bevel' and 1 or 0
	for i, texture in ipairs(self.corners) do
		texture:SetTexCoord(Coords(column, 0, 2, 1, i))
		texture:ClearAllPoints()
		texture:SetPoint(POINTS[i], box, POINTS[i])
		texture:SetSize(math.max(n, 0.01), math.max(n, 0.01))
		texture:SetShown(self.shown and n >= 1)
	end
	self:SetColor(color, alpha)
end

function Fill:SetColor(color, alpha)
	local r, g, b, a = Colour(color, alpha)
	for _, band in ipairs(self.bands) do
		band:SetColorTexture(r, g, b, a)
	end
	for _, corner in ipairs(self.corners) do
		corner:SetVertexColor(r, g, b, a)
	end
end

function Fill:SetShown(shown)
	self.shown = shown and true or false
	for _, band in ipairs(self.bands) do
		band:SetShown(self.shown)
	end
	for _, corner in ipairs(self.corners) do
		corner:SetShown(self.shown and self.n >= 1)
	end
end
function Fill:Show() self:SetShown(true) end
function Fill:Hide() self:SetShown(false) end
function Fill:IsShown() return self.shown end
