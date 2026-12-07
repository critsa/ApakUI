--[[ The encounter bar: the bar the game shows for some boss fights (Xavius' Corruption, and others), the
  "alternate power bar". By default the game places it; with "Place it myself" (/apaui > Encounter Bar) it stands
  where the settings say. While the unit frames are unlocked a sample shows where it would appear, and you can drag
  it. Nothing is dressed or changed besides the place and the scale. --]]

local _, ns = ...

local function Bar()
	return _G.PlayerPowerBarAlt
end

local preview

local EVENTS = { 'UNIT_POWER_BAR_SHOW', 'UNIT_POWER_BAR_HIDE', 'PLAYER_ENTERING_WORLD' }

--- Puts the bar where the settings say (nothing when the game decides). "Off": the game's bar never shows.
function ns.ApplyEncounter()
	local db = ns.db
	local bar = Bar()
	if bar and bar.RegisterEvent then
		if db.encounterOff then
			for _, event in ipairs(EVENTS) do
				bar:UnregisterEvent(event)
			end
			bar.apakOff = true
			bar:Hide()
		else
			-- (oUF switches these off when the Player frame has its own copy of the bar: back on, so both can show)
			for _, event in ipairs(EVENTS) do
				bar:RegisterEvent(event)
			end
			if bar.apakOff then
				bar.apakOff = false
				if _G.UnitPowerBarAlt_UpdateAll then
					_G.UnitPowerBarAlt_UpdateAll(bar)
				end
			end
		end
	end
	if db.encounterOff then
		if preview then
			preview:Hide()
		end
		return
	end
	if db.encounterMove and bar then
		local point = db.encounterPoint or 'BOTTOM'
		-- (this bar is not secure: it can move in a fight too)
		bar.ignoreFramePositionManager = true
		bar:ClearAllPoints()
		bar:SetPoint(point, UIParent, point, db.encounterX or 0, db.encounterY or 230)
		bar:SetScale((db.encounterScale or 100) / 100)
	end
	if preview then
		-- The sample stands where the bar does: from the settings when "Place it myself" is on (also after a
		-- drop), else on the game's bar, or on a default place when the game has not put the bar anywhere yet.
		preview:ClearAllPoints()
		if db.encounterMove then
			local point = db.encounterPoint or 'BOTTOM'
			preview:SetPoint(point, UIParent, point, db.encounterX or 0, db.encounterY or 230)
			preview:SetScale((db.encounterScale or 100) / 100)
		elseif bar and bar.GetCenter and bar:GetCenter() then
			preview:SetPoint('CENTER', bar, 'CENTER')
			preview:SetScale(bar:GetScale())
		else
			preview:SetPoint('BOTTOM', UIParent, 'BOTTOM', 0, 230)
			preview:SetScale(1)
		end
	end
end

--- "Place it myself" was just ticked: start from where the game has the bar now, so it does not jump.
function ns.CaptureEncounter()
	local db = ns.db
	local bar = Bar()
	if not bar or db.encounterSet then
		return
	end
	local point = db.encounterPoint or 'BOTTOM'
	local x, y = ns.OffsetOf(bar, point)
	if x then
		db.encounterX, db.encounterY = math.floor(x + 0.5), math.floor(y + 0.5)
		db.encounterSet = true
	end
end

local function Preview()
	if preview then
		return preview
	end
	preview = CreateFrame('Frame', nil, UIParent)
	preview:SetFrameStrata('HIGH')
	preview:SetSize(256, 40)
	preview.back = preview:CreateTexture(nil, 'BACKGROUND')
	preview.back:SetAllPoints()
	preview.back:SetColorTexture(0, 0, 0, 0.6)
	preview.fill = preview:CreateTexture(nil, 'ARTWORK')
	preview.fill:SetPoint('TOPLEFT', 4, -4)
	preview.fill:SetPoint('BOTTOMLEFT', 4, 4)
	preview.fill:SetWidth(150)
	preview.fill:SetColorTexture(0.75, 0.1, 0.45, 0.9)
	preview.label = preview:CreateFontString(nil, 'OVERLAY')
	preview.label:SetFont(STANDARD_TEXT_FONT, 14, 'OUTLINE')
	preview.label:SetPoint('CENTER')
	preview.label:SetText('Encounter bar')
	preview:Hide()
	local bar = Bar()
	if bar then
		preview:SetPoint('CENTER', bar, 'CENTER')
	else
		preview:SetPoint('BOTTOM', UIParent, 'BOTTOM', 0, 230)
	end
	ns.MakeDraggable(preview, 'encounter', ns.ApplyEncounter)
	return preview
end

function ns.SetEncounterPreview(show)
	if show and not ns.db.encounterOff then
		Preview():Show()
		ns.ApplyEncounter()
	elseif preview then
		preview:Hide()
	end
end

-- The game puts it back now and then (a new boss, a loading screen, a resize): ours goes again.
for _, name in ipairs({ 'UIParent_ManageFramePositions', 'UnitPowerBarAlt_SetUp' }) do
	if _G[name] then
		hooksecurefunc(name, ns.ApplyEncounter)
	end
end
if Bar() and Bar().HookScript then
	Bar():HookScript('OnShow', ns.ApplyEncounter)
end

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:SetScript('OnEvent', function()
	ns.ApplyEncounter()
end)

local UF = ApakUI.UnitFrames
if UF and UF.SetLocked then
	hooksecurefunc(UF, 'SetLocked', function()
		ns.SetEncounterPreview(UF.db and not UF.db.locked and UF.GroupConfig('bars'))
	end)
end

ns.ApplyEncounter()
