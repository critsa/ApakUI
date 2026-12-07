--[[ The objectives window (the quest and objective list the game shows at the top right): with the map dressed
and moved, the game's own place for it ends up over the map. This file ONLY moves it: by default left of the map,
under two rows of the buffs / debuffs (worked out from their settings, so it never moves when they come and go),
plus an offset (Map & Minimap > Objectives). Nothing else is touched (no hiding, no size, no content): the game
lays the quests, the scenario and the Mythic+ block out by itself.
The window is anchored to the SCREEN (UIParent top right), like the game does, not to the map: the game works out
how much room the quests have from that anchor, and an anchor on the map made them disappear when the scenario
or the Mythic+ block appeared. Not protected, so the place works in combat too. --]]

local _, ns = ...

local GAP = 6 -- px between the map and the window
local original -- the game's own anchor, to put back when "place it" is off

local function Tracker()
	return _G.ObjectiveTrackerFrame
end

-- Under the debuffs, worked out from their settings (two rows, their scale and gap), never from the icons that
-- happen to be showing: the window does not move when debuffs come and go, in a fight or not. The debuffs stand
-- left of the map with their first row on its bottom line and more rows going down; a row is an icon (30 px) and
-- 15 px of duration text, times the scale, plus the gap; the last row has its text under it too.
local ROWS = 2
local function Place(tracker)
	local db = ns.db
	local x, y = db.objX or 0, db.objY or 0
	local depth = 0
	if db.debuffMove ~= false then
		local scale = (db.debuffScale or 100) / 100
		local gap = db.debuffGap or 5
		depth = (ROWS - 1) * (45 * scale + gap) + 15 * scale
	end
	local left, bottom = Minimap:GetLeft(), Minimap:GetBottom()
	local top, right = UIParent:GetTop(), UIParent:GetRight()
	local scale = tracker:GetEffectiveScale()
	if not (left and bottom and top and right and scale and scale > 0) then
		return false -- the map is not placed yet: try again at the next layout
	end
	local mapScale, uiScale = Minimap:GetEffectiveScale(), UIParent:GetEffectiveScale()
	-- Where the window's top right corner goes, in screen pixels; then as an offset from the top right of the screen.
	local wantRight = left * mapScale - (GAP - x) * scale
	local wantTop = bottom * mapScale - (depth + GAP - y) * scale
	local offsetX = (wantRight - right * uiScale) / scale
	tracker:ClearAllPoints()
	tracker:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', offsetX, (wantTop - top * uiScale) / scale)
	-- A SECOND point at the bottom of the screen, as the game does it (UIParent.lua): it is what gives the window its HEIGHT, and
	-- the height is the room the quests have (ObjectiveTracker_Update: maxHeight = its height). With one point the window falls back
	-- to its own 140 px, the scenario / Mythic+ block ("Dungeon") takes all of that and no quest is shown at all.
	tracker:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', offsetX, _G.CONTAINER_OFFSET_Y or 70)
	return true
end

--- Applies the settings (after one changed, after the game moved the window).
function ns.ApplyObjectives()
	local tracker = Tracker()
	if not tracker then
		return
	end
	local db = ns.db
	if original == nil then
		original = tracker:GetPoint() and { tracker:GetPoint() } or false
	end
	if db.objMove ~= false then
		if Place(tracker) then
			tracker.apakMoved = true
		end
	elseif tracker.apakMoved then
		tracker.apakMoved = false
		if _G.UIParent_ManageFramePositions and not InCombatLockdown() then
			_G.UIParent_ManageFramePositions() -- the game puts the window back itself (both of its points)
		elseif original then
			tracker:ClearAllPoints()
			tracker:SetPoint(unpack(original))
		end
	end
end

-- The vehicle seat indicator ---------------------------------------------------------------
-- The picture of the seats shown inside a vehicle: the game puts it at the right of the screen, which is now over the map.
-- Moved under the map and the button bar (top right corner on the map's bottom right corner + vehX / vehY). Not protected.
local vehicleOriginal

function ns.ApplyVehicle()
	local seats = _G.VehicleSeatIndicator
	if not seats then
		return
	end
	local db = ns.db
	if db.vehMove ~= false then
		if not Minimap:GetBottom() then
			return -- the map is not placed yet: try again at the next layout
		end
		if vehicleOriginal == nil then
			vehicleOriginal = seats:GetPoint() and { seats:GetPoint() } or false
		end
		seats.ignoreFramePositionManager = true -- (the game would put it back at the right of the screen)
		seats:ClearAllPoints()
		seats:SetPoint('TOPRIGHT', Minimap, 'BOTTOMRIGHT', db.vehX or 0, db.vehY or -170)
		seats.apakMoved = true
	elseif seats.apakMoved then
		seats.apakMoved = false
		seats.ignoreFramePositionManager = nil
		if _G.UIParent_ManageFramePositions and not InCombatLockdown() then
			_G.UIParent_ManageFramePositions()
		elseif vehicleOriginal then
			seats:ClearAllPoints()
			seats:SetPoint(unpack(vehicleOriginal))
		end
	end
end

-- The game puts the window back when it lays out the screen; the map and its place changing moves it too.
if _G.UIParent_ManageFramePositions then
	hooksecurefunc('UIParent_ManageFramePositions', function()
		ns.ApplyObjectives()
		ns.ApplyVehicle()
	end)
end
-- The game also places the seats when a vehicle is entered.
if _G.VehicleSeatIndicator_SetUpVehicle then
	hooksecurefunc('VehicleSeatIndicator_SetUpVehicle', function()
		ns.ApplyVehicle()
	end)
end
hooksecurefunc(ns, 'Apply', function()
	ns.ApplyObjectives()
	ns.ApplyVehicle()
end)

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('UNIT_ENTERED_VEHICLE')
events:SetScript('OnEvent', function(_, event, unit)
	if event == 'UNIT_ENTERED_VEHICLE' and unit ~= 'player' then
		return
	end
	ns.ApplyObjectives()
	ns.ApplyVehicle()
end)

ns.ApplyObjectives()
ns.ApplyVehicle()
