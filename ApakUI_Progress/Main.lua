--[[ The Progress Bars module: the bars, their events, and the game's own bars that they replace.

The events only mark the bars as needing a redraw; one redraw runs on the next frame, however many events came
(logging in sends dozens of faction updates). Nothing runs while nothing changes. --]]

local _, ns = ...
local Core = ApakUI

ns.db = Core:GetModuleDB('Progress', ns.Defaults)
Core.Progress = ns

local EXP_MODES = { 'xp', 'reputation', 'honor' }
local ONE_BAR_MODES = { 'xp', 'reputation', 'honor', 'artifact' }
local ARTIFACT_MODES = { 'artifact' }

local bars = {}
ns.bars = bars

--- (Re)makes the bars the settings ask for: two, or one that takes the artifact power too.
function ns.Rebuild()
	local db = ns.db
	local exp = bars.exp
	if not exp then
		exp = ns.Bar.New('exp', db.bars.exp, db.oneBar and ONE_BAR_MODES or EXP_MODES)
		bars.exp = exp
	end
	exp.db, exp.modes = db.bars.exp, db.oneBar and ONE_BAR_MODES or EXP_MODES
	local artifact = bars.artifact
	if not artifact then
		artifact = ns.Bar.New('artifact', db.bars.artifact, ARTIFACT_MODES)
		bars.artifact = artifact
	end
	artifact.db = db.bars.artifact
	artifact.frame:SetShown(not db.oneBar)
	ns.Apply()
end

--- After a setting changed (the settings window): every bar reads its settings again.
function ns.Apply()
	for _, bar in pairs(bars) do
		bar:Apply()
	end
end

-- The game's own bars (experience, reputation, honor, artifact) go to a frame that is never shown: they are not
-- removed, so the game keeps working with them, they only are not seen. (They are not secure frames.)
local GAME_BARS = { 'MainMenuExpBar', 'ReputationWatchBar', 'HonorWatchBar', 'ArtifactWatchBar' }
local hidden
local function HideGameBars()
	if not ns.db.hideGame then
		return
	end
	hidden = hidden or CreateFrame('Frame')
	hidden:Hide()
	for _, name in ipairs(GAME_BARS) do
		local frame = _G[name]
		if frame then
			frame:SetParent(hidden)
			frame.ignoreFramePositionManager = true
		end
	end
end

-- Events --------------------------------------------------------------------------------

local driver = CreateFrame('Frame')
ns.driver = driver -- (the simulator runs its redraw)

local function Redraw()
	driver:SetScript('OnUpdate', nil)
	for _, bar in pairs(bars) do
		if bar.frame:IsShown() then
			bar:Update()
		end
	end
end

local function Dirty()
	driver:SetScript('OnUpdate', Redraw)
end
ns.Dirty = Dirty

for _, event in ipairs({ 'PLAYER_ENTERING_WORLD', 'UPDATE_EXHAUSTION', 'PLAYER_UPDATE_RESTING', 'PLAYER_XP_UPDATE',
	'UPDATE_FACTION', 'HONOR_XP_UPDATE', 'HONOR_LEVEL_UPDATE', 'ARTIFACT_XP_UPDATE' }) do
	driver:RegisterEvent(event)
end
driver:RegisterUnitEvent('UNIT_INVENTORY_CHANGED', 'player') -- (an artifact weapon put on or taken off)
driver:SetScript('OnEvent', Dirty)

-- The frames' unlock window: while "bars" is unlocked the bars can be dragged.
local UF = Core.UnitFrames
if UF and UF.SetLocked then
	hooksecurefunc(UF, 'SetLocked', function()
		ns.unlocked = (UF.db and not UF.db.locked and UF.GroupConfig('bars')) and true or false
		ns.Apply()
	end)
	ns.unlocked = (UF.db and not UF.db.locked and UF.GroupConfig('bars')) and true or false
end

Core:OnProfileChanged(function()
	ns.db = Core:GetModuleDB('Progress', ns.Defaults)
	ns.Rebuild()
end)

HideGameBars()
ns.Rebuild()
