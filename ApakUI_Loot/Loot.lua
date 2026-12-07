--[[ The loot roll windows and the alert pop-ups: where they stand and how big they are.

The game keeps the roll windows in GroupLootContainer (a frame 256 wide that grows 100 px for every window; the windows
hang from it, but are children of the screen, not of it) and the alerts in AlertFrame (a 10 x 10 anchor; every
alert is stacked on the one under it). Neither is protected, so all of this works in a fight too.

What is changed, and only that:
  - the container and the anchor are put where the settings say (the container keeps off the game's frame placing);
  - the scale is set on the container AND on each window / alert (they are not its children: a scale on the container
    alone does nothing to them: this is what the Dominos module missed); the opacity on the roll windows;
  - the distance between the roll windows is the container's `reservedSize`;
  - "alerts stack above the roll windows" is the game's order; off, the alert system that does it is told to skip them.
While the unit frames are unlocked a sample of each shows where it stands, and drags. --]]

local _, ns = ...
local Core = ApakUI

ns.db = Core:GetModuleDB('Loot', ns.Defaults)
Core.Loot = ns

local ROLL_WIDTH, ROLL_HEIGHT = 277, 67 -- a roll window, as the game draws it
local ALERT_WIDTH, ALERT_HEIGHT = 276, 96 -- a loot-won alert
local ANCHOR_HEIGHT, ALERT_GAP = 10, 10   -- the game's alert anchor, and the gap it leaves under the first alert

local function Scale(db)
	return db.scale > 0 and db.scale or 1
end

--- The bottom centre of `frame` on `db.point` of the screen, `db.x`, `db.y` away (screen px), at the scale of `db`.
local function Place(frame, db)
	local scale = Scale(db)
	frame:SetScale(scale)
	frame:ClearAllPoints()
	frame:SetPoint('BOTTOM', UIParent, db.point, db.x / scale, db.y / scale)
end

-- Roll windows -----------------------------------------------------------------------------

--- Scale and opacity of the windows the container holds now (the game calls this whenever they change).
local function StyleRolls(container)
	local db = ns.db.roll
	local scale = Scale(db)
	for _, frame in pairs(container.rollFrames or {}) do
		frame:SetScale(scale)
		frame:SetAlpha(db.opacity)
	end
end

function ns.ApplyRolls()
	local container = _G.GroupLootContainer
	if not container then
		return
	end
	container.ignoreFramePositionManager = true -- (the game would put it back at the action bars)
	local db = ns.db.roll
	Place(container, db)
	container.reservedSize = db.spacing
	if _G.GroupLootContainer_Update then
		_G.GroupLootContainer_Update(container) -- (places the windows by the new spacing; the hook below styles them)
	else
		StyleRolls(container)
	end
end

if _G.GroupLootContainer_Update then
	hooksecurefunc('GroupLootContainer_Update', function(container)
		if container == _G.GroupLootContainer then
			StyleRolls(container)
		end
	end)
end

-- Alerts -----------------------------------------------------------------------------------

local function Systems()
	local alerts = _G.AlertFrame
	return alerts and alerts.alertFrameSubSystems or {}
end

--- The alerts on the screen now get the scale (the game calls UpdateAnchors whenever one comes, goes or moves).
local function StyleAlerts()
	local scale = Scale(ns.db.alerts)
	for _, system in ipairs(Systems()) do
		local pool = system.alertFramePool
		if pool and pool.EnumerateActive then
			for alert in pool:EnumerateActive() do
				alert:SetScale(scale)
			end
		end
	end
end

function ns.ApplyAlerts()
	local alerts = _G.AlertFrame
	if not alerts then
		return
	end
	alerts.ignoreFramePositionManager = true
	Place(alerts, ns.db.alerts)
	-- The game's order puts the alerts above the roll windows while they show (a system that only passes the
	-- container on as the place to stack on). Off: that system passes on what it was given.
	for _, system in ipairs(Systems()) do
		if system.anchorFrame and system.anchorFrame == _G.GroupLootContainer then
			system.apakAdjust = system.apakAdjust or system.AdjustAnchors
			if ns.db.alertsOnRolls then
				system.AdjustAnchors = system.apakAdjust
			else
				system.AdjustAnchors = function(_, relative)
					return relative
				end
			end
		end
	end
	if alerts.UpdateAnchors then
		alerts:UpdateAnchors()
	end
	StyleAlerts()
end

if _G.AlertFrame and _G.AlertFrame.UpdateAnchors then
	hooksecurefunc(_G.AlertFrame, 'UpdateAnchors', StyleAlerts)
end

-- Samples while the frames are unlocked ---------------------------------------------------------

local samples = {}
ns.samples = samples -- (the simulator looks at them)

local function NewSample(label, width, height)
	local sample = CreateFrame('Frame', nil, UIParent)
	sample:SetFrameStrata('HIGH')
	sample:SetSize(width, height)
	sample:SetMovable(true)
	sample:EnableMouse(true)
	sample:SetClampedToScreen(true)
	sample:RegisterForDrag('LeftButton')
	sample.back = sample:CreateTexture(nil, 'BACKGROUND')
	sample.back:SetAllPoints()
	sample.back:SetColorTexture(0.1, 0.1, 0.1, 0.85)
	sample.text = sample:CreateFontString(nil, 'OVERLAY')
	sample.text:SetFont(STANDARD_TEXT_FONT, 14, 'OUTLINE')
	sample.text:SetPoint('CENTER')
	sample.text:SetText(label)
	sample:SetScript('OnDragStart', function(self)
		self:StartMoving()
	end)
	sample:Hide()
	return sample
end

--- After a drop: the settings get the place of the stack's bottom centre. `below`: how far under the sample's centre
-- the stack's bottom is, in the sample's own px.
local function Dropped(sample, db, below)
	sample:StopMovingOrSizing()
	local ratio = sample:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local cx, cy = sample:GetCenter()
	if cx then
		local point = db.point
		local width, height = UIParent:GetWidth(), UIParent:GetHeight()
		local ux = (point:find('LEFT') and 0) or (point:find('RIGHT') and width) or width / 2
		local uy = (point:find('BOTTOM') and 0) or (point:find('TOP') and height) or height / 2
		db.x = math.floor(cx * ratio - ux + 0.5)
		db.y = math.floor(cy * ratio - below * ratio - uy + 0.5)
	end
	ns.Apply()
	if ns.OnDropped then
		ns.OnDropped()
	end
end

local function Samples()
	if not samples.roll then
		samples.roll = NewSample('Loot roll windows  (drag)', ROLL_WIDTH, ROLL_HEIGHT)
		samples.roll:SetScript('OnDragStop', function(self)
			Dropped(self, ns.db.roll, ns.db.roll.spacing / 2)
		end)
		samples.alerts = NewSample('Alerts  (drag)', ALERT_WIDTH, ALERT_HEIGHT)
		samples.alerts:SetScript('OnDragStop', function(self)
			Dropped(self, ns.db.alerts, ALERT_HEIGHT / 2 + ALERT_GAP + ANCHOR_HEIGHT)
		end)
	end
	return samples
end

local function PlaceSamples()
	local roll, alerts = ns.db.roll, ns.db.alerts
	local sample = samples.roll
	sample:ClearAllPoints()
	sample:SetScale(Scale(roll))
	sample:SetPoint('CENTER', _G.GroupLootContainer, 'BOTTOM', 0, roll.spacing / 2)
	sample = samples.alerts
	sample:ClearAllPoints()
	sample:SetScale(Scale(alerts))
	sample:SetPoint('BOTTOM', _G.AlertFrame, 'TOP', 0, ALERT_GAP)
end

--- Puts everything where the settings say (a setting changed, a profile came, the game moved something).
function ns.Apply()
	ns.ApplyRolls()
	ns.ApplyAlerts()
	if ns.unlocked and _G.GroupLootContainer and _G.AlertFrame then
		Samples()
		PlaceSamples()
		samples.roll:Show()
		samples.alerts:Show()
	elseif samples.roll then
		samples.roll:Hide()
		samples.alerts:Hide()
	end
end

-- The game puts the container back whenever it lays out the screen (the flag above keeps it off: this is a second guard).
if _G.UIParent_ManageFramePositions then
	hooksecurefunc('UIParent_ManageFramePositions', function()
		local container = _G.GroupLootContainer
		if container then
			Place(container, ns.db.roll)
		end
	end)
end

local UF = Core.UnitFrames
local function Unlocked()
	return (UF and UF.db and not UF.db.locked and UF.GroupConfig('bars')) and true or false
end
if UF and UF.SetLocked then
	hooksecurefunc(UF, 'SetLocked', function()
		ns.unlocked = Unlocked()
		ns.Apply()
	end)
	ns.unlocked = Unlocked()
end

Core:OnProfileChanged(function()
	ns.db = Core:GetModuleDB('Loot', ns.Defaults)
	ns.Apply()
end)

ns.Apply()
