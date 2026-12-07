--[[ While frames are unlocked: a small window at the top of the screen with
"Lock frames" and "Grid". The grid is for lining frames up: 64 columns
and 36 rows over the whole screen, the two centre lines in yellow.
Nothing here exists until frames are first unlocked.
--]]

local _, ns = ...

local popup, grid
local gridWanted = false -- remembered while the game runs

-- The grid. Built again if the screen size changed
-- (UI scale, window size), so the lines always meet the edges.
local COLUMNS, ROWS = 64, 36
local function BuildGrid()
	local width, height = GetScreenWidth(), GetScreenHeight()
	if grid and grid.width == width and grid.height == height then
		return grid
	end
	if grid then
		grid:Hide()
	end
	grid = CreateFrame('Frame', 'ApakUI_Grid', UIParent)
	grid:SetAllPoints(UIParent)
	grid:SetFrameStrata('BACKGROUND')
	grid.width, grid.height = width, height
	grid.lines = {}
	local w, h = width / COLUMNS, height / ROWS
	for i = 0, COLUMNS do
		local line = grid:CreateTexture(nil, 'BACKGROUND')
		grid.lines[#grid.lines + 1] = line
		if i == COLUMNS / 2 then
			line:SetColorTexture(1, 1, 0, 0.5)
		else
			line:SetColorTexture(1, 1, 1, 0.15)
		end
		line:SetPoint('TOPLEFT', grid, 'TOPLEFT', i * w - 1, 0)
		line:SetPoint('BOTTOMRIGHT', grid, 'BOTTOMLEFT', i * w + 1, 0)
	end
	for i = 0, ROWS do
		local line = grid:CreateTexture(nil, 'BACKGROUND')
		grid.lines[#grid.lines + 1] = line
		if i == ROWS / 2 then
			line:SetColorTexture(1, 1, 0, 0.5)
		else
			line:SetColorTexture(1, 1, 1, 0.15)
		end
		line:SetPoint('TOPLEFT', grid, 'TOPLEFT', 0, -i * h + 1)
		line:SetPoint('BOTTOMRIGHT', grid, 'TOPRIGHT', 0, -i * h - 1)
	end
	return grid
end

local function ShowGrid(show)
	if show then
		BuildGrid():Show()
	elseif grid then
		grid:Hide()
	end
end

local function BuildPopup()
	popup = CreateFrame('Frame', 'ApakUI_UnlockPopup', UIParent)
	popup:SetSize(300, 96)
	popup:SetPoint('TOP', UIParent, 'TOP', 0, -40)
	popup:SetFrameStrata('DIALOG')
	popup:EnableMouse(true)
	popup:SetMovable(true)
	popup:RegisterForDrag('LeftButton')
	popup:SetScript('OnDragStart', popup.StartMoving)
	popup:SetScript('OnDragStop', popup.StopMovingOrSizing)
	popup:SetBackdrop({
		bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
		edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
		edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	popup:SetBackdropColor(0.07, 0.07, 0.09, 0.95)
	popup:SetBackdropBorderColor(0.5, 0.55, 0.6)

	local title = popup:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
	title:SetPoint('TOP', 0, -9)
	title:SetText('ApakUI: frames unlocked')

	-- Which parts show and can be moved (all checked to start with). Unchecked ones are hidden until locked.
	local GROUPS = {
		{ 'main', 'Player / Target / Focus (and Pet, ToT)' },
		{ 'boss', 'Boss frames' },
		{ 'bars', 'Bars (cast bars, encounter bar, extra action)' },
		{ 'party', 'Party frames' },
		{ 'raid', 'Raid 1-30  |cff999999(one raid shows at a time)|r' },
		{ 'raid40', 'Raid 31+' },
	}
	local drop = CreateFrame('Frame', 'ApakUI_UnlockDropdown', popup, 'UIDropDownMenuTemplate')
	drop:SetPoint('TOP', popup, 'TOP', 0, -26)
	UIDropDownMenu_SetWidth(drop, 240)
	local function Summary()
		local on = 0
		for _, group in ipairs(GROUPS) do
			if ns.unlockGroups[group[1]] ~= false then
				on = on + 1
			end
		end
		return on == #GROUPS and 'Moving: everything' or (on == 0 and 'Moving: nothing' or ('Moving: ' .. on .. ' of ' .. #GROUPS))
	end
	UIDropDownMenu_Initialize(drop, function()
		for _, group in ipairs(GROUPS) do
			local info = UIDropDownMenu_CreateInfo()
			info.text = group[2]
			info.isNotRadio = true
			info.keepShownOnClick = true
			info.checked = ns.unlockGroups[group[1]] ~= false
			info.func = function()
				ns.unlockGroups[group[1]] = not (ns.unlockGroups[group[1]] ~= false)
				if ns.unlockGroups[group[1]] and (group[1] == 'raid' or group[1] == 'raid40') then
					ns.raidPick = group[1] -- (ticked last: it is the one that shows)
				end
				UIDropDownMenu_SetText(drop, Summary())
				ns.SetLocked(false) -- again: the unchecked parts go back to their locked state
			end
			UIDropDownMenu_AddButton(info)
		end
	end)
	UIDropDownMenu_SetText(drop, Summary())
	popup.Drop, popup.Summary = drop, Summary

	local lock = CreateFrame('Button', nil, popup, 'UIPanelButtonTemplate')
	lock:SetSize(120, 22)
	lock:SetPoint('BOTTOMLEFT', 14, 10)
	lock:SetText('Lock frames')
	lock:SetScript('OnClick', function()
		ns.SetLocked(true) -- closes this window too (see the hook below)
	end)

	local check = CreateFrame('CheckButton', nil, popup, 'UICheckButtonTemplate')
	check:SetSize(26, 26)
	check:SetPoint('LEFT', lock, 'RIGHT', 30, 0)
	local label = check:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	label:SetPoint('LEFT', check, 'RIGHT', 2, 0)
	label:SetText('Grid')
	check:SetScript('OnClick', function(self)
		gridWanted = self:GetChecked() and true or false
		ShowGrid(gridWanted)
	end)
	popup.Grid = check
end

-- Follows every lock/unlock, wherever it comes from (/apaui, this window,
-- or the automatic lock when combat starts).
hooksecurefunc(ns, 'SetLocked', function()
	local unlocked = ns.db and not ns.db.locked
	if unlocked then
		if not popup then
			BuildPopup()
		end
		popup.Grid:SetChecked(gridWanted)
		UIDropDownMenu_SetText(popup.Drop, popup.Summary())
		popup:Show()
		ShowGrid(gridWanted)
	elseif popup then
		popup:Hide()
		ShowGrid(false)
	end
end)
