--[[ The extra action button: the big round button the game shows for a boss encounter, a toy, a quest, and the zone
  ability (garrison...) button. By default the game places them; with "Place it myself" (/apaui > Extra Action) they
  stand where the settings say. While the unit frames are unlocked a sample shows where they would appear.
  Here only the place, the scale and the big art; the buttons' outline and corners are Skin.lua's. --]]

local _, ns = ...
local Core = ApakUI

local pending = false
local preview

local function Frames()
	return _G.ExtraActionBarFrame, _G.ZoneAbilityFrame
end

--- Hides (or shows) the artwork round the button and round the zone ability button. Only their pictures
-- fade out: the buttons themselves stay as they are.
local function ApplyArt()
	local hide = ns.db.extraHideArt
	local alpha = hide and 0 or 1
	local button = _G.ExtraActionButton1
	if button and button.style and button.style.SetAlpha then
		button.style:SetAlpha(alpha)
	end
	local zone = _G.ZoneAbilityFrame
	if zone and zone.Style and zone.Style.SetAlpha then
		zone.Style:SetAlpha(alpha)
	end
	if preview and preview.style then
		preview.style:SetAlpha(alpha)
	end
end
ns.ApplyExtraArt = ApplyArt

--- Puts the extra action button where the settings say (nothing when the game decides).
function ns.ApplyExtra()
	ApplyArt()
	local db = ns.db
	local extra, zone = Frames()
	if not extra then
		return
	end
	-- The game places these two by itself whenever its bars change (also in a fight, when we may not move them back):
	-- while we place them they are marked as not its business. (A plain mark, so it can be set in a fight too.)
	local released = false
	for _, frame in ipairs({ extra, zone }) do
		if db.extraMove then
			frame.ignoreFramePositionManager = true
		elseif frame.ignoreFramePositionManager and not InCombatLockdown() then
			frame.ignoreFramePositionManager = nil
			frame:ClearAllPoints()
			frame:SetPoint('BOTTOM', UIParent, 'BOTTOM', 0, 160) -- (the game's own anchor; it then adjusts it)
			frame:SetScale(1)
			released = true
		end
	end
	if released and _G.UIParent_ManageFramePositions then
		UIParent_ManageFramePositions() -- (this runs our hook again: nothing left to release then)
	end
	if db.extraMove then
		if InCombatLockdown() then
			pending = true -- the buttons are secure: after the fight
			return
		end
		pending = false
		local point = db.extraPoint or 'BOTTOM'
		extra:ClearAllPoints()
		extra:SetPoint(point, UIParent, point, db.extraX or 0, db.extraY or 160)
		extra:SetScale((db.extraScale or 100) / 100)
		if zone then
			-- The zone ability button (garrison...) stands right above it, so the two never cover each other.
			zone:ClearAllPoints()
			zone:SetPoint('BOTTOM', extra, 'TOP', 0, 10)
			zone:SetScale((db.extraScale or 100) / 100)
		end
	end
	if preview then
		-- the sample follows the real button (also after a drop)
		preview:ClearAllPoints()
		preview:SetPoint('CENTER', extra, 'CENTER')
		preview:SetScale(extra:GetScale())
	end
end

-- A sample while the unit frames are unlocked: the button's picture on the frame's place. Drag it to move it.
local function Preview()
	if preview then
		return preview
	end
	local extra = _G.ExtraActionBarFrame
	preview = CreateFrame('Frame', nil, UIParent)
	preview:SetFrameStrata('HIGH')
	preview:SetSize(256, 120)
	if extra then
		preview:SetPoint('CENTER', extra, 'CENTER')
	else
		preview:SetPoint('BOTTOM', UIParent, 'BOTTOM', 0, 160)
	end
	preview.style = preview:CreateTexture(nil, 'BACKGROUND')
	preview.style:SetAllPoints()
	preview.style:SetTexture([[Interface\ExtraButton\Default]])
	preview.icon = preview:CreateTexture(nil, 'ARTWORK')
	preview.icon:SetSize(52, 52)
	preview.icon:SetPoint('CENTER')
	preview.icon:SetTexture([[Interface\Icons\INV_Misc_QuestionMark]])
	preview.label = preview:CreateFontString(nil, 'OVERLAY')
	preview.label:SetFont(STANDARD_TEXT_FONT, 14, 'OUTLINE')
	preview.label:SetPoint('TOP', preview, 'BOTTOM', 0, 4)
	preview.label:SetText('Extra Action  (drag to move)')
	preview:Hide()
	ns.MakeDraggable(preview, 'extra', ns.ApplyExtra)
	return preview
end

function ns.SetExtraPreview(show)
	if show then
		Preview():Show()
		ns.ApplyExtra()
	elseif preview then
		preview:Hide()
	end
end

-- The game puts these frames back now and then (a new button, a loading screen, a resize): ours go again.
if _G.UIParent_ManageFramePositions then
	hooksecurefunc('UIParent_ManageFramePositions', ns.ApplyExtra)
end
if _G.ExtraActionBar_Update then
	hooksecurefunc('ExtraActionBar_Update', ns.ApplyExtra)
end
for _, name in ipairs({ 'ZoneAbilityFrame_Update', 'ZoneAbilityFrame_UpdateDisplayedZoneAbilities' }) do
	if _G[name] then
		hooksecurefunc(name, ApplyArt) -- (the game sets the zone ability's art again whenever it changes)
	end
end

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent', function(_, event)
	if event == 'PLAYER_ENTERING_WORLD' or pending then
		ns.ApplyExtra()
	end
end)

local UF = Core.UnitFrames
if UF and UF.SetLocked then
	hooksecurefunc(UF, 'SetLocked', function()
		-- (the unlock window can switch the "bars" part off: then the sample stays away)
		ns.SetExtraPreview(UF.db and not UF.db.locked and UF.GroupConfig('bars'))
	end)
end

ns.ApplyExtra()
