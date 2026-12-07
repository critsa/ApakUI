--[[ Encounter Bar: where the game's encounter bar (Xavius' Corruption and other boss bars) stands. Listed under
  Action Bars (EachBar.lua adds it). Same idea as the Extra Action page. --]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Slider, Heading = ns.Label, ns.Check, ns.Dropdown, ns.Slider, ns.Heading

local POINTS = ns.Points('BOTTOM')

function ns.EncounterBarPage(parent)
	Heading(parent, 'Encounter Bar')
	local AB = Core.Actionbars
	if not (AB and AB.db) then
		Label(parent, 'The Action Bars module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -50,
			'GameFontHighlight')
		return
	end
	local db = AB.db
	local function Changed()
		AB.ApplyEncounter()
	end
	-- Two places for the same bar: the game's own (moved and scaled here) and our copy inside the Player and Target
	-- frames. Either can be off, never both (the bar would not show at all).
	local UFm = ns.UF()
	local function FrameBarOn()
		return not (UFm and UFm.db) or UFm.db.units.player.bossBar ~= false
	end
	local Notice = ns.Notice(parent, 314, -56, 260)
	Check(parent, "Show the game's encounter bar", 16, -50, function()
		return not db.encounterOff
	end, function(value)
		if not value and not FrameBarOn() then
			Notice('Keep at least one encounter bar on.')
			return false
		end
		db.encounterOff = not value
		Changed()
	end)
	if UFm and UFm.db then
		Check(parent, 'Show it on the Player frame', 300, -50, function()
			return FrameBarOn()
		end, function(value)
			if not value and db.encounterOff then
				Notice('Keep at least one encounter bar on.')
				return false
			end
			UFm.db.units.player.bossBar = value
		end, true)
	end
	Check(parent, 'Place it myself  |cff999999(off: the game decides where it appears)|r', 16, -110, function()
		return db.encounterMove
	end, function(value)
		if value and AB.CaptureEncounter then
			AB.CaptureEncounter() -- starts where the game has it, so it does not jump
		end
		db.encounterMove = value
		Changed()
	end)
	local point = Dropdown(parent, 'Screen point', 16, -156, POINTS, function()
		return db.encounterPoint or 'BOTTOM'
	end, function(value)
		db.encounterPoint = value
		Changed()
	end)
	local offsetX = Slider(parent, 'X offset  |cff999999(px, + = right)|r', 16, -216, { -2000, 2000 }, 1, function()
		return db.encounterX or 0
	end, function(value)
		db.encounterX = value
		Changed()
	end, nil, 100)
	local offsetY = Slider(parent, 'Y offset  |cff999999(px, + = up)|r', 16, -268, { -1200, 1200 }, 1, function()
		return db.encounterY or 230
	end, function(value)
		db.encounterY = value
		Changed()
	end, nil, 100)
	local scale = Slider(parent, 'Scale  |cff999999(%)|r', 16, -320, { 50, 200 }, 5, function()
		return db.encounterScale or 100
	end, function(value)
		db.encounterScale = value
		Changed()
	end)
	ns.EnableWhen(function()
		return db.encounterMove
	end, point, offsetX, offsetY, scale)
	-- The height of the encounter bar drawn on the Player and Target frames (one value for both).
	local UF = ns.UF
	if UF() and UF().db then
		local height = Slider(parent, 'Bar height on the Player / Target frames', 300, -320, UF().Limits.bossHeight, 0.5, function()
			return UF().db.units.player.bossHeight
		end, function(value)
			UF().db.units.player.bossHeight = value
			UF().db.units.target.bossHeight = value
			UF().Apply()
		end)
		parent.apakHeight = height
	end
	if UF() and UF().db then
		ns.EnableWhen(FrameBarOn, parent.apakHeight)
	end
	-- The text of the bar on the Player frame: its own font and size (unset: the frame's). Unlock the frames to see a sample number.
	if UF() and UF().db then
		local player = UF().db.units.player
		local function Own()
			player.textFont = player.textFont or {}
			player.textFont.alt = player.textFont.alt or {}
			return player.textFont.alt
		end
		local font = Dropdown(parent, 'Text font  |cff999999(on the Player frame)|r', 16, -376, ns.KeepOpen(function()
			local list = { { '', "The frame's font (default)" } }
			for _, name in ipairs(UF().MediaList('font')) do
				list[#list + 1] = { name, name }
			end
			return list
		end), function()
			return player.textFont and player.textFont.alt and player.textFont.alt.font or ''
		end, function(value)
			Own().font = value ~= '' and value or nil
			UF().ApplyMedia()
		end)
		local textSize = Slider(parent, 'Text size', 300, -376, UF().Limits.fontSize, 1, function()
			return player.textFont and player.textFont.alt and player.textFont.alt.size or player.fontSize
		end, function(value)
			Own().size = value
			UF().ApplyMedia()
		end)
		ns.EnableWhen(FrameBarOn, font, textSize)
	end
	Label(parent, '|cff999999The bar the game shows for some boss fights (Xavius\' Corruption and others). "Unlock frames" (top right) shows a sample of where it would appear; drag it to move it: this turns "Place it myself" on.|r',
		16, -440, 'GameFontHighlightSmall', 590)
end
