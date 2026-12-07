--[[ The statues at the two ends of the main bar (artboard "Action Bars", "sidebar artwork"):
a gryphon, a wolf or a wyvern, each side its own, facing the bar (or away from it). They stand
on the main bar's panel level, bottom edges even with the bar's, and go away with the bar.
Each stands beside the frame of a bar and follows it (or is placed on the screen). --]]

local _, ns = ...
local Media = ns.Media

-- Which way each statue looks in the art (the left one must face the bar: right).
local LOOKS_LEFT = { gryphon = true, wyvern = true, wolf = true }

local statues = {} -- 'left' and 'right'

-- A frame is only above another in the same strata: a statue goes into the highest strata the bars use.
local STRATA = { 'WORLD', 'BACKGROUND', 'LOW', 'MEDIUM', 'HIGH', 'DIALOG', 'FULLSCREEN', 'FULLSCREEN_DIALOG', 'TOOLTIP' }
local RANK = {}
for rank, name in ipairs(STRATA) do
	RANK[name] = rank
end
local HEIGHT = 110 -- px at 100 %: about three rows of buttons

local function Statue(side)
	local first, last = _G.ActionButton1, _G.ActionButton12
	if not (first and last) then
		return
	end
	-- A child of the screen, not of the main bar: the game draws a frame's children together with it, so a
	-- statue inside the main bar's frame stayed under the other bars' frames whatever its level (/apabars).
	local frame = CreateFrame('Frame', nil, UIParent)
	-- In front of the bars and their buttons, wherever they overlap (the statues take no clicks).
	frame:SetFrameLevel(first:GetFrameLevel() + 30)
	frame.texture = frame:CreateTexture(nil, 'ARTWORK')
	frame.texture:SetAllPoints()
	frame.side = side
	return frame
end

--- Dresses both sides after a setting changed (images and our own frames only).
function ns.ApplySide()
	local db = ns.db
	for _, side in ipairs({ 'left', 'right' }) do
		local Side = side == 'left' and 'Left' or 'Right'
		local name = db['side' .. Side]
		local piece = ns.Side[name]
		local frame = statues[side]
		if not frame then
			frame = Statue(side)
			statues[side] = frame
		end
		if frame then
			-- Above every bar (they have levels of their own), their buttons and our glows.
			-- Every frame of the bars that could cover it: buttons (and our art on them), their bar frames,
			-- and our panels.
			local frames = {}
			for _, prefix in ipairs(ns.Bars) do
				for index = 1, 12 do
					local button = _G[prefix .. index]
					if button then
						frames[#frames + 1] = button
						frames[#frames + 1] = button:GetParent() or button
						if button.apakArt then
							frames[#frames + 1] = button.apakArt
						end
					end
				end
			end
			if _G.MainMenuBar then
				frames[#frames + 1] = _G.MainMenuBar
			end
			for _, panel in pairs(ns.panels or {}) do
				frames[#frames + 1] = panel
				if panel.edges then
					frames[#frames + 1] = panel.edges
				end
			end
			local rank = RANK.MEDIUM
			for _, other in ipairs(frames) do
				rank = math.max(rank, RANK[other:GetFrameStrata()] or 0)
			end
			local top = 0
			for _, other in ipairs(frames) do
				if (RANK[other:GetFrameStrata()] or 0) == rank then
					top = math.max(top, other:GetFrameLevel())
				end
			end
			-- One strata above the highest the bars use: strata is the first thing the game sorts by, so nothing
			-- of the bars (whatever its parent or level) can be drawn over a statue.
			frame:SetFrameStrata(STRATA[math.min(rank + 1, #STRATA - 2)])
			frame:SetFrameLevel(top + 10)
			-- It goes with the main bar (a vehicle or an override bar replaces it).
			local bar = _G.MainMenuBar
			if not piece or (bar and not bar:IsShown()) then
				frame:Hide()
			else
				local height = HEIGHT * (db.sideSize or 100) / 100
				local scale = height / (piece[6] - 2 * ns.Side.pad)
				frame:SetSize(piece[5] * scale, piece[6] * scale)
				-- A statue faces the bar: the left one looks right, the right one left.
				local mirror = (side == 'left') == (LOOKS_LEFT[name] and true or false)
				if db['side' .. Side .. 'Face'] == 'out' then
					mirror = not mirror
				end
				frame.texture:SetTexture(Media.Sidebar)
				if mirror then
					frame.texture:SetTexCoord(piece[2], piece[1], piece[3], piece[4])
				else
					frame.texture:SetTexCoord(piece[1], piece[2], piece[3], piece[4])
				end
				-- On the screen, not on the bars: from the bottom centre, the statue's corner next to the bar.
				-- (The picture has a little transparent room round it: the art itself is what is put at x, y.)
				local room = ns.Side.pad * scale
				frame:ClearAllPoints()
				local barLeft, barTop, barWidth, barHeight
				local anchor = db['side' .. Side .. 'Anchor'] or 'main'
				if anchor ~= 'screen' and ns.OuterRect then
					barLeft, barTop, barWidth, barHeight = ns.OuterRect(anchor)
				end
				if barLeft then
					-- Beside the frame of a bar, flush with it, bottom / middle / top aligned: it follows the bar.
					local artWidth, artHeight = piece[5] * scale - 2 * room, piece[6] * scale - 2 * room
					local place = db['side' .. Side .. 'Place'] or (side == 'left' and 'left-bottom' or 'right-bottom')
					local at, align = place:match('^(%a+)-(%a+)$')
					local offsetX, offsetY = db['side' .. Side .. 'OffX'] or 0, db['side' .. Side .. 'OffY'] or 0
					local artLeft = at == 'left' and (barLeft - artWidth) or (barLeft + barWidth)
					local bottom = barTop - barHeight
					local artBottom = bottom
					if align == 'top' then
						artBottom = barTop - artHeight
					elseif align == 'middle' then
						artBottom = bottom + (barHeight - artHeight) / 2
					end
					frame:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', artLeft + offsetX - room, artBottom + offsetY - room)
				else
					-- On the screen: from the bottom centre, the statue's corner next to the bar.
					-- (The picture has a little transparent room round it: the art itself is what is put at x, y.)
					local x = db['side' .. Side .. 'PosX'] or (side == 'left' and -255 or 255)
					local y = db['side' .. Side .. 'PosY'] or 0
					if side == 'left' then
						frame:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOM', x + room, y - room)
					else
						frame:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOM', x - room, y - room)
					end
				end
				frame:Show()
			end
		end
	end
end

ns.statues = statues
ns.ApplySide()

-- The game and the other bars settle after login: look again a little later.
local settle = CreateFrame('Frame')
settle:RegisterEvent('PLAYER_ENTERING_WORLD')
settle:SetScript('OnEvent', function()
	ns.ApplySide()
	if _G.C_Timer then
		_G.C_Timer.After(1, ns.ApplySide)
		_G.C_Timer.After(4, ns.ApplySide)
	end
end)

-- /apabars: what the statues and the bars are made of (strata and levels), for finding out what covers a statue.
SLASH_APABARS1 = '/apabars'
SlashCmdList['APABARS'] = function()
	local function Line(name, frame)
		if frame and frame.GetFrameStrata then
			print(('|cff69ccf0%s|r  %s  level %d'):format(name, frame:GetFrameStrata(), frame:GetFrameLevel()))
		end
	end
	Line('statue left', statues.left)
	Line('statue right', statues.right)
	for _, prefix in ipairs(ns.Bars) do
		local button = _G[prefix .. 1]
		Line(prefix .. '1', button)
		Line('  parent', button and button:GetParent())
		Line('  art', button and button.apakArt)
	end
	for name, panel in pairs(ns.panels or {}) do
		Line('panel ' .. name, panel)
	end
end

-- The main bar going away (a vehicle) and coming back takes the statues with it.
if _G.MainMenuBar then
	_G.MainMenuBar:HookScript('OnShow', function()
		ns.ApplySide()
	end)
	_G.MainMenuBar:HookScript('OnHide', function()
		ns.ApplySide()
	end)
end

-- The game moves bars and gives them levels now and then: the statues stay on top.
if _G.MultiActionBar_Update then
	hooksecurefunc('MultiActionBar_Update', function()
		ns.ApplySide()
	end)
end
if _G.UIParent_ManageFramePositions then
	hooksecurefunc('UIParent_ManageFramePositions', function()
		ns.ApplySide()
	end)
end
