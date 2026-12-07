--[[ The "ApakUI" skin for Details!

Details has a place for skins from other addons (_detalhes:InstallSkin). Ours starts from Details' own "ElvUI Frame Style"
(so every setting Details needs is there), then changes: flat bars, the game's font, no square background, and a rounded
dark outline of our own around the window. The dark fill is behind the window; the outline is in a frame ABOVE the bars, so
a bar or an icon never covers it. Details' own header pieces (the title bar, the round ends, the side bars, the resize
grips) are drawn empty while our skin is on: the frame is the window's look. Windows snapped to each other share one line,
and the corners that touch are square.
The user picks it once in Details' options (Skin). When the window changes to another skin everything goes back. --]]

local _, ns = ...

-- Nothing to do without Details.
local addonName, _, _, loadable = GetAddOnInfo('Details')
if not addonName or not loadable then
	return
end

local SKIN, Frame, Art = ns.SKIN, ns.Frame, ns.PanelArt
local OVERLAY_LEVELS = 60 -- the frame of the outline is this many levels above the window (over the bars and their icons)

--- Is the window dressed by our skin?
local function IsOurs(instance)
	return instance.skin == SKIN
end

-- The frame of a window ------------------------------------------------------------------------------------------------

local frames = {} -- [instance] = { parts }

--- A texture of the sheet: `kind` names the piece (nil: a plain colour); flips mirror it.
local function Piece(parent, layer, sub, kind, flipH, flipV)
	local texture = parent:CreateTexture(nil, layer, nil, sub)
	if kind then
		local piece = Art[kind]
		local l, r, t, b = piece[1], piece[2], piece[3], piece[4]
		texture:SetTexture(ns.Media.Panel)
		texture:SetTexCoord(flipH and r or l, flipH and l or r, flipV and b or t, flipV and t or b)
	else
		texture:SetColorTexture(1, 1, 1)
	end
	return texture
end

--- The frame that holds the outline: above the window's bars.
local function Overlay(base)
	local overlay = CreateFrame('Frame', nil, base)
	overlay:SetAllPoints(base)
	overlay:SetFrameLevel(base:GetFrameLevel() + OVERLAY_LEVELS)
	return overlay
end

local function BuildRound(base)
	local back, ring = Frame.back, Frame.ring
	local p = { all = {} }
	local overlay = Overlay(base)
	p.overlay = overlay
	local function Add(texture, color, alpha)
		texture:SetVertexColor(color[1], color[2], color[3], alpha or 1)
		p.all[#p.all + 1] = texture
		return texture
	end
	local function Fill(...)
		return Add(Piece(base, 'BACKGROUND', -8, ...), back, Frame.backAlpha)
	end
	local function Line(...)
		return Add(Piece(overlay, 'OVERLAY', 0, ...), ring)
	end
	-- Fill: the four round corners, the four square ones (used where windows touch), and three rectangles between them.
	p.fillRound = { Fill('fill'), Fill('fill', true), Fill('fill', false, true), Fill('fill', true, true) }
	p.fillSquare = { Fill(), Fill(), Fill(), Fill() }
	p.mid, p.left, p.right = Fill(), Fill(), Fill()
	-- Outline (above the bars): the four round corners and four strips.
	p.ring = { Line('ring'), Line('ring', true), Line('ring', false, true), Line('ring', true, true) }
	p.top, p.bottom, p.lineLeft, p.lineRight = Line(), Line(), Line(), Line()
	-- The thin line under the title row.
	p.title = Add(Piece(overlay, 'OVERLAY', 0), ring, 0.55)
	return p
end

local function Anchor(texture, base, ...)
	texture:ClearAllPoints()
	local n = select('#', ...)
	for i = 1, n, 5 do
		local point, relPoint, x, y = select(i, ...)
		texture:SetPoint(point, base, relPoint, x, y)
	end
end

--- Places the parts for the sides that touch another window (snap: 1 left, 2 bottom, 3 right, 4 top).
-- One line is drawn between two windows: the left and the top window's side is not drawn, the other keeps its line.
-- A corner is round only when neither of its sides touches a window.
local function Layout(instance)
	local p, base = frames[instance], instance.baseframe
	if not p or not base then
		return
	end
	local snap = instance.snap or {}
	local touchL, touchB, touchR, touchT = snap[1], snap[2], snap[3], snap[4]
	local round = { not (touchL or touchT), not (touchR or touchT), not (touchL or touchB), not (touchR or touchB) } -- TL TR BL BR
	local s = Frame.corner
	local thick = math.max(1, math.floor(s * Art.thick + 0.5))
	local L, R, T, B = -Frame.pad.left, Frame.pad.right, Frame.pad.top, -Frame.pad.bottom
	local corners = { { 'TOPLEFT', L, T }, { 'TOPRIGHT', R, T }, { 'BOTTOMLEFT', L, B }, { 'BOTTOMRIGHT', R, B } }
	for i = 1, 4 do
		local point, x, y = unpack(corners[i])
		for _, group in ipairs({ p.fillRound, p.fillSquare, p.ring }) do
			local t = group[i]
			t:ClearAllPoints()
			t:SetSize(s, s)
			t:SetPoint(point, base, point, x, y)
		end
		for _, t in ipairs({ p.fillRound[i], p.ring[i] }) do
			t:SetShown(round[i])
		end
		p.fillSquare[i]:SetShown(not round[i])
	end
	local rTL, rTR, rBL, rBR = round[1] and s or 0, round[2] and s or 0, round[3] and s or 0, round[4] and s or 0
	-- (the fill's three rectangles: the middle goes the full height, the sides between the corners)
	Anchor(p.mid, base, 'TOPLEFT', 'TOPLEFT', L + s, T, 0, 'BOTTOMRIGHT', 'BOTTOMRIGHT', R - s, B, 0)
	Anchor(p.left, base, 'TOPLEFT', 'TOPLEFT', L, T - s, 0, 'BOTTOMRIGHT', 'BOTTOMLEFT', L + s, B + s, 0)
	Anchor(p.right, base, 'TOPLEFT', 'TOPRIGHT', R - s, T - s, 0, 'BOTTOMRIGHT', 'BOTTOMRIGHT', R, B + s, 0)
	-- The strips of the outline.
	Anchor(p.top, base, 'TOPLEFT', 'TOPLEFT', L + rTL, T, 0, 'TOPRIGHT', 'TOPRIGHT', R - rTR, T, 0)
	p.top:SetHeight(thick)
	Anchor(p.bottom, base, 'BOTTOMLEFT', 'BOTTOMLEFT', L + rBL, B, 0, 'BOTTOMRIGHT', 'BOTTOMRIGHT', R - rBR, B, 0)
	p.bottom:SetHeight(thick)
	p.bottom:SetShown(not touchB)
	Anchor(p.lineLeft, base, 'TOPLEFT', 'TOPLEFT', L, T - rTL, 0, 'BOTTOMLEFT', 'BOTTOMLEFT', L, B + rBL, 0)
	p.lineLeft:SetWidth(thick)
	Anchor(p.lineRight, base, 'TOPRIGHT', 'TOPRIGHT', R, T - rTR, 0, 'BOTTOMRIGHT', 'BOTTOMRIGHT', R, B + rBR, 0)
	p.lineRight:SetWidth(thick)
	p.lineRight:SetShown(not touchR)
	-- The line under the title row (it stops at the side lines that are drawn).
	Anchor(p.title, base, 'TOPLEFT', 'TOPLEFT', L + thick, 0, 0, 'TOPRIGHT', 'TOPRIGHT', R - (touchR and 0 or thick), 0, 0)
	p.title:SetHeight(1)
end

-- What Details draws itself, which our frame replaces: while our skin is on these are drawn empty. (Details sets their texture
-- again each time it dresses the window, so each one is hooked: after it, the texture is cleared.)
local function Quiet(instance)
	local b = instance.baseframe
	local head, foot = b.cabecalho or {}, b.rodape or {}
	local function Grip(button)
		return button and button.texture
	end
	local list = { head.top_bg, head.ball, head.ball_r, head.emenda, b.barra_esquerda, b.barra_direita, b.barra_fundo,
		foot.top_bg, foot.esquerdo, foot.direita, foot.esquerdo_nostatusbar, foot.direita_nostatusbar,
		Grip(b.resize_direita), Grip(b.resize_esquerda) }
	for i = 1, 14 do
		local texture = list[i]
		if texture then
			if not texture.apakHooked then
				texture.apakHooked = true
				hooksecurefunc(texture, 'SetTexture', function(self, file)
					if file ~= nil and not self.apakBusy and IsOurs(instance) then
						self.apakBusy = true
						self:SetTexture(nil)
						self.apakBusy = false
					end
				end)
			end
			if IsOurs(instance) then
				texture.apakBusy = true
				texture:SetTexture(nil)
				texture.apakBusy = false
			end
		end
	end
end

--- Shows the frame around a window (made the first time), or hides it.
local function SetFrame(instance, shown)
	local base = instance.baseframe
	if not base then
		return
	end
	local p = frames[instance]
	if not p then
		if not shown then
			return
		end
		p = BuildRound(base)
		frames[instance] = p
	end
	p.overlay:SetShown(shown)
	for _, part in ipairs(p.all) do
		part:SetShown(shown)
	end
	if shown then
		Layout(instance) -- (decides which corners are round and which sides are drawn)
		Quiet(instance)
	end
end

local function RefreshAll()
	for instance in pairs(frames) do
		if IsOurs(instance) then
			Layout(instance)
		end
	end
end

-- The skins --------------------------------------------------------------------------------------------------------------

local function Copy(value)
	if type(value) ~= 'table' then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[k] = Copy(v)
	end
	return copy
end

local function MakeSkin(details, name, desc)
	local base = details.skins and details.skins[ns.BASE_SKIN]
	if not base then
		return
	end

	local skin = Copy(base)
	skin.author = 'Apaki'
	skin.version = '0.2'
	skin.desc = desc
	skin.skin_options = nil
	skin.callback = function(_, instance)
		SetFrame(instance, true)
	end

	local font, flat = ns.Media.FontName, ns.Media.Flat
	local cprops = skin.instance_cprops
	cprops.bg_alpha = 0 -- (the square background of Details: ours is rounded)
	cprops.show_sidebars = false
	cprops.wallpaper.enabled = false
	cprops.attribute_text.text_face = font
	cprops.attribute_text.text_size = 11
	cprops.row_info.texture = 'ApakUI Flat'
	cprops.row_info.texture_file = flat
	cprops.row_info.texture_background = 'ApakUI Flat'
	cprops.row_info.texture_background_file = flat
	cprops.row_info.fixed_texture_background_color = { 0, 0, 0, 0.35 }
	cprops.row_info.font_face = font
	cprops.row_info.font_face_file = ns.Media.FontFile
	cprops.row_info.font_size = 11
	cprops.row_info.height = 16
	cprops.row_info.alpha = 1
	if skin.micro_frames then
		skin.micro_frames.font = font
	end

	details:InstallSkin(name, skin)
end

local function Install(details)
	local LSM = LibStub and LibStub('LibSharedMedia-3.0', true)
	if LSM then
		LSM:Register('statusbar', 'ApakUI Flat', ns.Media.Flat) -- (our bar texture, in the list Details already uses)
	end

	MakeSkin(details, SKIN, 'The look of the ApakUI windows: a dark background with a rounded outline, flat bars.')

	-- A window that changes to another skin loses the frame (and gets it back when it changes to ours). ChangeSkin runs for a
	-- window whenever its skin is set or refreshed.
	hooksecurefunc(details, 'ChangeSkin', function(self)
		if self.baseframe then
			SetFrame(self, IsOurs(self))
		end
	end)
	-- Windows snapped together or apart: the lines and corners that touch change.
	for _, name in ipairs({ 'agrupar_janelas', 'Desagrupar', 'UngroupInstance', 'DeleteInstance' }) do
		if details[name] then
			hooksecurefunc(details, name, RefreshAll)
		end
	end
end

-- When: Details builds its windows from the saved settings the moment IT finishes loading (its ADDON_LOADED), so the skins have to
-- be there before that. This addon loads before Details (no dependency on purpose; "ApakUI..." comes first) and its frame
-- listens first, so the skins are installed when Details' files are all loaded and its start has not run yet.
local function TryInstall()
	if _G._detalhes and _G._detalhes.InstallSkin then
		Install(_G._detalhes)
		return true
	end
end

if not TryInstall() then
	local loader = CreateFrame('Frame')
	loader:RegisterEvent('ADDON_LOADED')
	loader:SetScript('OnEvent', function(self, _, name)
		if name == 'Details' then
			self:UnregisterAllEvents()
			TryInstall()
		end
	end)
end
