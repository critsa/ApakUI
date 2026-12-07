--[[ Clear fog of war: every area of the map that the game still leaves dark is drawn as if it were explored.
  The areas come from FogData.lua (made from the game's own tables). The game keeps drawing what you really explored;
  we only add the missing ones, so turning the option off puts everything back. --]]

local _, ns = ...

local map, detail = _G.WorldMapFrame, _G.WorldMapDetailFrame
if not (map and detail) then
	return
end

local pool, used = {}, 0

-- The smallest power of two (at least 16) that holds `size`: the file a part of that size is stored in.
local function Power(size)
	local power = 16
	while power < size do
		power = power * 2
	end
	return power
end

local function Tile()
	used = used + 1
	local texture = pool[used]
	if not texture then
		texture = detail:CreateTexture(nil, 'ARTWORK', nil, 1)
		pool[used] = texture
	end
	return texture
end

--- The "x:y" keys of the overlays the game already shows as explored.
local function Explored()
	local seen = {}
	for i = 1, GetNumMapOverlays() or 0 do
		local _, _, _, x, y = GetMapOverlayInfo(i)
		if x then
			seen[x .. ':' .. y] = true
		end
	end
	return seen
end

function ns.ApplyFog()
	used = 0
	local folder, data = GetMapInfo(), ns.FogData and ns.FogData[GetCurrentMapAreaID() or 0]
	if ns.db.worldMapFog and folder and data then
		local seen = Explored()
		for name, width, height, x, y in data:gmatch('(%S-):(%d+):(%d+):(%-?%d+):(%-?%d+)') do
			width, height, x, y = tonumber(width), tonumber(height), tonumber(x), tonumber(y)
			if not seen[x .. ':' .. y] then
				local columns, rows = math.ceil(width / 256), math.ceil(height / 256)
				for row = 1, rows do
					for column = 1, columns do
						local pixelsWide = column < columns and 256 or (width % 256 == 0 and 256 or width % 256)
						local pixelsHigh = row < rows and 256 or (height % 256 == 0 and 256 or height % 256)
						local fileWide, fileHigh = Power(pixelsWide), Power(pixelsHigh)
						local texture = Tile()
						texture:SetTexture('Interface\\WorldMap\\' .. folder .. '\\' .. name .. ((row - 1) * columns + column))
						texture:SetTexCoord(0, pixelsWide / fileWide, 0, pixelsHigh / fileHigh)
						texture:SetSize(pixelsWide, pixelsHigh)
						texture:ClearAllPoints()
						texture:SetPoint('TOPLEFT', detail, 'TOPLEFT', x + 256 * (column - 1), -(y + 256 * (row - 1)))
						texture:Show()
					end
				end
			end
		end
	end
	for i = used + 1, #pool do
		pool[i]:Hide()
	end
end

local events = CreateFrame('Frame')
events:RegisterEvent('WORLD_MAP_UPDATE')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:SetScript('OnEvent', ns.ApplyFog)
map:HookScript('OnShow', ns.ApplyFog)
