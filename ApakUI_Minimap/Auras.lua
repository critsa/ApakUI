--[[ The game's own buffs and debuffs of your character (the icons at the top right of the screen): placed
beside the minimap by default, so a bigger or moved map does not cover them. Buffs: left of the map, at its top.
Debuffs: left of the map, at its bottom (the end of the map itself, not of the icon bar under it). Each can be
anchored to the minimap (a side of it, three alignments) or to the screen (a point of it), with an offset, a scale
and a gap, or left to the game. While the unit frames are unlocked a random assortment of sample buffs and debuffs
stands where the real ones go, so the place, the scale and the gap can be set with nothing on you. Not protected,
so it also works in combat. --]]

local _, ns = ...
local Core = ApakUI

local GAP = 6 -- px between the map and the icons beside it
local SIZE = 30 -- the game's aura icon
local ROW_EXTRA = 15 -- room under an icon for its duration text

-- place -> { the icons' point, the map's point, x, y }
local PLACES = {
	['left-top'] = { 'TOPRIGHT', 'TOPLEFT', -GAP, 0 },
	['left-middle'] = { 'RIGHT', 'LEFT', -GAP, 0 },
	['left-bottom'] = { 'BOTTOMRIGHT', 'BOTTOMLEFT', -GAP, 0 },
	['right-top'] = { 'TOPLEFT', 'TOPRIGHT', GAP, 0 },
	['right-middle'] = { 'LEFT', 'RIGHT', GAP, 0 },
	['right-bottom'] = { 'BOTTOMLEFT', 'BOTTOMRIGHT', GAP, 0 },
	['above-left'] = { 'BOTTOMLEFT', 'TOPLEFT', 0, GAP },
	['above-middle'] = { 'BOTTOM', 'TOP', 0, GAP },
	['above-right'] = { 'BOTTOMRIGHT', 'TOPRIGHT', 0, GAP },
	['below-left'] = { 'TOPLEFT', 'BOTTOMLEFT', 0, -GAP },
	['below-middle'] = { 'TOP', 'BOTTOM', 0, -GAP },
	['below-right'] = { 'TOPRIGHT', 'BOTTOMRIGHT', 0, -GAP },
}
ns.AuraPlaces = PLACES
local DEFAULT_PLACE = { buff = 'left-top', debuff = 'left-bottom' }

--- Puts a frame where the settings of a group say (the minimap's side, or a point of the screen); returns the
-- point of the frame that was placed.
local function PlaceAnchor(frame, prefix)
	local db = ns.db
	local x, y = db[prefix .. 'X'] or 0, db[prefix .. 'Y'] or 0
	frame:ClearAllPoints()
	if (db[prefix .. 'Anchor'] or 'minimap') == 'screen' then
		local point = db[prefix .. 'Relative'] or 'TOPRIGHT'
		frame:SetPoint(point, UIParent, point, x, y)
		return point
	end
	local place = PLACES[db[prefix .. 'Place'] or DEFAULT_PLACE[prefix]] or PLACES[DEFAULT_PLACE[prefix]]
	frame:SetPoint(place[1], _G.Minimap, place[2], place[3] + x, place[4] + y)
	return place[1]
end

local original = {} -- the game's own anchor of what was moved

-- Puts what the game draws for one group: BuffFrame for the buffs (its buttons hang from it), the first debuff
-- button for the debuffs (the other rows follow it).
local function Put(mover, prefix)
	if not mover then
		return
	end
	local db = ns.db
	if original[mover] == nil then
		original[mover] = mover:GetPoint() and { mover:GetPoint() } or false
	end
	if db[prefix .. 'Move'] == false then -- left to the game
		if mover.apakMoved and original[mover] then
			mover:ClearAllPoints()
			mover:SetPoint(unpack(original[mover]))
		end
		mover.apakMoved = false
		return
	end
	if InCombatLockdown() and mover.IsProtected and mover:IsProtected() then
		ns.auraPending = true
		return
	end
	PlaceAnchor(mover, prefix)
	mover.apakMoved = true
end

-- A row of icons from one corner, to the left, in lines of the game's own length: scale and gap are ours.
-- (An offset is in the units of the frame it is set on, so a gap in px is divided by the scale.)
local function Chain(list, prefix, first)
	local db = ns.db
	local scale = (db[prefix .. 'Scale'] or 100) / 100
	local gap = db[prefix .. 'Gap'] or 5
	local perRow = _G.BUFFS_PER_ROW or 10
	local rowStart
	for index, button in ipairs(list) do
		button:SetScale(scale)
		if index == 1 then
			if first then
				first(button)
			end
			rowStart = button
		else
			button:ClearAllPoints()
			if (index - 1) % perRow == 0 then
				button:SetPoint('TOPRIGHT', rowStart, 'BOTTOMRIGHT', 0, -(gap / scale + ROW_EXTRA))
				rowStart = button
			else
				button:SetPoint('RIGHT', list[index - 1], 'LEFT', -gap / scale, 0)
			end
		end
	end
end

local function Shown(prefix, from, to)
	local list = {}
	for index = from, to do
		local button = _G[prefix .. index]
		if button and button:IsShown() then
			list[#list + 1] = button
		end
	end
	return list
end

-- Samples ------------------------------------------------------------------------------------------
-- While the unit frames are unlocked: a random assortment of buffs and debuffs where the real ones go.

local BUFF_ICONS = {
	'Spell_Holy_WordFortitude', 'Spell_Nature_Regeneration', 'Spell_Holy_PowerWordShield', 'Ability_Warrior_BattleShout',
	'Spell_Holy_DevotionAura', 'Spell_Nature_Rejuvenation', 'Spell_Magic_MageArmor', 'Spell_Holy_ArcaneIntellect',
	'Spell_Nature_Lightning', 'Spell_Holy_SealOfProtection', 'Spell_Nature_EnchantArmor', 'Spell_Shadow_AntiShadow',
}
local DEBUFF_ICONS = {
	'Spell_Shadow_ShadowWordPain', 'Spell_Nature_Slow', 'Ability_Rogue_Rupture', 'Spell_Shadow_CurseOfTounges',
	'Spell_Nature_NullifyDisease', 'Ability_Creature_Poison_05', 'Spell_Frost_FrostNova', 'Spell_Fire_Immolation',
}
-- The debuff types' colours (none, magic, curse, disease, poison).
local TYPES = { { 0.8, 0.1, 0.1 }, { 0.2, 0.6, 1 }, { 0.6, 0.2, 0.8 }, { 0.6, 0.4, 0 }, { 0.1, 0.6, 0.1 } }
local TIMES = { '12m', '45s', '8s', '1h', '3m', '27m', '59s', '5m' }

local samples = { buff = {}, debuff = {}, active = false }
ns.AuraSamples = samples

local function SampleButton()
	local button = CreateFrame('Frame', nil, UIParent)
	button:SetSize(SIZE, SIZE)
	button.border = button:CreateTexture(nil, 'BACKGROUND')
	button.border:SetAllPoints()
	button.icon = button:CreateTexture(nil, 'ARTWORK')
	button.icon:SetPoint('TOPLEFT', 2, -2)
	button.icon:SetPoint('BOTTOMRIGHT', -2, 2)
	button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	button.time = button:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
	button.time:SetPoint('TOP', button, 'BOTTOM', 0, -1)
	return button
end

local function Fill(list, count, icons, debuff)
	for index = 1, count do
		local button = list[index] or SampleButton()
		list[index] = button
		button.icon:SetTexture([[Interface\Icons\]] .. icons[math.random(#icons)])
		local colour = debuff and TYPES[math.random(#TYPES)] or { 0.35, 0.35, 0.4 }
		button.border:SetColorTexture(colour[1], colour[2], colour[3], 1)
		button.time:SetText(TIMES[math.random(#TIMES)])
		button:Show()
	end
	for index = count + 1, #list do
		list[index]:Hide()
	end
	return count
end

local anchors = {}
local function SampleAnchor(prefix)
	if not anchors[prefix] then
		anchors[prefix] = CreateFrame('Frame', nil, UIParent)
		anchors[prefix]:SetSize(1, 1)
	end
	return anchors[prefix]
end

-- The game's own icons step aside while the samples are there.
local function HideGame(hide)
	if _G.BuffFrame then
		_G.BuffFrame:SetAlpha(hide and 0 or 1)
	end
	for index = 1, 16 do
		local button = _G['DebuffButton' .. index]
		if button then
			button:SetAlpha(hide and 0 or 1)
		end
	end
end

local function LayoutSamples()
	if not samples.active then
		return
	end
	local buffAnchor, debuffAnchor = SampleAnchor('buff'), SampleAnchor('debuff')
	local buffPoint, debuffPoint = PlaceAnchor(buffAnchor, 'buff'), PlaceAnchor(debuffAnchor, 'debuff')
	local buffs, debuffs = {}, {}
	for index = 1, samples.buffCount do
		buffs[index] = samples.buff[index]
	end
	for index = 1, samples.debuffCount do
		debuffs[index] = samples.debuff[index]
	end
	Chain(buffs, 'buff', function(button)
		button:ClearAllPoints()
		button:SetPoint('TOPRIGHT', buffAnchor, buffPoint, 0, 0)
	end)
	Chain(debuffs, 'debuff', function(button)
		button:ClearAllPoints()
		button:SetPoint(debuffPoint, debuffAnchor, debuffPoint, 0, 0)
	end)
end

--- Shows or hides the sample buffs and debuffs (a new random assortment each time they are shown).
function ns.SetAuraSamples(on)
	on = on and true or false
	if on == samples.active then
		return
	end
	samples.active = on
	HideGame(on)
	if on then
		local perRow = _G.BUFFS_PER_ROW or 10 -- full rows: three of buffs, two of debuffs
		samples.buffCount = Fill(samples.buff, 3 * perRow, BUFF_ICONS, false)
		samples.debuffCount = Fill(samples.debuff, 2 * perRow, DEBUFF_ICONS, true)
		LayoutSamples()
	else
		for _, list in ipairs({ samples.buff, samples.debuff }) do
			for _, button in ipairs(list) do
				button:Hide()
			end
		end
		ns.ApplyAuras()
	end
end

-- The real icons, dressed like the samples: a crisp 2 px border behind the icon, grey on a buff and the debuff
-- type's colour on a debuff, and the game's own soft border hidden. "Dressed icons" (Auras options) turns it off.
local function Dress(button, debuff)
	if not button then
		return
	end
	if not button.apakBorder then
		local border = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
		border:SetPoint('TOPLEFT', -2, 2)
		border:SetPoint('BOTTOMRIGHT', 2, -2)
		button.apakBorder = border
	end
	local name = button.GetName and button:GetName()
	local own = name and _G[name .. 'Border'] -- the game's debuff border (its colour is the type's)
	if ns.db.auraDress ~= false then
		local r, g, b = 0.35, 0.35, 0.4
		if debuff and own and own.GetVertexColor then
			r, g, b = own:GetVertexColor()
		end
		button.apakBorder:SetColorTexture(r or 0.35, g or 0.35, b or 0.4, 1)
		button.apakBorder:Show()
		if own then
			own:SetAlpha(0)
		end
	else
		button.apakBorder:Hide()
		if own then
			own:SetAlpha(1)
		end
	end
end

--- Dresses (or undresses) every real buff, debuff and temporary enchant now showing.
function ns.DressAuras()
	for index = 1, 32 do
		Dress(_G['BuffButton' .. index], false)
	end
	for index = 1, 16 do
		Dress(_G['DebuffButton' .. index], true)
	end
	for index = 1, 3 do
		Dress(_G['TempEnchant' .. index], false)
	end
end

--- Places the buffs and the debuffs (after a setting changed, the map moved, or the game put them back).
--- `dressAll`: also dress every buff and debuff (a setting changed). Otherwise only the temporary enchants:
-- the buffs and debuffs are dressed one by one as the game redraws them (the AuraButton_Update hook below).
function ns.ApplyAuras(dressAll)
	local db = ns.db
	Put(_G.BuffFrame, 'buff')
	Put(_G.DebuffButton1, 'debuff')
	if db.buffMove ~= false then
		local list = Shown('TempEnchant', 1, 3)
		for _, button in ipairs(Shown('BuffButton', 1, 32)) do
			list[#list + 1] = button
		end
		Chain(list, 'buff', function(button)
			button:ClearAllPoints()
			button:SetPoint('TOPRIGHT', _G.BuffFrame, 'TOPRIGHT', 0, 0)
		end)
	end
	if db.debuffMove ~= false then
		Chain(Shown('DebuffButton', 1, 16), 'debuff') -- (the first one was placed above)
	end
	LayoutSamples()
	if dressAll then
		ns.DressAuras()
	else
		for index = 1, 3 do
			Dress(_G['TempEnchant' .. index], false)
		end
	end
end

-- The game puts them back whenever it lays out the screen or the auras: ours again after it.
local function Relayout()
	ns.ApplyAuras()
end
if _G.UIParent_ManageFramePositions then
	hooksecurefunc('UIParent_ManageFramePositions', Relayout)
end
-- (BuffFrame_Update lays out every debuff, then ends with this one call: once per change is enough, so
-- DebuffButton_UpdateAnchors, which the game calls once per debuff, is not hooked.)
if _G.BuffFrame_UpdateAllBuffAnchors then
	hooksecurefunc('BuffFrame_UpdateAllBuffAnchors', Relayout)
end

-- Each time the game redraws one icon (a new aura, a changed type) it is dressed again.
local function DressOne(name, index, filter)
	local button = _G[name .. index]
	if button and button:IsShown() then -- (an empty slot has nothing to dress)
		Dress(button, filter and filter:find('HARMFUL') ~= nil)
	end
end
if _G.AuraButton_Update then
	-- (guarded: a problem in the dressing must never stop the game's own aura layout)
	hooksecurefunc('AuraButton_Update', function(name, index, filter)
		pcall(DressOne, name, index, filter)
	end)
end

-- Unlocking the unit frames shows the samples, locking them hides them.
local UF = Core.UnitFrames
if UF and UF.SetLocked then
	hooksecurefunc(UF, 'SetLocked', function()
		ns.SetAuraSamples(UF.db and not UF.db.locked)
	end)
end

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent', function(_, event)
	if event == 'PLAYER_REGEN_ENABLED' and not ns.auraPending then
		return
	end
	ns.auraPending = false
	ns.ApplyAuras(true)
end)

ns.ApplyAuras(true)
