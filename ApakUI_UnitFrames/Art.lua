--[[ Puts the exported art on frames and colours it.

Two kinds of art piece:
- Slot: a border/header/bar piece, cut into 8 textures (four fixed corners and
  four stretching edges; the empty centre is skipped), so it keeps crisp
  corners and an even thickness at any frame size. Can be mirrored.
- Plate: one texture scaled evenly (portrait rings: a circle must stay a circle).
Repainting swaps which colour sheet the tinted ones read from, and only when
the colour really changed, so there is no per-frame or per-update cost.
--]]

local _, ns = ...

local Art = {}
ns.Art = Art

local Atlas, Media = ns.Atlas, ns.Media
local MARGIN = Atlas.margin
-- The new flat sheet (Frames.tga): its pieces are cut tight, no margin.
Atlas.frames = ns.AtlasFrames.piece

-- Fixed corner size of each piece in mockup px, including the 2 px margin,
-- measured from the exported art. Everything between corners stretches.
-- A number is used both ways; { x, y } when the piece is wide and thin.
local SLICE = {
	cast = 6, special = 6, combo = 6.5, casticon = 7, cast_immune = 6, cast_inner = 6,
	bossbar = 6,
	-- Frames 22: header (the left end is slanted) and the health + resource border.
	-- (y = 0: no stretching up and down)
	header = { 14, 0 }, aggro_header = { 14, 0 }, rested_header = { 14, 0 }, vehicle_header = { 14, 0 },
	border_ds = 7, aggro_border_ds = 7,
	border_circle = { 24, 7 }, aggro_border_circle = { 24, 7 },
	np_header = { 12, 0 }, np_aggro_header = { 12, 0 }, np_rested_header = { 12, 0 }, np_vehicle_header = { 12, 0 },
	np_border = 7, np_aggro_border = 7,
	big_aggro = { 14, 0 }, big_rested = { 14, 0 }, -- Bigger Health overlays (same slanted end)
	divider = { 8, 0 },    -- the line between health and resource (cut out of the border art)
	-- Flat frames (Frames.tga): the ends stay as they are, the middle stretches.
	panel = { 54.5, 0 }, panel_bg = { 54.5, 0 }, aggro_gradient = { 14, 0 }, aggro_border = { 14, 14 },
	special_frame = { 17.5, 8 }, special_frame_bg = { 17.5, 8 }, cast_frame = { 17.5, 8 }, cast_frame_bg = { 17.5, 8 },
}

local SHEETS = { special = Media.Special, indicators = Media.Indicators, frames = Media.Frames }
local function MarginOf(sheet)
	return sheet == 'frames' and 0 or MARGIN
end

local function ApplyCoords(texture, piece)
	texture:SetTexCoord(piece[1], piece[2], piece[3], piece[4])
end

-- Slot ------------------------------------------------------------------------
-- An array of 8 textures plus helpers, used like a single texture.
local Slot = {}
Slot.__index = Slot

function Slot:SetTexture(path)
	self.path = path
	for _, texture in ipairs(self) do
		texture:SetTexture(path)
		texture:SetTexCoord(unpack(texture.coords))
	end
end

function Slot:SetVertexColor(r, g, b, a)
	for _, texture in ipairs(self) do
		texture:SetVertexColor(r, g, b, a or 1)
	end
end

function Slot:SetShown(shown)
	self.shown = shown and true or false
	for _, texture in ipairs(self) do
		texture:SetShown(self.shown)
	end
	if self.shine then
		self.shine:SetShown(self.shown and self.shineWanted)
	end
end

function Slot:Show() self:SetShown(true) end
function Slot:Hide() self:SetShown(false) end
function Slot:IsShown() return self.shown end
function Slot:IsObjectType() return false end -- lets oUF treat it as a custom widget

-- Places the 8 textures for `piece` (slice and mirroring as the slot's).
function Slot:Layout()
	local piece, box = self.piece, self.box
	local slice = self.slice or SLICE[self.name] -- (a slot can have its own, for a small one)
	local sx, sy
	if type(slice) == 'table' then
		sx, sy = slice[1], slice[2]
	else
		sx, sy = slice, slice
	end
	local l, r, t, b, w, h = piece[1], piece[2], piece[3], piece[4], piece[5], piece[6]
	local fx, fy = sx / w, sy / h
	local u = { l, l + (r - l) * fx, r - (r - l) * fx, r }
	local v = { t, t + (b - t) * fy, b - (b - t) * fy, b }
	local margin = self.margin
	-- `self.scale`: the piece drawn smaller than its picture (a thinner border): the sizes in px shrink, the picture's cuts stay.
	local k = self.scale or 1
	local m, kx, ky = margin * k, (sx - margin) * k, (sy - margin) * k
	local xs = { { 'LEFT', -m, 'LEFT', kx }, { 'LEFT', kx, 'RIGHT', -kx }, { 'RIGHT', -kx, 'RIGHT', m } }
	local ys = { { 'TOP', m, 'TOP', -ky }, { 'TOP', -ky, 'BOTTOM', ky }, { 'BOTTOM', ky, 'BOTTOM', -m } }
	local rows = 3
	if sy == 0 then
		-- A piece that never stretches up and down (the header, the divider): three
		-- pieces side by side, no seam across the middle.
		rows, ys, v = 1, { { 'TOP', m, 'BOTTOM', -m } }, { t, b }
	end
	local index = 0
	for j = 1, rows do
		for i = 1, 3 do
			if not (i == 2 and j == 2) then
				index = index + 1
				local texture = self[index]
				if not texture then
					texture = self.parent:CreateTexture(nil, self.layer or 'OVERLAY', nil, self.sublevel)
					self[index] = texture
				end
				local x, y = xs[i], ys[j]
				texture:ClearAllPoints()
				texture:SetPoint('TOPLEFT', box, y[1] .. x[1], x[2], y[2])
				texture:SetPoint('BOTTOMRIGHT', box, y[3] .. x[3], x[4], y[4])
				-- Mirrored: the column at this place shows the opposite column, flipped.
				local from = self.mirror and 4 - i or i
				if self.mirror then
					texture.coords = { u[from + 1], u[from], v[j], v[j + 1] }
				else
					texture.coords = { u[from], u[from + 1], v[j], v[j + 1] }
				end
				if self.path then
					texture:SetTexCoord(unpack(texture.coords))
				end
			end
		end
	end
end

--- Shows another piece of the same sheet in this slot.
function Slot:SetPiece(name)
	if self.name == name then
		return
	end
	self.name = name
	self.piece = Atlas[self.sheet][name]
	self:Layout()
	if self.shine then
		self.shine:SetPiece(name)
	end
end

local function NewSlot(parent, layer, sublevel, sheet, name, box, mirror)
	local slot = setmetatable({ shown = true, sheet = sheet, name = name, piece = Atlas[sheet][name],
		parent = parent, layer = layer, sublevel = sublevel, box = box, mirror = mirror, margin = MarginOf(sheet) }, Slot)
	slot:Layout()
	return slot
end

-- Plate -----------------------------------------------------------------------
-- One texture, centred on `box` and scaled so the piece's art (without its
-- margin) is `size` mockup px wide (set with Fit).
local Plate = {}
Plate.__index = Plate

function Plate:Coords()
	local p = self.piece
	if self.mirror then
		self.texture:SetTexCoord(p[2], p[1], p[3], p[4])
	else
		self.texture:SetTexCoord(p[1], p[2], p[3], p[4])
	end
end

function Plate:SetTexture(path)
	self.path = path
	self.texture:SetTexture(path)
	self:Coords()
end

function Plate:SetVertexColor(r, g, b, a)
	self.texture:SetVertexColor(r, g, b, a or 1)
end

function Plate:SetBlendMode(mode)
	self.texture:SetBlendMode(mode)
end

function Plate:SetShown(shown)
	self.shown = shown and true or false
	self.texture:SetShown(self.shown)
	if self.shine then
		self.shine:SetShown(self.shown and self.shineWanted)
	end
end

function Plate:Show() self:SetShown(true) end
function Plate:Hide() self:SetShown(false) end
function Plate:IsShown() return self.shown end
function Plate:IsObjectType() return false end

function Plate:Fit(size)
	self.size = size or self.size
	if not self.size then
		return
	end
	local piece = self.piece
	local k = self.size / (piece[5] - 2 * self.margin - 2 * (piece[7] or 0)) -- [7]: glow padding all round
	self.texture:SetSize(piece[5] * k, piece[6] * k)
	if self.shine then
		self.shine:Fit(self.size)
	end
end

function Plate:SetPiece(name)
	if self.name == name then
		return
	end
	self.name = name
	self.piece = Atlas[self.sheet][name]
	if self.path then
		self:Coords()
	end
	self:Fit()
	if self.shine then
		self.shine:SetPiece(name)
	end
end

local function NewPlate(parent, layer, sublevel, sheet, name, box, mirror)
	local plate = setmetatable({ shown = true, sheet = sheet, name = name, piece = Atlas[sheet][name],
		parent = parent, layer = layer, sublevel = sublevel, box = box, mirror = mirror, margin = MarginOf(sheet) }, Plate)
	plate.texture = parent:CreateTexture(nil, layer or 'OVERLAY', nil, sublevel)
	plate.texture:SetPoint('CENTER', box, 'CENTER')
	return plate
end

-- Constructors ------------------------------------------------------------------

--- Adds a tintable piece that wraps `box`, reaching out by the art's margin.
function Art.Slot(frame, parent, name, box, layer, mirror)
	local slot = NewSlot(parent, layer, 0, 'tint', name, box, mirror)
	frame.ArtSlots[#frame.ArtSlots + 1] = slot
	return slot
end

--- A tintable piece scaled evenly (portrait rings, the arrow). Call :Fit(size).
function Art.Plate(frame, parent, name, box, layer, mirror)
	local plate = NewPlate(parent, layer, 0, 'tint', name, box, mirror)
	frame.ArtSlots[#frame.ArtSlots + 1] = plate
	return plate
end

-- The flat frames (Frames.tga) ---------------------------------------------------
-- White pieces that the game colours. Each remembers its colour role (a key of
-- ns.Color); a state (aggro, vehicle...) can set `tint` over it. Art.Recolor
-- repaints a frame's pieces; it only runs when a colour or a state changes.
local Color = ns.Color

local function Paint(piece)
	local c = piece.tint or Color[piece.role]
	if c then
		piece:SetVertexColor(c[1], c[2], c[3], c[4]) -- (a colour can carry an opacity)
	end
end
Slot.Paint, Plate.Paint = Paint, Paint

-- A ring with its dark outline behind it: two plates of the same shape, `_bg` the outline.
local Ring = {}
Ring.__index = Ring
function Ring:SetShown(shown)
	self.shown = shown and true or false
	self.light:SetShown(self.shown)
	self.back:SetShown(self.shown)
end
function Ring:Show() self:SetShown(true) end
function Ring:Hide() self:SetShown(false) end
function Ring:IsShown() return self.shown end
function Ring:IsObjectType() return false end
function Ring:SetPiece(name)
	self.light:SetPiece(name)
	self.back:SetPiece(name .. '_bg')
end
function Ring:Fit(size)
	self.light:Fit(size)
	self.back:Fit(size)
end
--- Moves both layers to `point` of the box, offset by x, y (default: the middle).
function Ring:Place(point, x, y)
	for _, plate in ipairs({ self.light, self.back }) do
		plate.texture:ClearAllPoints()
		plate.texture:SetPoint(point, self.box, point, x or 0, y or 0)
	end
end
function Ring:Paint()
	local c = self.tint or Color[self.role]
	local b = Color.frameBg
	if c then
		self.light:SetVertexColor(c[1], c[2], c[3])
	end
	self.back:SetVertexColor(b[1], b[2], b[3])
end

local function Register(frame, piece, role)
	piece.role = role
	frame.FrameSlots = frame.FrameSlots or {}
	frame.FrameSlots[#frame.FrameSlots + 1] = piece
	piece:Paint()
	return piece
end

--- A stretching piece of the flat sheet (panel, aggro border...), coloured by `role`.
function Art.Frame(frame, parent, name, box, layer, sublevel, role, mirror)
	local slot = NewSlot(parent, layer, sublevel or 0, 'frames', name, box, mirror)
	slot:SetTexture(SHEETS.frames)
	return Register(frame, slot, role)
end

--- One evenly scaled piece of the flat sheet (the spell icon's rounded square). Call :Fit(size).
function Art.FramePlate(frame, parent, name, box, layer, sublevel, role)
	local plate = NewPlate(parent, layer, sublevel or 0, 'frames', name, box)
	plate:SetTexture(SHEETS.frames)
	return Register(frame, plate, role)
end

-- Rounded bar ends away from the panel's edge: four small pieces in the panel's colour
-- cover the bar's square corners (the texture is the top-left one; the others are flipped).
local Corners = {}
Corners.__index = Corners
function Corners:Paint()
	local c = Color[self.role]
	if c then
		for _, texture in ipairs(self) do
			texture:SetVertexColor(c[1], c[2], c[3])
		end
	end
end
function Corners:SetShown(shown)
	for _, texture in ipairs(self) do
		texture:SetShown(shown)
	end
end

--- The size of the rounded ends (the "Corner radius" setting); 0 hides them.
function Corners:SetRadius(radius)
	radius = math.max(0, radius or 0)
	self.radius = radius
	for index, texture in ipairs(self) do
		texture:SetSize(math.max(radius, 0.01), math.max(radius, 0.01))
		local wanted = (index <= 2) and self.top ~= false or (index > 2) and self.bottom ~= false
		texture:SetShown(radius > 0.05 and wanted and not (self.cut and self.cut[index]))
	end
end

--- Which corners are used: the two on top, the two at the bottom (a bar that touches another one is square there).
function Corners:SetEdges(top, bottom)
	self.top, self.bottom = top, bottom
	self:SetRadius(self.radius or 0)
end

-- `holder` (optional): a frame above the bar's own children (the incoming-heal and shield bars), so they never
-- cover the corners and leave square ends.
function Art.Corners(frame, bar, radius, role, holder)
	local corners = setmetatable({}, Corners)
	for _, spec in ipairs({ { 'TOPLEFT', 0, 1, 0, 1 }, { 'TOPRIGHT', 1, 0, 0, 1 },
		{ 'BOTTOMLEFT', 0, 1, 1, 0 }, { 'BOTTOMRIGHT', 1, 0, 1, 0 } }) do
		local texture = (holder or bar):CreateTexture(nil, 'OVERLAY', nil, 7)
		texture:SetTexture(Media.Corner)
		texture:SetTexCoord(spec[2], spec[3], spec[4], spec[5])
		texture:SetSize(radius, radius)
		texture:SetPoint(spec[1], bar, spec[1])
		corners[#corners + 1] = texture
	end
	return Register(frame, corners, role)
end

-- Mask textures: they cut a bar's own corner, so it can follow the panel's curve with no room between them.
-- Corners are numbered as above: 1 top left, 2 top right, 3 bottom left, 4 bottom right. Each bar frame gets its own
-- masks, made the first time they are needed; `...` are the bar's pictures to be cut.
local MASK_POINT = { 'TOPLEFT', 'TOPRIGHT', 'BOTTOMLEFT', 'BOTTOMRIGHT' }
local MASK_FILE = { 'TL', 'TR', 'BL', 'BR' }

function Art.Cut(bar, index, on, box, inset, size, ...)
	local masks = bar.apakMasks or {}
	bar.apakMasks = masks
	local mask = masks[index]
	if on then
		if not mask then
			mask = bar:CreateMaskTexture()
			mask:SetTexture(Media.Mask .. MASK_FILE[index])
			masks[index] = mask
		end
		local point = MASK_POINT[index]
		mask:ClearAllPoints()
		mask:SetPoint(point, box, point, (index % 2 == 1) and inset or -inset, (index <= 2) and -inset or inset)
		mask:SetSize(size, size)
	end
	if mask and (mask.apakOn or false) ~= (on and true or false) then
		mask.apakOn = on and true or false
		for i = 1, select('#', ...) do
			local texture = select(i, ...)
			-- (protected: the game limits how many masks a picture takes; then that corner stays square)
			pcall(on and texture.AddMaskTexture or texture.RemoveMaskTexture, texture, mask)
		end
	end
end

-- The plain panel (Unit Frames 03): a rounded rectangle made of three plain colour bands and four
-- quarter discs (Round.tga, the only picture in it). `grow` makes it bigger than its box on every
-- side (the border is the same shape, a little larger and behind). Painted like any other piece.
local Round = {}
Round.__index = Round

function Round:Paint()
	local c = self.tint or Color[self.role]
	if not c then
		return
	end
	local r, g, b, a = c[1], c[2], c[3], c[4] or 1
	for _, texture in ipairs(self.bands) do
		texture:SetColorTexture(r, g, b, a)
	end
	for _, texture in ipairs(self.discs) do
		texture:SetVertexColor(r, g, b, a)
	end
end

function Round:SetShown(shown)
	self.shown = shown and true or false
	for _, texture in ipairs(self.bands) do
		texture:SetShown(self.shown)
	end
	for i, texture in ipairs(self.discs) do
		texture:SetShown(self.shown and self.radius > 0.05 and not (self.hideDisc and self.hideDisc[i]))
	end
end
function Round:Show() self:SetShown(true) end
function Round:Hide() self:SetShown(false) end
function Round:IsShown() return self.shown end
function Round:IsObjectType() return false end

--- Radius of the corners (in px of the frame); 0 = square.
function Round:SetRadius(radius)
	radius = math.max(0, radius or 0)
	self.radius = radius
	local r, box, grow = radius, self.box, self.grow
	local top, middle, bottom = unpack(self.bands)
	-- (the box grown by `grow`: left -grow, right +grow, top +grow, bottom -grow)
	top:ClearAllPoints()
	top:SetPoint('TOPLEFT', box, 'TOPLEFT', r - grow, grow)
	top:SetPoint('BOTTOMRIGHT', box, 'TOPRIGHT', grow - r, grow - r)
	middle:ClearAllPoints()
	middle:SetPoint('TOPLEFT', box, 'TOPLEFT', -grow, grow - r)
	middle:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', grow, r - grow)
	bottom:ClearAllPoints()
	bottom:SetPoint('TOPLEFT', box, 'BOTTOMLEFT', r - grow, r - grow)
	bottom:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', grow - r, -grow)
	local points = { 'TOPLEFT', 'TOPRIGHT', 'BOTTOMLEFT', 'BOTTOMRIGHT' }
	for i, texture in ipairs(self.discs) do
		texture:SetSize(math.max(r, 0.01), math.max(r, 0.01))
		texture:ClearAllPoints()
		local dx = (i % 2 == 1) and -grow or grow
		local dy = (i <= 2) and grow or -grow
		texture:SetPoint(points[i], box, points[i], dx, dy)
		texture:SetShown(self.shown and r > 0.05 and not (self.hideDisc and self.hideDisc[i]))
	end
end

--- `grow`: px the shape reaches beyond its box on every side (default 0); `radius`: corner size.
function Art.Round(frame, parent, box, layer, sublevel, role, radius, grow)
	local shape = setmetatable({ shown = true, box = box, grow = grow or 0, radius = 0, bands = {}, discs = {} }, Round)
	for i = 1, 3 do
		shape.bands[i] = parent:CreateTexture(nil, layer or 'BACKGROUND', nil, sublevel or 0)
		shape.bands[i]:SetColorTexture(1, 1, 1, 1)
	end
	local coords = { { 0, 1, 0, 1 }, { 1, 0, 0, 1 }, { 0, 1, 1, 0 }, { 1, 0, 1, 0 } }
	for i = 1, 4 do
		local texture = parent:CreateTexture(nil, layer or 'BACKGROUND', nil, sublevel or 0)
		texture:SetTexture(Media.Round)
		texture:SetTexCoord(coords[i][1], coords[i][2], coords[i][3], coords[i][4])
		shape.discs[i] = texture
	end
	shape:SetRadius(radius)
	return Register(frame, shape, role)
end

-- A 1 px border (Unit Frames 03: aggro, target): four plain colour lines and four rounded corners (Ring.tga, tile
-- nearest to the radius). `grow` makes the outer edge reach beyond its box (> 0) or stay inside it (< 0). Same methods
-- as the plain panel; `SetColor` gives it a colour of its own (the target), else it reads its colour role.
local Border = {}
Border.__index = Border
Border.Paint, Border.SetShown, Border.Show, Border.Hide = Round.Paint, Round.SetShown, Round.Show, Round.Hide
Border.IsShown, Border.IsObjectType = Round.IsShown, Round.IsObjectType

function Border:SetColor(r, g, b, a)
	self.tint = { r, g, b, a }
	self:Paint()
end

--- Outer corner radius in px; 0 = square. `bottom`: the two bottom corners can have their own (the health bar on top, a
-- thinner resource bar below it round differently); default the same as the top.
function Border:SetRadius(top, bottom)
	top = math.max(0, top or 0)
	bottom = math.max(0, bottom or top)
	self.radius = top
	local box, g, t = self.box, self.grow, self.thickness
	local vt, vb = math.max(top, t), math.max(bottom, t) -- (square: the sides start under the top / bottom line)
	local lineTop, lineBottom, left, right = unpack(self.bands)
	lineTop:ClearAllPoints()
	lineTop:SetPoint('TOPLEFT', box, 'TOPLEFT', top - g, g)
	lineTop:SetPoint('BOTTOMRIGHT', box, 'TOPRIGHT', g - top, g - t)
	lineBottom:ClearAllPoints()
	lineBottom:SetPoint('TOPLEFT', box, 'BOTTOMLEFT', bottom - g, t - g)
	lineBottom:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', g - bottom, -g)
	left:ClearAllPoints()
	left:SetPoint('TOPLEFT', box, 'TOPLEFT', -g, g - vt)
	left:SetPoint('BOTTOMRIGHT', box, 'BOTTOMLEFT', t - g, vb - g)
	right:ClearAllPoints()
	right:SetPoint('TOPLEFT', box, 'TOPRIGHT', g - t, g - vt)
	right:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', g, vb - g)
	local points = { 'TOPLEFT', 'TOPRIGHT', 'BOTTOMLEFT', 'BOTTOMRIGHT' }
	for i, texture in ipairs(self.discs) do
		local radius = i <= 2 and top or bottom
		-- the corner tile: radius 1..16 on a 4 x 4 sheet
		local n = math.max(1, math.min(16, math.floor(radius + 0.5)))
		local col, row = (n - 1) % 4, math.floor((n - 1) / 4)
		local u0, u1, v0, v1 = col / 4, (col + 1) / 4, row / 4, (row + 1) / 4
		if i % 2 == 0 then
			u0, u1 = u1, u0 -- (the right corners: flipped across)
		end
		if i > 2 then
			v0, v1 = v1, v0 -- (the bottom corners: flipped up and down)
		end
		texture:SetTexCoord(u0, u1, v0, v1)
		texture:SetSize(math.max(radius, 0.01), math.max(radius, 0.01))
		texture:ClearAllPoints()
		texture:SetPoint(points[i], box, points[i], (i % 2 == 1) and -g or g, (i <= 2) and g or -g)
		texture:SetShown(self.shown and radius >= 0.5)
	end
end

function Art.Border(frame, parent, box, layer, sublevel, role, radius, grow, thickness)
	local shape = setmetatable({ shown = true, box = box, grow = grow or 0, thickness = thickness or 1, radius = 0,
		bands = {}, discs = {} }, Border)
	for i = 1, 4 do
		shape.bands[i] = parent:CreateTexture(nil, layer or 'OVERLAY', nil, sublevel or 0)
		shape.bands[i]:SetColorTexture(1, 1, 1, 1)
		shape.discs[i] = parent:CreateTexture(nil, layer or 'OVERLAY', nil, sublevel or 0)
		shape.discs[i]:SetTexture(Media.Ring)
	end
	shape:SetRadius(radius)
	shape:SetShown(false)
	return Register(frame, shape, role)
end

--- A ring (portrait frame, arrow): `base` and `base_bg` pieces, evenly scaled. Call :Fit(size).
function Art.Ring(frame, parent, base, box, role, mirror)
	local ring = setmetatable({ shown = true, box = box }, Ring)
	ring.back = NewPlate(parent, nil, 0, 'frames', base .. '_bg', box, mirror)
	ring.back:SetTexture(SHEETS.frames)
	ring.light = NewPlate(parent, nil, 1, 'frames', base, box, mirror)
	ring.light:SetTexture(SHEETS.frames)
	return Register(frame, ring, role)
end

--- Repaints every flat piece of a frame (after a colour or state change).
function Art.Recolor(frame)
	for _, piece in ipairs(frame.FrameSlots or {}) do
		piece:Paint()
	end
end

--- A piece with fixed colours (Special or Indicators sheet) that still stretches.
function Art.FixedSlot(parent, sheet, name, box, layer, sublevel, mirror)
	local slot = NewSlot(parent, layer, sublevel or 0, sheet, name, box, mirror)
	slot:SetTexture(SHEETS[sheet])
	return slot
end

--- Puts a piece of a sheet on a texture (its image only; the size is up to the caller).
-- Returns the piece's size in mockup px.
function Art.UsePiece(texture, sheet, name)
	local piece = Atlas[sheet][name]
	texture:SetTexture(SHEETS[sheet])
	ApplyCoords(texture, piece)
	return piece[5], piece[6]
end

--- The same for a status bar's fill: the piece is the fill texture.
function Art.BarPiece(bar, sheet, name)
	local piece = Atlas[sheet][name]
	bar:SetStatusBarTexture(SHEETS[sheet])
	ApplyCoords(bar:GetStatusBarTexture(), piece)
	return piece[5], piece[6]
end

--- A fixed-colour piece scaled evenly (portrait overlays). Call :Fit(size).
function Art.FixedPlate(parent, sheet, name, box, layer, sublevel, mirror)
	local plate = NewPlate(parent, layer, sublevel or 0, sheet, name, box, mirror)
	plate:SetTexture(SHEETS[sheet])
	return plate
end

-- The new badges (Unit Frames 02) replace the old ones of the same name. They keep the old
-- piece's place and size: the new art is fitted into the old one's box, a little bigger
-- (the examples draw them about 30 % larger). Pieces without a new version keep the old art.
local BADGE_UP = 1.3
-- the cast shield's piece includes its glow: the shield itself is 56 % of it
Art.BODY = { cast_shield = 0.565 }
-- the Zz is drawn 50 % bigger; the header-row badges (rank, skull) and the quest mark a quarter smaller
local BADGE_EXTRA = { rested = 1.5, cast_shield = 1 / Art.BODY.cast_shield, elite = 0.75, rare = 0.75, rareelite = 0.75,
	skull = 0.75, boss = 0.75, questsingle = 0.75 }
local NEW_BADGE = {
	leader = 'badge_leader', looter = 'badge_looter', combat = 'badge_combat', rested = 'badge_rested',
	skull = 'badge_skull', boss = 'badge_skull', elite = 'badge_elite', rare = 'badge_rare',
	rareelite = 'badge_rareelite', questsingle = 'badge_quest', alliance = 'badge_alliance',
	horde = 'badge_horde', cast_shield = 'cast_shield', assist = 'badge_assist',
	disc_tank = 'role_tank', disc_healer = 'role_healer', disc_dps = 'role_dps',
	tank = 'role_tank', healer = 'role_healer', damager = 'role_dps',
}

--- Sets a small fixed piece (crowns, indicators) at its natural size × scale.
function Art.Fixed(texture, sheet, name, scale)
	local piece = Atlas[sheet][name]
	scale = scale or 1
	local new = sheet == 'indicators' and NEW_BADGE[name] and Atlas.frames[NEW_BADGE[name]]
	if new then
		local oldW, oldH = (piece[5] - 2 * MARGIN) * scale, (piece[6] - 2 * MARGIN) * scale
		local k = math.min(oldW / new[5], oldH / new[6]) * BADGE_UP * (BADGE_EXTRA[name] or 1)
		texture:SetTexture(SHEETS.frames)
		ApplyCoords(texture, new)
		texture:SetSize(new[5] * k, new[6] * k)
		texture.artScale = scale
		texture.artW, texture.artH = new[5] * k, new[6] * k
		texture.fullW, texture.fullH, texture.artW0, texture.artH0 = new[5] * k, new[6] * k, texture.artW, texture.artH -- (PackBadges can shrink it)
		return
	end
	texture:SetTexture(SHEETS[sheet])
	ApplyCoords(texture, piece)
	texture:SetSize(piece[5] * scale, piece[6] * scale)
	-- What PackBadges needs: the art's own size (without the margin) and the scale.
	texture.artScale = scale
	texture.artW, texture.artH = (piece[5] - 2 * MARGIN) * scale, (piece[6] - 2 * MARGIN) * scale
	texture.fullW, texture.fullH, texture.artW0, texture.artH0 = piece[5] * scale, piece[6] * scale, texture.artW, texture.artH
end

-- Outline ---------------------------------------------------------------------
-- A plain thin outline in the border colour (raid cells), no texture file.
local TINT_RGB = {
	SILVER = 'c2e0f2', GOLD = 'ffc02f',
	WARRIOR = 'c79c6e', MAGE = '69ccf0', ROGUE = 'fff569', DRUID = 'ff7d0a',
	HUNTER = 'abd473', SHAMAN = '0070de', PRIEST = 'e6e6e6', WARLOCK = '9482c9',
	PALADIN = 'f58cba', DEATHKNIGHT = 'c41f3b', MONK = '00ff96', DEMONHUNTER = 'a330c9',
}

local Outline = {}
Outline.__index = Outline
function Outline:SetTexture() end
function Outline:SetVertexColor() end
function Outline:SetColor(r, g, b)
	for _, line in ipairs(self) do
		line:SetColorTexture(r, g, b)
	end
end
function Outline:SetShown(shown)
	self.shown = shown and true or false
	for _, line in ipairs(self) do
		line:SetShown(self.shown)
	end
end
function Outline:Show() self:SetShown(true) end
function Outline:Hide() self:SetShown(false) end
function Outline:IsShown() return self.shown end

--- A thin outline of `thickness` mockup px just inside `box`. `plain`: not one of the frame's
-- border-coloured pieces (it keeps the colour it is given).
function Art.Outline(frame, parent, box, thickness, plain)
	local outline = setmetatable({ shown = true }, Outline)
	-- { from, to, vertical? }: top, bottom, left, right
	for _, side in ipairs({ { 'TOPLEFT', 'TOPRIGHT' }, { 'BOTTOMLEFT', 'BOTTOMRIGHT' },
		{ 'TOPLEFT', 'BOTTOMLEFT', true }, { 'TOPRIGHT', 'BOTTOMRIGHT', true } }) do
		local line = parent:CreateTexture(nil, 'OVERLAY')
		line:SetPoint(side[1], box, side[1])
		line:SetPoint(side[2], box, side[2])
		if side[3] then
			line:SetWidth(thickness)
		else
			line:SetHeight(thickness)
		end
		outline[#outline + 1] = line
	end
	if not plain then
		frame.ArtSlots[#frame.ArtSlots + 1] = outline
	end
	return outline
end

--- Colours the frame's plain outlines (the raid cells, the boss cast bar). The flat pieces
-- are coloured by Art.Recolor instead; the old colour sheets (Tint_*.tga) are gone.
function Art.Paint(frame, tint, r, g, b)
	local key = tint == 'CUSTOM' and string.format('%.3f%.3f%.3f', r, g, b) or tint
	if frame.paintedTint == key then
		return
	end
	frame.paintedTint = key

	local cr, cg, cb = r, g, b
	if tint ~= 'CUSTOM' then
		local hex = TINT_RGB[tint] or 'ffffff'
		cr, cg, cb = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
	end
	for _, slot in ipairs(frame.ArtSlots) do
		if slot.SetColor then
			slot:SetColor(cr, cg, cb)
		end
	end
end

--- Picks the border colour for a frame's current unit.
function Art.PickTint(frame)
	local unit, db = frame.unit, frame.db
	local mode, color = db.border, db.customColor
	-- The global setting in General overrides every frame, unless left on 'unit'.
	local global = ns.db.border
	if global and global ~= 'unit' then
		mode, color = global, ns.db.customColor
	end
	if mode == 'custom' then
		return 'CUSTOM', color.r, color.g, color.b
	elseif mode == 'silver' then
		return 'SILVER'
	elseif mode == 'gold' then
		return 'GOLD'
	end

	-- class (the default): your own frames and any other player follow their
	-- class colour; NPCs are silver, elites and bosses gold, as in the mockup.
	if frame.sample then
		return frame.sample.class -- unlocked: the made-up member's class
	end
	local _, class = UnitClass(unit)
	if unit == 'player' or unit == 'pet' then
		return select(2, UnitClass('player'))
	end
	if UnitIsPlayer(unit) and class then
		return class
	end
	local classification = UnitClassification(unit)
	if classification == 'elite' or classification == 'rareelite' or classification == 'worldboss' then
		return 'GOLD'
	end
	return 'SILVER'
end
