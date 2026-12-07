--[[ The world map (the "Map & Quest Log" window): three small additions, each with a checkbox (Map & Minimap > World map).
  - coordinates: two lines at the bottom centre of the map (inside it), "Cursor:" and "Player:", with two decimals;
  - quest total: next to the navigation bar at the top, "XX/25" (the quests in your log, and the most the log holds);
  - clear fog of war: see FogOfWar.lua.
They are texts of our own on the game's map: nothing of the game's is changed. --]]

local _, ns = ...

local map, detail = _G.WorldMapFrame, _G.WorldMapDetailFrame
if not (map and detail) then
	return
end

local MAX_QUESTS = _G.MAX_QUESTS or 25

-- Coordinates: bottom centre of the map, inside it (the bottom left holds the order / faction banners). The size grows
-- upwards (the Player line stays put, Cursor sits above it).
local cursor = detail:CreateFontString(nil, 'OVERLAY')
cursor:SetFont(STANDARD_TEXT_FONT, 14, 'OUTLINE')
cursor:SetPoint('BOTTOM', detail, 'BOTTOM', 0, 34)
cursor:SetJustifyH('CENTER')
cursor:SetTextColor(1, 0.9, 0)
local player = detail:CreateFontString(nil, 'OVERLAY')
player:SetFont(STANDARD_TEXT_FONT, 14, 'OUTLINE')
player:SetPoint('BOTTOM', detail, 'BOTTOM', 0, 14)
player:SetJustifyH('CENTER')
player:SetTextColor(1, 0.9, 0)

-- Quest total: the right end of the top strip, above the quest log panel (the left end holds the panel's "Back" button
-- when a quest is open). It belongs to that panel: shown when it is open, hidden when it is closed (like the panel's own
-- tabs). Its own frame sits above the map's frame so it is not painted over.
local holder = CreateFrame('Frame', nil, _G.QuestMapFrame or map)
holder:SetAllPoints(map)
holder:SetFrameLevel(map:GetFrameLevel() + 20)
local quests = holder:CreateFontString(nil, 'OVERLAY')
quests:SetFont(STANDARD_TEXT_FONT, 18, 'OUTLINE')
quests:SetTextColor(1, 0.9, 0)
if _G.WorldMapFrameNavBar then
	-- The navigation bar ends where the panel (290 wide) starts: 280 to its right is just inside the panel's right edge.
	quests:SetPoint('RIGHT', _G.WorldMapFrameNavBar, 'RIGHT', 280, -2)
else
	quests:SetPoint('TOPRIGHT', map, 'TOPRIGHT', -20, -34)
end

-- The map's own coordinates of the cursor (0 to 100), or nil when it is off the map.
local function CursorPosition()
	local x, y = GetCursorPosition()
	local left, top = detail:GetLeft(), detail:GetTop()
	local width, height = detail:GetWidth(), detail:GetHeight()
	if not (left and top and width and height and width > 0 and height > 0) then
		return nil
	end
	local scale = detail:GetEffectiveScale()
	local px, py = (x / scale - left) / width, (top - y / scale) / height
	if px < 0 or px > 1 or py < 0 or py > 1 then
		return nil
	end
	return px * 100, py * 100
end

local function PlayerPosition()
	local x, y = GetPlayerMapPosition('player')
	if not x or (x == 0 and y == 0) then
		return nil -- indoors, in an instance...
	end
	return x * 100, y * 100
end

local function Text(label, x, y)
	if x then
		return string.format('%s %.2f, %.2f', label, x, y)
	end
	return label .. ' --'
end

local age = 0
local function UpdateCoordinates()
	if not ns.db.worldMapCoords then
		return
	end
	local cx, cy = CursorPosition()
	cursor:SetText(Text('Cursor:', cx, cy))
	local px, py = PlayerPosition()
	player:SetText(Text('Player:', px, py))
end

local driver = CreateFrame('Frame', nil, map) -- (its OnUpdate runs only while the map is open)
driver:SetScript('OnUpdate', function(_, elapsed)
	age = age + elapsed
	if age > 0.05 then
		age = 0
		UpdateCoordinates()
	end
end)

local function UpdateQuests()
	if not ns.db.worldMapQuests then
		return
	end
	local _, count = GetNumQuestLogEntries()
	count = count or 0
	quests:SetText(string.format('%d/%d', count, MAX_QUESTS))
	if count >= MAX_QUESTS then
		quests:SetTextColor(1, 0.2, 0.2) -- the log is full
	else
		quests:SetTextColor(1, 0.9, 0)
	end
end

local function Layout()
	local size = ns.db.worldMapSize or 14
	cursor:SetFont(STANDARD_TEXT_FONT, size, 'OUTLINE')
	player:SetFont(STANDARD_TEXT_FONT, size, 'OUTLINE')
	player:ClearAllPoints()
	player:SetPoint('BOTTOM', detail, 'BOTTOM', 0, 14)
	cursor:ClearAllPoints()
	cursor:SetPoint('BOTTOM', detail, 'BOTTOM', 0, 14 + size + 6)
end

--- Shows or hides what the checkboxes say.
function ns.ApplyWorldMap()
	local db = ns.db
	Layout()
	cursor:SetShown(db.worldMapCoords and true or false)
	player:SetShown(db.worldMapCoords and true or false)
	quests:SetShown(db.worldMapQuests and true or false)
	UpdateCoordinates()
	UpdateQuests()
	if ns.ApplyFog then
		ns.ApplyFog()
	end
end

local events = CreateFrame('Frame')
for _, event in ipairs({ 'QUEST_LOG_UPDATE', 'QUEST_ACCEPTED', 'QUEST_REMOVED', 'QUEST_TURNED_IN', 'PLAYER_ENTERING_WORLD' }) do
	events:RegisterEvent(event)
end
events:SetScript('OnEvent', UpdateQuests)

ns.ApplyWorldMap()
