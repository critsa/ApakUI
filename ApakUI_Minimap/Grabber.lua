--[[ The icon grabber (artboard "Minimap buttons and icons Components"): every other minimap
button, the game's and the other addons' (LibDBIcon and the like), is collected into one bar under
the map, each in a rounded frame; the bar grows a row when the line is full. The buttons are the
owners' own: they are only moved (reparented) and dressed, so clicks and tooltips are theirs. Those
that must stay where they are go on a list (/apaui -> Minimap -> Buttons). Out of combat only. --]]

local _, ns = ...
local Parts = ns.Parts

-- (the gap between the buttons, the room between the icons and the bar's edge and the bar's corners are settings:
-- grabberGap, grabberPad, grabberRadius)

-- The game's own pieces of the minimap (dressed by Parts.lua, or left alone): never grabbed.
local SKIP_PATTERNS = { '^Mini[Mm]ap', '^GameTime', '^Queue', '^Garrison', '^TimeManager', '^GuildInstance',
	'^Battlefield', '^ObjectiveTracker', '^BuffFrame', '^TemporaryEnchant' }

local bar, pieces
local grabbed = {}   -- the buttons in the bar, in order
local original = {}  -- button -> { parent, points }
ns.knownButtons = {} -- every name seen, for the options list
local seen = {}

------------------------------------------------------------------------ the bar

local function Texture(frame, layer, name)
	local piece = Parts[name]
	local texture = frame:CreateTexture(nil, layer)
	texture:SetTexture(ns.Media.Parts)
	return texture, piece
end

-- The bar: the plain black background the action bar frames have, with rounded corners (a radius setting) and an opacity
-- setting of its own. It is made of a middle, a top and a bottom strip and four corner pieces (a quarter disc each).
local function Bar()
	if bar then
		return bar
	end
	bar = CreateFrame('Frame', nil, Minimap)
	bar:SetFrameLevel(Minimap:GetFrameLevel() + 1)
	bar.pieces = {}
	local function Piece(corner)
		local piece = bar:CreateTexture(nil, 'BACKGROUND')
		if corner then
			piece:SetTexture(ns.Media.Corner)
			piece:SetTexCoord(corner[1], corner[2], corner[3], corner[4])
		else
			piece:SetColorTexture(0, 0, 0, 1)
		end
		bar.pieces[#bar.pieces + 1] = piece
		return piece
	end
	bar.mid, bar.top, bar.bottom = Piece(), Piece(), Piece()
	bar.tl, bar.tr = Piece({ 0, 1, 0, 1 }), Piece({ 1, 0, 0, 1 })
	bar.bl, bar.br = Piece({ 0, 1, 1, 0 }), Piece({ 1, 0, 1, 0 })
	return bar
end

-- The pieces for a radius of `r` px (0: a plain rectangle) and an opacity.
local function ShapeBar(frame, r, alpha)
	r = math.max(0, math.min(r, 20))
	frame.mid:ClearAllPoints()
	frame.mid:SetPoint('TOPLEFT', frame, 'TOPLEFT', 0, -r)
	frame.mid:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', 0, r)
	for _, strip in ipairs({ { frame.top, 'TOP' }, { frame.bottom, 'BOTTOM' } }) do
		local piece, side = strip[1], strip[2]
		piece:ClearAllPoints()
		piece:SetPoint(side .. 'LEFT', frame, side .. 'LEFT', r, 0)
		piece:SetPoint(side .. 'RIGHT', frame, side .. 'RIGHT', -r, 0)
		piece:SetHeight(math.max(r, 0.01))
		piece:SetShown(r > 0)
	end
	for _, corner in ipairs({ { frame.tl, 'TOPLEFT' }, { frame.tr, 'TOPRIGHT' }, { frame.bl, 'BOTTOMLEFT' }, { frame.br, 'BOTTOMRIGHT' } }) do
		corner[1]:ClearAllPoints()
		corner[1]:SetPoint(corner[2], frame, corner[2])
		corner[1]:SetSize(math.max(r, 0.01), math.max(r, 0.01))
		corner[1]:SetShown(r > 0)
	end
	for _, piece in ipairs(frame.pieces) do
		piece:SetAlpha(alpha)
	end
end

------------------------------------------------------------------------ dressing a button

-- Pictures of the button that are its own round frame: hidden, ours replaces them.
local function OwnFrame(texture)
	local path = texture.GetTexture and texture:GetTexture()
	if type(path) ~= 'string' then
		return false
	end
	path = path:lower()
	return path:find('trackingborder', 1, true) or path:find('minimap%-background') or path:find('minimapborder', 1, true)
end

local function Dress(button)
	if not button.apakBack then
		button.apakBack = button:CreateTexture(nil, 'BACKGROUND', nil, -8)
		-- the same dark background as the bar (and the action bar frames), in the frame's rounded shape (a plain
		-- square would stick out past the frame's cut corners)
		button.apakBack:SetTexture(ns.Media.Parts)
		local back = Parts.grabBack
		button.apakBack:SetTexCoord(back[1], back[2], back[3], back[4])
		button.apakBack:SetVertexColor(0, 0, 0, 1)
		button.apakFrame = button:CreateTexture(nil, 'OVERLAY', nil, 7)
		button.apakFrame:SetTexture(ns.Media.Parts)
		local border = Parts.grabBorder
		button.apakFrame:SetTexCoord(border[1], border[2], border[3], border[4])
	end
	-- Their art keeps its own proportions (the button is a square, the frame a little wider than high).
	local w = button:GetWidth()
	-- (the backing piece is cut a little larger in the sheet (42 x 40) than the frame (41 x 39): same scale for both)
	for _, texture in ipairs({ button.apakBack, button.apakFrame }) do
		local cell = texture == button.apakBack and Parts.grabBack or Parts.grabBorder
		texture:ClearAllPoints()
		texture:SetPoint('CENTER')
		texture:SetSize(w * cell[5] / 41, w * 35.2 / 37.2 * cell[6] / 39)
	end
	button.apakBack:SetAlpha(1) -- always fully opaque: the bar's opacity setting is only for the bar
	button.apakBack:Show()
	button.apakFrame:Show()
	for _, key in ipairs({ 'border', 'background', 'overlay', 'Border', 'Background' }) do
		local texture = button[key]
		if type(texture) == 'table' and texture.SetAlpha then
			texture:SetAlpha(0)
		end
	end
	for _, region in ipairs({ button:GetRegions() }) do
		if region ~= button.apakBack and region ~= button.apakFrame and region.GetObjectType
			and region:GetObjectType() == 'Texture' and OwnFrame(region) then
			region:SetAlpha(0)
		end
	end
	local icon = button.icon or button.Icon
	if icon and icon.SetSize then
		icon:ClearAllPoints()
		icon:SetPoint('CENTER')
		icon:SetSize(button:GetWidth() - 10, button:GetHeight() - 10)
	end
end

local function Undress(button)
	if button.apakBack then
		button.apakBack:Hide()
		button.apakFrame:Hide()
	end
end

------------------------------------------------------------------------ finding and moving

-- (the game's own world map button, at the top right of the cluster, is an ordinary button to us: it goes in the bar)
local COLLECT = { MiniMapWorldMapButton = true }

local function Skip(name)
	if COLLECT[name] then
		return false
	end
	for _, pattern in ipairs(SKIP_PATTERNS) do
		if name:find(pattern) then
			return true
		end
	end
	return false
end

local function Candidate(frame)
	local name = frame.GetName and frame:GetName()
	if not name or frame == bar or Skip(name) or (ns.dressed and ns.dressed[frame]) then
		return nil
	end
	local kind = frame:GetObjectType()
	if kind ~= 'Button' and kind ~= 'CheckButton' then
		return nil
	end
	if not (frame:HasScript('OnClick') and frame:GetScript('OnClick')) and not name:find('^LibDBIcon10_') then
		return nil
	end
	local w, h = frame:GetSize()
	if w < 18 or w > 60 or h < 18 or h > 60 then
		return nil
	end
	return name
end

local function Release(button)
	local saved = original[button]
	if not saved then
		return
	end
	Undress(button)
	button:SetParent(saved.parent)
	button:ClearAllPoints()
	for _, point in ipairs(saved.points) do
		button:SetPoint(point[1], point[2], point[3], point[4], point[5])
	end
	button:SetSize(saved.w, saved.h)
	original[button] = nil
end

local function Grab(button)
	if original[button] then
		return
	end
	local points = {}
	for index = 1, button:GetNumPoints() do
		points[index] = { button:GetPoint(index) }
	end
	local w, h = button:GetSize()
	original[button] = { parent = button:GetParent(), points = points, w = w, h = h }
	button:SetParent(bar)
	button:SetFrameLevel(bar:GetFrameLevel() + 2)
end

local pending

--- Looks for buttons, grabs and releases them, and lays the bar out.
function ns.ApplyGrabber()
	local db = ns.db
	if InCombatLockdown() then
		pending = true
		return
	end
	local frame = Bar()
	local on = ns.Flag('parts') and db.grabber ~= false
	local candidates = {}
	if on then
		for _, parent in ipairs({ Minimap, _G.MinimapBackdrop, _G.MinimapCluster }) do
			if parent and parent.GetChildren then
				for _, child in ipairs({ parent:GetChildren() }) do
					local name = Candidate(child)
					if name then
						candidates[#candidates + 1] = child
						if not seen[name] then
							seen[name] = true
							ns.knownButtons[#ns.knownButtons + 1] = name
						end
					end
				end
			end
		end
	end
	-- Those already in the bar stay candidates too (their parent is the bar now).
	for _, button in ipairs(grabbed) do
		local name = button:GetName()
		local listed = false
		for _, other in ipairs(candidates) do
			if other == button then
				listed = true
			end
		end
		if not listed then
			candidates[#candidates + 1] = button
		end
	end
	local keep = db.grabberIgnore or {}
	for _, button in ipairs(grabbed) do
		Release(button)
	end
	grabbed = {}
	for _, button in ipairs(candidates) do
		local name = button:GetName()
		if on and not keep[name] then
			Grab(button)
			grabbed[#grabbed + 1] = button
		end
	end
	if #grabbed == 0 then
		frame:Hide()
		return
	end
	-- Layout: as many to a row as the bar is wide (the header's width), the bar grows a row at a time.
	-- The bar's width is the setting (0: the header's); the button size decides how many fit in a row.
	local D = db.size or 160
	local W = (db.grabberWidth and db.grabberWidth > 0) and db.grabberWidth or math.max(150, D * 1.03)
	local bw = db.grabberSize or 34
	local bh = bw -- square: the addons' pictures are not stretched
	local GAP = db.grabberGap or 4 -- between the buttons
	local MARGIN = db.grabberPad or 5 -- from the buttons to the edge of the bar
	local cols = math.max(1, math.floor((W - 2 * MARGIN + GAP) / (bw + GAP)))
	local rows = math.ceil(#grabbed / cols)
	local height = rows * (bh + GAP) - GAP + 2 * MARGIN
	frame:SetSize(W, height)
	-- the background: rounded corners, and how see-through it is
	ShapeBar(frame, db.grabberRadius or 6, math.max(0, math.min(1, (db.grabberAlpha or 100) / 100)))
	local fromRight, up = db.grabberFill == 'left', db.grabberThen == 'up'
	frame:ClearAllPoints()
	-- Growing down: the top edge stands at the line under the map. Growing up: the bottom edge does.
	frame:SetPoint(up and 'BOTTOM' or 'TOP', Minimap, 'CENTER', db.grabberX or 0, -(D / 2 + 16) + (db.grabberY or 0))
	for index, button in ipairs(grabbed) do
		local row, col = math.floor((index - 1) / cols), (index - 1) % cols
		button:ClearAllPoints()
		-- the first button of a row is always the "room round the icons" from the edge it fills from
		local x = fromRight and (W - MARGIN - bw - col * (bw + GAP)) or (MARGIN + col * (bw + GAP))
		local y = up and (height - MARGIN - bh - row * (bh + GAP)) or (MARGIN + row * (bh + GAP))
		button:SetPoint('TOPLEFT', frame, 'TOPLEFT', x, -y)
		button:SetSize(bw, bh)
		button:Show()
		Dress(button)
	end
	frame:Show()
end

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent', function(_, event)
	if event == 'PLAYER_REGEN_ENABLED' then
		if pending then
			pending = false
			ns.ApplyGrabber()
		end
		return
	end
	-- Other addons make their buttons a little after the game is up: look again a few times.
	ns.ApplyGrabber()
	if C_Timer and C_Timer.After then
		for _, seconds in ipairs({ 2, 5, 10 }) do
			C_Timer.After(seconds, function()
				ns.ApplyGrabber()
			end)
		end
	end
end)
