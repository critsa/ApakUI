--[[ Builds the frames from the mockup (Frames.vectorcraft pages 1-3).

Frames are built once. Everything that depends on a size setting is placed by
a "geometry" step (ns.Apply), so changing a size in /apaui only re-anchors the
existing pieces: nothing is created or destroyed.
--]]

local _, ns = ...

local oUF = ApakUI_oUF -- (the suite's own copy of the library: folder ApakUI_oUF)
local Core = ApakUI
local Art, Inspect, Media, Size, Color, Hole = ns.Art, ns.Inspect, ns.Media, ns.Size, ns.Color, ns.Hole

ns.Frames = {}

-- Settings saved by older versions used other names. Runs on every profile
-- that gets loaded (at login, and when switching profile).
local OLD_TEXTURES = { flat = 'ApakUI Flat', blizzard = 'Blizzard', raid = 'Blizzard Raid Bar', skills = 'Blizzard Character Skills Bar' }
local function Upgrade(db)
	for _, unit in pairs(db.units) do
		if unit.portrait == 'auto' or unit.portrait == 'icon' then
			unit.portrait = 'specclass'
		end
		if unit.border == 'auto' then
			unit.border = 'class' -- "Automatic" was merged into "Class"
		end
		if unit.border == 'silver' or unit.border == 'gold' then
			unit.border = 'default' -- the flat frames have one default colour (Media > Colours)
		end
	end
	-- The texts of Pet and Target of Target used to be drawn at 12/16 of the size set (so 14 looked like 10.5); the
	-- size is the real one now. Their old numbers are converted once, so they look as they did.
	if not db.smallFontReal then
		db.smallFontReal = true
		-- (a brand new profile has the new default, 12, already: only a profile that existed before is converted;
		-- those have `flatStrips`, set by an older upgrade step)
		for _, key in ipairs(db.flatStrips and { 'pet', 'targettarget' } or {}) do
			local unit = db.units[key]
			if unit and unit.fontSize then
				unit.fontSize = math.max(8, math.floor(unit.fontSize * 12 / 16 + 0.5))
			end
		end
	end
	-- Pet and Target of Target never showed a spell icon on their cast bars (it is a setting for every cast bar now):
	-- keep them as they were, once.
	if not db.castIconSmallOff then
		db.castIconSmallOff = true
		for _, key in ipairs({ 'pet', 'targettarget' }) do
			if db.units[key] then
				db.units[key].castIcon = false
			end
		end
	end
	-- The group cells' auras and texts have places of their own now (Raid.lua): inside the cell as before. Once.
	if not db.cellPlacesV1 then
		db.cellPlacesV1 = true
		for _, key in ipairs({ 'party', 'raid', 'raid40' }) do
			local unit = db.units[key]
			if unit then
				unit.buffAnchor, unit.buffSide, unit.buffGrowX, unit.buffGrowY, unit.buffGap, unit.buffPerLine =
					'frame', 'INSIDE_TOP', 'LEFT', 'DOWN', 0, 0
				unit.debuffAnchor, unit.debuffSide, unit.debuffGrowX, unit.debuffGrowY, unit.debuffGap, unit.debuffPerLine =
					'frame', 'INSIDE_BOTTOM', 'LEFT', 'UP', 0, 0
				unit.textPos = ns.CellTextPos()
			end
		end
	end
	-- Latency overlay, incoming heals and absorb shields are on by default now: the profiles that already exist
	-- get them switched on once (they can be switched off again afterwards).
	if not db.healLatencyOnV1 then
		db.healLatencyOnV1 = true
		for _, unit in pairs(db.units) do
			unit.healPrediction, unit.absorbs, unit.castLatency = true, true, true
		end
	end
	-- The default aura filter lists (once per profile; the user can change or delete them afterwards).
	-- (the three "Greater Blessing" spells were a mistake: the lists that held them are removed, once)
	if not db.auraGreaterRemoved then
		db.auraGreaterRemoved = true
		db.auraFilters.whitelists['Paladin Greater Blessings'] = nil
	end
	-- The boss cast bar is the rounded strip now, which needs 20 px (its old 14 px is changed once).
	if not db.bossCastV2 then
		db.bossCastV2 = true
		if db.units.boss and db.units.boss.castHeight == 14 then
			db.units.boss.castHeight = 20
		end
	end
	-- The new cell (Unit Frames 02) has 4 buffs and 4 debuffs of a new size (once; change them afterwards).
	if not db.cellAurasV2 then
		db.cellAurasV2 = true
		for key, size in pairs({ party = 17.5, raid = 17.5, raid40 = 12.5 }) do
			local unit = db.units[key]
			if unit then
				unit.buffCount, unit.debuffCount, unit.buffSize, unit.debuffSize = 4, 4, size, size
			end
		end
	end
	-- Each default list is added once (a list the user deleted stays deleted; a list added in a later
	-- version still arrives).
	if not db.auraDefaultsAdded then
		db.auraDefaultsAdded = {}
		if db.auraDefaultsV1 then -- the first five were added by the first version
			for _, name in ipairs({ 'Lockouts and timers', 'World and Order Hall clutter', 'Defensives and immunities',
				'Mythic+ affixes', 'Crowd control' }) do
				db.auraDefaultsAdded[name] = true
			end
		end
	end
	-- The default lists were replaced: the old ones go, once. A spell the user had added to one of them,
	-- and that no new list of that kind holds, is moved to the new "Blacklist" / "Whitelist".
	local kept = { blacklists = {}, whitelists = {} }
	if not db.auraElvDefaults then
		db.auraElvDefaults = true
		for kind, lists in pairs(ns.OldAuraLists) do
			local known = {}
			for _, spells in pairs(ns.DefaultAuraLists[kind]) do
				for spellID in pairs(spells) do
					known[spellID] = true
				end
			end
			for _, ids in pairs(lists) do
				for _, spellID in ipairs(ids) do
					known[spellID] = true
				end
			end
			for name in pairs(lists) do
				local list = db.auraFilters[kind][name]
				for spellID, spellName in pairs(list and list.spells or {}) do
					if not known[spellID] then
						kept[kind][spellID] = spellName
					end
				end
				db.auraFilters[kind][name] = nil
				db.auraDefaultsAdded[name] = nil -- ("Crowd control" is also the name of a new list)
			end
		end
	end
	for kind, lists in pairs(ns.DefaultAuraLists) do
		for name, spells in pairs(lists) do
			if not db.auraDefaultsAdded[name] then
				db.auraDefaultsAdded[name] = true
				if not db.auraFilters[kind][name] then
					local copy = {}
					for spellID, spellName in pairs(spells) do
						copy[spellID] = GetSpellInfo and GetSpellInfo(spellID) or spellName
					end
					db.auraFilters[kind][name] = { frames = { party = true, raid = true }, spells = copy }
				end
			end
		end
	end
	for kind, spells in pairs(kept) do
		local list = db.auraFilters[kind][kind == 'blacklists' and 'Blacklist' or 'Whitelist']
		for spellID, spellName in pairs(list and spells or {}) do
			list.spells[spellID] = spellName
		end
	end
	-- Forbearance moved from the default blacklist to "Raid debuffs": profiles that already have the lists, once.
	if not db.auraForbearance then
		db.auraForbearance = true
		local black = db.auraFilters.blacklists['Blacklist']
		if black and black.spells then
			black.spells[25771] = nil
		end
		local raid = db.auraFilters.whitelists['Raid debuffs']
		if raid and raid.spells then
			raid.spells[25771] = GetSpellInfo and GetSpellInfo(25771) or 'Forbearance'
		end
	end
	-- The flat strips are taller than the old ones: the old default heights (18 / 25) become 26, once.
	if not db.flatStrips then
		for _, unit in pairs(db.units) do
			if unit.castHeight == 18 or unit.castHeight == 25 then unit.castHeight = 26 end
			if unit.specialHeight == 18 then unit.specialHeight = 26 end
		end
		db.flatStrips = true
	end
	if db.border == 'silver' or db.border == 'gold' then
		db.border = 'default'
	end
	-- Pet/ToT debuffs are new and on by default; older settings saved them as off.
	if not db.smallAuras then
		db.units.pet.debuffs, db.units.targettarget.debuffs = true, true
		db.smallAuras = true
	end
	-- The class icon's default Y offset is -16 on the player only (target/focus 0).
	-- Move untouched ones; an earlier version had moved target/focus too.
	local units = db.units
	if not db.classIconY16 and units.player.classIconY == 0 then
		units.player.classIconY = -16
	end
	db.classIconY16 = true
	if not db.classIconYPlayerOnly then
		for _, key in ipairs({ 'target', 'focus' }) do
			if units[key].classIconY == -16 then
				units[key].classIconY = 0
			end
		end
		db.classIconYPlayerOnly = true
	end
	-- The small class icon sits below the health bar (Y -16) on every main frame now, so on the Target it is the
	-- Player's mirrored and no longer over the health text (once; untouched ones only).
	if not db.classIconY16Main then
		db.classIconY16Main = true
		for _, key in ipairs({ 'target', 'focus' }) do
			if units[key].classIconY == 0 then
				units[key].classIconY = -16
			end
		end
	end
	-- The small class icon sits on the portrait's corner now (it hung from the bar's corner, with a Y of -16 on Player / Target
	-- / Focus): the old offsets mean nothing any more and are put to 0, once. (After the two steps above, which belong to the
	-- old place and are kept so that an old profile goes through them in order.)
	if not db.classIconPortraitV1 then
		db.classIconPortraitV1 = true
		for _, unit in pairs(db.units) do
			if unit.classIconX then
				unit.classIconX, unit.classIconY = 0, 0
			end
		end
	end
	-- The boss frames are bars only (they have no portrait options): looked at on every load, so a portrait that got into
	-- their settings (the Unit Frames page used to write one there) goes away.
	if db.units.boss then
		db.units.boss.portrait = 'none'
	end
	-- Bar textures used to be saved as short keys; they are now media names.
	db.barTexture = OLD_TEXTURES[db.barTexture] or db.barTexture
	-- Player/Target/Focus defaults became 200 x 60 at new places: move the
	-- values that were never changed (the old defaults) once.
	if not db.mainSize200 then
		local OLD = { player = { -330, -220 }, target = { 330, -220 }, focus = { 330, 60 } }
		for key, old in pairs(OLD) do
			local unit, new = db.units[key], ns.Defaults.units[key]
			if unit.width == 230 then
				unit.width = new.width
			end
			if unit.height == 80 then
				unit.height = new.height
			end
			local p = unit.point
			if p and p[1] == 'CENTER' and p[3] == 'CENTER' and p[4] == old[1] and p[5] == old[2] then
				unit.point = { unpack(new.point) }
			end
		end
		db.mainSize200 = true
	end
	-- Frames 22 redrew the frame (header + border, 200 wide, 89 tall at the
	-- mockup's size): the old default sizes move to the new ones once. A size
	-- the user chose themselves stays.
	if not db.mockup22 then
		for _, key in ipairs({ 'player', 'target', 'focus', 'party' }) do
			local unit = db.units[key]
			if unit.height == 60 or unit.height == 80 then
				unit.height = 89
			end
			if unit.width == 230 then
				unit.width = 200
			end
		end
		db.mockup22 = true
	end
	-- Portrait image (Frames 22): the icon set is per frame now; the class art (no background
	-- needed) is the default. The old global icon-set choices are dropped.
	if not db.portraitSet22 then
		db.classIcons, db.specIcons = nil, nil
		for _, unit in pairs(db.units) do
			if unit.portrait == 'specclass' or unit.portrait == 'spec' or unit.portrait == 'class' then
				unit.portraitSet = 'cartoon'
				if unit.portrait == 'class' then
					unit.portraitSet = 'artwork'
				end
			end
		end
		db.portraitSet22 = true
	end
	-- The third-party icon set is gone: a class icon moves to the Flat Style, a spec icon to the
	-- Flat Cartoonish one (the only set with specs). Looked at on every load, so old profiles move too.
	for _, unit in pairs(db.units) do
		if unit.portraitSet == 'fabled' then
			unit.portraitSet = unit.portrait == 'class' and 'flat' or 'cartoon'
		end
		unit.cellSet = nil -- (never read)
	end
	-- Group cells (Frames 22): party and raid get the mockup's cell sizes and aura
	-- places once; the old outline cells and bar-only party frames are gone.
	if not db.cells22 then
		local party = db.units.party
		party.width, party.height, party.powerHeight, party.spacing = 180, 70, 5, 3
		for key, spec in pairs({ raid = { 120, 72.7, 15, 6, 4, 3 }, raid40 = { 100, 52.7, 12, 4, 2, 2 } }) do
			local unit = db.units[key]
			unit.width, unit.height, unit.powerHeight = spec[1], spec[2], 5
			unit.buffSize, unit.debuffSize, unit.buffCount, unit.debuffCount = spec[3], spec[3], 4, spec[4]
			unit.spacing, unit.groupSpacing, unit.healthText = spec[5], spec[6], false
		end
		db.cells22 = true
	end
	-- Pet and ToT became the main frame drawn at a smaller scale (Frames 22): the
	-- old small sizes (80 x 40) move to 200 x 89 at scale 0.449, once.
	if not db.smallMockup22 then
		for _, key in ipairs({ 'pet', 'targettarget' }) do
			local unit = db.units[key]
			if unit.height <= 80 then
				unit.width, unit.height, unit.scale, unit.castHeight = 200, 89, 0.449, 18
				unit.portraitShape = 'circle'
			end
		end
		local pet = db.units.pet
		if pet.offset and pet.offset.x == -42 and pet.offset.y == -1 then
			pet.offset = { x = -39, y = 0 }
		end
		db.smallMockup22 = true
	end
	-- The ToT's old default offset (0, -1) is now (0, 0): its place is worked out to be flush.
	if not db.smallFlush then
		local tot = db.units.targettarget
		if tot.offset and tot.offset.x == 0 and tot.offset.y == -1 then
			tot.offset = { x = 0, y = 0 }
		end
		db.smallFlush = true
	end
	-- The pet is now the exact mirror of the ToT (default offset 0, 0): the old -39 goes away, once.
	if not db.petMirror then
		local pet = db.units.pet
		if pet.offset and pet.offset.x == -39 and pet.offset.y == 0 then
			pet.offset = { x = 0, y = 0 }
		end
		db.petMirror = true
	end
	-- Pet and ToT X offset 5 each (mirrored: the pet moves left, the ToT right), once, for those still at 0.
	if not db.smallOffset5 then
		for _, key in ipairs({ 'pet', 'targettarget' }) do
			local unit = db.units[key]
			if unit.offset and unit.offset.x == 0 and unit.offset.y == 0 then
				unit.offset = { x = 5, y = 0 }
			end
		end
		db.smallOffset5 = true
	end
	-- The ToT's X offset is 5 after all (a -5 was set by mistake for a moment): put those back, once.
	if not db.totOffsetBack5 then
		local tot = db.units.targettarget
		if tot.offset and tot.offset.x == -5 and tot.offset.y == 0 then
			tot.offset = { x = 5, y = 0 }
		end
		db.totOffsetBack5 = true
	end
	-- New defaults: power bar 15 and gap 2 (they were 15.4 and 1.9). Only values still at the old default move, once.
	if not db.barDefaults15 then
		for _, key in ipairs({ 'player', 'target', 'focus', 'pet', 'targettarget' }) do
			local unit = db.units[key]
			if unit and unit.powerHeight == 15.4 then
				unit.powerHeight = 15
			end
			if unit and unit.barGap == 1.9 then
				unit.barGap = 2
			end
		end
		db.barDefaults15 = true
	end
	-- Expressway was the default font and is no longer included: the game's font now.
	for _, settings in ipairs({ db, db.units.player, db.units.target, db.units.focus, db.units.pet,
		db.units.targettarget, db.units.party }) do
		if settings.font == 'Expressway' then
			settings.font = 'Friz Quadrata TT'
		end
	end
	return db
end

-- The one-time conversions of Upgrade (they move settings of older versions to the new defaults). A brand new profile has
-- the new defaults already, and must not be moved by them: Pet and ToT were turned into 200 x 89 frames, the party cells into
-- 180 x 70, the raid cells into the old sizes... so the owner's own setup never reached a new profile. They are marked as
-- done before the new profile goes through Upgrade. (The default aura lists are not here: they are added to every profile.)
local CONVERTED = { 'smallFontReal', 'castIconSmallOff', 'cellPlacesV1', 'healLatencyOnV1', 'auraGreaterRemoved', 'bossCastV2',
	'cellAurasV2', 'flatStrips', 'smallAuras', 'classIconY16', 'classIconYPlayerOnly', 'classIconY16Main', 'classIconPortraitV1',
	'mainSize200', 'mockup22', 'portraitSet22', 'cells22', 'smallMockup22', 'smallFlush', 'petMirror',
	'smallOffset5', 'totOffsetBack5', 'barDefaults15' }

--- The unit frames' settings of the current profile, completed with the defaults and brought up to date.
local function LoadProfile()
	local saved = Core.profile and Core.profile.UnitFrames
	local fresh = not saved or next(saved) == nil
	local db = Core:GetModuleDB('UnitFrames', ns.Defaults)
	if fresh then
		for _, flag in ipairs(CONVERTED) do
			db[flag] = true
		end
	end
	return Upgrade(db)
end

ns.db = LoadProfile()

local _, PLAYER_CLASS = UnitClass('player')
local MAIN_UNITS = { player = true, target = true, focus = true }

-- Colours ---------------------------------------------------------------------
-- Every colour in /apaui > General > Colours. Our frames get their own colour
-- tables (oUF's shared ones and the game's are never changed). A change edits
-- the table in place, so everything that reads it sees the new colour; only
-- changed colours are saved. Defaults: the mockup's (Config.lua) or the game's.

local function Copy(c)
	return { c[1], c[2], c[3] }
end
local GREY = { 0.6, 0.6, 0.6 }

local classColors = setmetatable({}, { __index = oUF.colors.class })
local reactionColors = setmetatable({}, { __index = oUF.colors.reaction })
local powerColors = setmetatable({}, { __index = oUF.colors.power })
local colors = setmetatable({
	class = classColors, reaction = reactionColors, power = powerColors,
	tapped = Copy(oUF.colors.tapped or GREY), disconnected = Copy(oUF.colors.disconnected or GREY),
}, { __index = oUF.colors })

local hostile = Copy(oUF.colors.reaction[2] or { 0.8, 0.3, 0.22 })
local neutral = Copy(oUF.colors.reaction[4] or { 0.9, 0.7, 0 })
local friendly = Copy(oUF.colors.reaction[5] or { 0, 0.6, 0.1 })
for index = 1, 8 do
	reactionColors[index] = index <= 3 and hostile or index == 4 and neutral or friendly
end

ns.ColorGroups = {}
local function Group(title, note)
	local group = { title = title, note = note }
	ns.ColorGroups[#ns.ColorGroups + 1] = group
	return group
end
local function Add(group, key, label, color)
	group[#group + 1] = { key = key, label = label, color = color }
end

local health = Group('Health status')
Add(health, 'missingHealth', 'Missing health', Color.missingHealth)
Add(health, 'hostile', 'Hostile', hostile)
Add(health, 'neutral', 'Neutral', neutral)
Add(health, 'friendly', 'Friendly', friendly)
Add(health, 'tapped', 'Tapped', colors.tapped)
Add(health, 'disconnected', 'Offline', colors.disconnected)

local frames = Group('Frames', 'The flat frames: panel, portrait ring, and what shows in combat or in a vehicle.')
Add(frames, 'frameBorder', 'Frame border', Color.frameBorder)
Add(frames, 'frameBg', 'Frame background', Color.frameBg)
Add(frames, 'cellBg', 'Group cell background', Color.cellBg)
Add(frames, 'portraitBorder', 'Portrait border', Color.portraitBorder)
Add(frames, 'vehicleBorder', 'In a vehicle', Color.vehicleBorder)
Add(frames, 'deadBar', 'Dead / ghost: health', Color.deadBar)
Add(frames, 'deadPower', 'Dead / ghost: resource', Color.deadPower)
Add(frames, 'deadBorder', 'Dead / ghost: edge and ring', Color.deadBorder)
Add(frames, 'aggroLine', 'Aggro border', Color.aggroLine)
Add(frames, 'aggroGlow', 'Aggro overlay', Color.aggroGlow)

-- { token, label, power index }. Mana, Insanity and Maelstrom start with the mockup's colours.
local POWER = {
	{ 'MANA', 'Mana', 0 }, { 'RAGE', 'Rage', 1 }, { 'FOCUS', 'Focus', 2 }, { 'ENERGY', 'Energy', 3 },
	{ 'RUNIC_POWER', 'Runic Power', 6 }, { 'LUNAR_POWER', 'Astral Power', 8 }, { 'MAELSTROM', 'Maelstrom', 11 },
	{ 'INSANITY', 'Insanity', 13 }, { 'FURY', 'Fury', 17 }, { 'PAIN', 'Pain', 18 },
}
local MOCKUP_POWER = { MANA = Color.mana, INSANITY = Color.special.INSANITY, MAELSTROM = Color.special.MAELSTROM,
	LUNAR_POWER = Color.special.LUNAR_POWER }
local power = Group('Power')
for _, p in ipairs(POWER) do
	local color = MOCKUP_POWER[p[1]] or Copy(oUF.colors.power[p[1]] or GREY)
	powerColors[p[1]], powerColors[p[3]] = color, color
	Add(power, 'power.' .. p[1], p[2], color)
end
Add(power, 'emptyPower', 'Empty bar background', Color.emptyPower)
-- Stagger (brewmaster): oUF picks one of three by how much is staggered.
local stagger, gameStagger = {}, oUF.colors.power.STAGGER or {}
for index, entry in ipairs({ { STAGGER_GREEN_INDEX or 1, 'Stagger low', { 0.52, 1, 0.52 } },
	{ STAGGER_YELLOW_INDEX or 2, 'Stagger medium', { 1, 0.98, 0.72 } }, { STAGGER_RED_INDEX or 3, 'Stagger high', { 1, 0.42, 0.42 } } }) do
	stagger[entry[1]] = Copy(gameStagger[entry[1]] or entry[3])
	Add(power, 'stagger' .. index, entry[2], stagger[entry[1]])
end
powerColors.STAGGER = stagger
Add(power, 'boss', 'Boss bar', Color.boss)
Add(power, 'bossBack', 'Boss bar background', Color.bossBack)

local classes = Group('Classes', 'Health, portrait glow, cast bar, combo points. Not the borders (General tab).')
-- The mockup's class colours (artboard "class icon and colours"): the game's, except
-- for Priest (a soft grey instead of white) and Shaman (0070de).
local MOCKUP_CLASS = {
	WARRIOR = 'c79c6e', PALADIN = 'f58cba', HUNTER = 'abd473', ROGUE = 'fff569', PRIEST = 'e6e6e6',
	DEATHKNIGHT = 'c41f3b', SHAMAN = '0070de', MAGE = '69ccf0', WARLOCK = '9482c9', MONK = '00ff96',
	DRUID = 'ff7d0a', DEMONHUNTER = 'a330c9',
}
for _, class in ipairs(CLASS_SORT_ORDER or {}) do
	local game = oUF.colors.class[class]
	local hex = MOCKUP_CLASS[class]
	if hex then
		game = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
	end
	if game then
		classColors[class] = Copy(game)
		local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
		Add(classes, 'class.' .. class, name, classColors[class])
	end
end

local cast = Group('Cast bar', 'The fill of the cast bar: what is being cast.')
Add(cast, 'cast.normal', 'Spell', ns.CastColor.normal)
Add(cast, 'cast.interrupted', 'Interrupted', ns.CastColor.interrupted)
Add(cast, 'cast.immune', 'Cannot be interrupted', ns.CastColor.immune)
Add(cast, 'cast.craft', 'Crafting, gathering', ns.CastColor.craft)
Add(cast, 'cast.item', 'Item (hearthstone, toys...)', ns.CastColor.item)

local auras = Group('Debuffs','Debuff colours by type (cells, icon borders). A debuff with no type has no colour.')
Add(auras, 'debuff.Magic', 'Magic', Color.debuffType.Magic)
Add(auras, 'debuff.Curse', 'Curse', Color.debuffType.Curse)
Add(auras, 'debuff.Disease', 'Disease', Color.debuffType.Disease)
Add(auras, 'debuff.Poison', 'Poison', Color.debuffType.Poison)
Add(auras, 'buffBorder', 'Buff border', Color.buffBorder)

-- Remember each default, then apply the saved changes (before any frame is built).
for _, group in ipairs(ns.ColorGroups) do
	for _, entry in ipairs(group) do
		entry.default = Copy(entry.color)
	end
end

-- Every colour from the profile: its saved change, or the default.
-- Edits the colour tables in place, so whatever reads them sees the change.
local function LoadColors()
	for _, group in ipairs(ns.ColorGroups) do
		for _, entry in ipairs(group) do
			local saved, c = ns.db.colors[entry.key], entry.default
			if type(saved) == 'table' and saved.r then
				c = { saved.r, saved.g, saved.b }
			end
			entry.color[1], entry.color[2], entry.color[3] = c[1], c[2], c[3]
		end
	end
end
LoadColors()

-- Font and bar texture of a frame: its own when its override box is ticked,
-- otherwise the General ones. Pet/ToT text is 4 smaller than General's size.
local function MediaSource(self)
	return self.db.mediaOverride and self.db or ns.db
end

-- The outline of the texts (each frame's own setting): the flags SetFont takes.
ns.OUTLINES = { none = '', outline = 'OUTLINE', thick = 'THICKOUTLINE', mono = 'MONOCHROME,OUTLINE' }

-- `key` (name / health / power / special): the text's own size and outline (`db.textFont[key]`, set on the text's own tab),
-- else the frame's.
local function FontOf(self, key)
	local source = MediaSource(self)
	local own = key and self.db.textFont and self.db.textFont[key]
	-- Pet / ToT text is 12 where the others have 16: the same proportion of whatever size is set.
	-- (the size is always the frame's own; only the font and texture can come from General)
	local size = ((own and own.size) or self.db.fontSize or ns.db.fontSize or 16) * self.fontRatio
	if self.isSmall then
		size = size / (self.db.scale or 1) -- Pet / ToT are the main frame scaled down
	end
	return ns.MediaPath('font', (own and own.font) or source.font), size, ns.OUTLINES[(own and own.outline) or self.db.fontOutline or 'outline'] or 'OUTLINE'
end

local function TextureOf(self)
	return ns.MediaPath('statusbar', MediaSource(self).barTexture)
end

-- Texts remember their size relative to the frame's font size (cast text -2).
local function Text(self, parent, delta, justify, key)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	local font, size, flags = FontOf(self, key)
	text:SetFont(font, math.max(4, size + delta), flags)
	text:SetJustifyH(justify or 'LEFT')
	text:SetWordWrap(false)
	self.Texts[#self.Texts + 1] = { text, delta, key }
	return text
end

-- Bars remember themselves so the bar texture can change live.
local function StatusBar(self, parent)
	local bar = CreateFrame('StatusBar', nil, parent)
	bar:SetStatusBarTexture(TextureOf(self))
	self.Bars[#self.Bars + 1] = bar
	return bar
end

-- Backgrounds remember their colour so a change in Colours reaches them.
-- Ones that are recoloured elsewhere (health, special bar) clear `.color`.
local function Back(self, bar, color)
	local back = bar:CreateTexture(nil, 'BACKGROUND')
	back:SetAllPoints()
	back:SetColorTexture(color[1], color[2], color[3])
	back.color = color
	self.Backs[#self.Backs + 1] = back
	return back
end

-- An invisible region used only as an anchor box for art.
local function Box(parent)
	return parent:CreateTexture(nil, 'BACKGROUND')
end

-- Places a fill inside the opening of its border piece.
local function FitHole(region, box, hole)
	region:ClearAllPoints()
	region:SetPoint('TOPLEFT', box, 'TOPLEFT', hole[1], -hole[3])
	region:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', -hole[2], hole[4])
end

local function OnGeometry(self, func)
	self.Geometry[#self.Geometry + 1] = func
end

-- Rows under the main bar close up when something isn't showing, as on page 2.
-- Bar rows are the fill, sitting inside their border, so they are placed by
-- their opening and step down by the full border height.
local NO_HOLE = { 0, 0, 0, 0 }

-- "Detach special resource": the combo points and the special bars (rows marked `special`) stand in one box that
-- has its own place: next to the bars (the side picked) or on the screen. The box keeps them stacked as under the bar.
local OPPOSITE = {
	TOP = 'BOTTOM', BOTTOM = 'TOP', LEFT = 'RIGHT', RIGHT = 'LEFT', CENTER = 'CENTER',
	TOPLEFT = 'BOTTOMRIGHT', TOPRIGHT = 'BOTTOMLEFT', BOTTOMLEFT = 'TOPRIGHT', BOTTOMRIGHT = 'TOPLEFT',
}
local function PlaceDetached(self, spacing)
	local box = self.DetachBox
	if not box then
		return
	end
	local width = (self.BarBox and self.BarBox:GetWidth()) or 0
	box:SetWidth(width > 1 and width or self.db.width)
	local y = 0
	for _, row in ipairs(self.Rows) do
		if row.special and row:IsShown() then
			local hole = row.hole or NO_HOLE
			row:ClearAllPoints()
			row:SetPoint('TOPLEFT', box, 'TOPLEFT', hole[1], -(y + hole[3]))
			row:SetPoint('TOPRIGHT', box, 'TOPRIGHT', -hole[2], -(y + hole[3]))
			y = y + (row.boxHeight or row:GetHeight()) + spacing
		end
	end
	box:SetHeight(math.max(1, y - spacing))
	local db = self.db
	local anchor = db.detachAnchor or 'BOTTOM'
	local x, off = db.detachX or 0, db.detachY or 0
	box:ClearAllPoints()
	if anchor == 'SCREEN' then
		-- (offsets are in screen pixels: the box lives in the frame's scale)
		local scale = box:GetEffectiveScale() / UIParent:GetEffectiveScale()
		box:SetPoint('CENTER', UIParent, 'CENTER', x / scale, off / scale)
	else
		box:SetPoint(OPPOSITE[anchor] or 'TOP', self.BarBox or self, anchor, x, off)
	end
end

local function Restack(self)
	local spacing = ns.db.barSpacing
	local y = (self.barHeight or self.db.height) + spacing
	local hidden = self.db.hideSpecial -- ("Hide special resource": the special rows are invisible and take no room)
	local detached = not hidden and self.DetachBox and self.db.detachSpecial
	for _, row in ipairs(self.Rows) do
		if hidden and row.special then
			-- (nothing to place)
		elseif detached and row.special then
			-- (it stands in the detach box, below)
		-- (a cast bar on its own place takes no room under the bar; an attached one always does)
		elseif (row == self.Castbar and not row.detached) or (row ~= self.Castbar and row:IsShown()) then
			local hole = row.hole or NO_HOLE
			-- an attached cast bar leaves room for its spell icon, so the icon stays inside the frame
			local isCast = row == self.Castbar
			local icon = (isCast and row.iconWidth) or 0
			local left = hole[1] + (row.iconSide ~= 'RIGHT' and icon or 0)
			local right = hole[2] + (row.iconSide == 'RIGHT' and icon or 0)
			row:ClearAllPoints()
			row:SetPoint('TOPLEFT', self.BarBox, 'TOPLEFT', left, -(y + hole[3]))
			row:SetPoint('TOPRIGHT', self.BarBox, 'TOPRIGHT', -right, -(y + hole[3]))
			y = y + (row.boxHeight or row:GetHeight()) + spacing
		end
	end
	self.rowsBottom = y - spacing -- from the bar's top: where the aura groups "under the frame" start
	if detached then
		PlaceDetached(self, spacing)
	elseif self.DetachBox then
		self.DetachBox:SetSize(1, 1) -- (nothing in it: the rows are back under the bar)
	end
	if ns.PlaceAuras then
		ns.PlaceAuras(self)
	end
end

local function AddRow(self, row, isLast)
	self.Rows[#self.Rows + 1] = row
	if not isLast then
		row:HookScript('OnShow', function() Restack(self) end)
		row:HookScript('OnHide', function() Restack(self) end)
	end
end

-- Portraits -----------------------------------------------------------------

local function UnitColor(unit)
	if unit == 'pet' then
		-- The pet wears its owner's class colour (the player frame's), like a player: bar, back, portrait.
		local c = classColors[select(2, UnitClass('player'))]
		if c then
			return c[1], c[2], c[3], true
		end
	end
	if UnitIsPlayer(unit) then
		local _, class = UnitClass(unit)
		local c = class and classColors[class]
		if c then
			return c[1], c[2], c[3], true
		end
	end
	local reaction = UnitReaction(unit, 'player')
	local c = reaction and reactionColors[reaction]
	if c then
		return c[1], c[2], c[3], false
	end
	return 0.6, 0.6, 0.6, false
end

-- Icons for players; NPCs a 2D picture (default, lightest) or a 3D model
-- (the frame's "NPC portrait" setting). Models are never loaded for players.
local ICON_STYLES = { specclass = true, spec = true, class = true }

local function PortraitMode(self)
	local mode = self.db.portrait
	if ICON_STYLES[mode] then
		if UnitIsPlayer(self.unit) then
			return 'icon'
		end
		return self.db.npcPortrait == '3d' and '3d' or '2d'
	end
	return mode
end

-- specclass: spec icon + small class icon on the bar.
-- spec: spec icon only (the class icon is still the fallback until the spec is
--       known, e.g. low level or a failed inspect).
-- class: class icon only. Never inspects, so it is the lightest.
local function UpdateIcon(self)
	local unit = self.unit
	local icon = self.PortraitIcon
	local style = self.db.portrait
	local _, class = UnitClass(unit)
	local spec
	local sample = self.sample -- unlocked: a made-up member (see MakeSample)
	if sample then
		class = sample.class
		spec = style ~= 'class' and sample.spec or nil
	elseif style == 'class' then
		spec = nil
	elseif UnitIsUnit(unit, 'player') then
		local index = UnitLevel('player') >= (SHOW_SPEC_LEVEL or 10) and GetSpecialization()
		spec = index and GetSpecializationInfo(index)
	elseif UnitIsPlayer(unit) then
		spec = Inspect.GetSpec(UnitGUID(unit))
		if not spec and ns.db.inspect and (unit == 'target' or unit == 'focus') then
			Inspect.Request(unit)
		end
	end
	-- The picture is cut to the portrait's shape (circle, droplet): _c / _d / _dm.
	local cut = self.iconSuffix or ''
	local set = self.db.portraitSet
	if spec and spec > 0 then
		ns.ApplyIcon(icon, 'spec', spec, cut, set, class)
	elseif class then
		ns.ApplyIcon(icon, 'class', class, cut, set)
	end
	icon:Show()

	local small = self.ClassIcon
	if small then
		-- Only next to a spec icon: when the portrait already falls back to the
		-- class icon, showing it twice would be redundant.
		if style == 'specclass' and spec and spec > 0 and class and UnitIsPlayer(unit) then
			ns.ApplyIcon(small, 'class', class, '', set)
			small:Show()
		else
			small:Hide()
		end
	end
end

-- The icon art and 2D pictures fill the whole portrait (they are made to fit the frame). The
-- game's own class icon, used when the ApakUI_Portraits art is not installed, is a square that
-- sits smaller on the coloured glow.
local function IconSmall()
	return not ns.HasPortraitArt()
end

local function FitIcon(self, small)
	if self.iconSmall == small then
		return
	end
	self.iconSmall = small
	local icon, inset = self.PortraitIcon, small and self.iconInset or 0
	icon:ClearAllPoints()
	icon:SetPoint('TOPLEFT', self.PortraitInner, 'TOPLEFT', inset, -inset)
	icon:SetPoint('BOTTOMRIGHT', self.PortraitInner, 'BOTTOMRIGHT', -inset, inset)
end

-- Replaces oUF's portrait update so a model is only touched when it is needed.
local function PortraitOverride(self, event, unit)
	if not unit or not UnitIsUnit(self.unit, unit) then
		return
	end
	local model = self.Portrait
	local mode = PortraitMode(self)

	-- No portrait: nothing to load at all (the class icon goes with the portrait).
	if mode == 'none' then
		model:Hide()
		model.guid = nil
		if self.ClassIcon then
			self.ClassIcon:Hide()
		end
		return
	end

	if mode == 'icon' then
		model:Hide()
		model.guid = nil
		local small = IconSmall()
		FitIcon(self, small)
		-- No background to see when the icon fills the frame.
		self.PortraitBack:SetShown(small)
		self.PortraitGlow:SetShown(small)
		UpdateIcon(self)
		return
	end

	self.PortraitBack:Show()
	self.PortraitGlow:Show()
	if self.ClassIcon then
		self.ClassIcon:Hide()
	end
	if mode == '2d' then
		model:Hide()
		model.guid = nil
		FitIcon(self, false)
		self.PortraitIcon.apakIcon = nil
		self.PortraitIcon:SetTexCoord(0, 1, 0, 1) -- (the game's own class icon is cropped: the picture is not)
		SetPortraitTexture(self.PortraitIcon, self.unit)
		self.PortraitIcon:Show()
		return
	end

	self.PortraitIcon:Hide()
	model:Show()
	local guid = UnitGUID(unit)
	local available = UnitIsConnected(unit) and UnitIsVisible(unit)
	if event ~= 'OnUpdate' or model.guid ~= guid or model.state ~= available then
		model:ClearModel()
		if available then
			model:SetCamDistanceScale(1)
			model:SetPortraitZoom(1)
			model:SetPosition(0, 0, 0)
			model:SetUnit(unit)
		else
			model:SetCamDistanceScale(0.25)
			model:SetPortraitZoom(0)
			model:SetPosition(0, 0, 0.25)
			model:SetModel([[Interface\Buttons\TalkToMeQuestionMark.m2]])
		end
		model.guid, model.state = guid, available
	end
end

-- shaped: a main frame's portrait (circle / droplet / square, a Plate that
-- scales evenly); otherwise a small frame's (pet, ToT), a stretching Slot.
local function BuildPortrait(self, box, inset, slotName, shaped, artParent)
	local inner = CreateFrame('Frame', nil, box)
	inner:SetPoint('TOPLEFT', inset, -inset)
	inner:SetPoint('BOTTOMRIGHT', -inset, inset)

	self.PortraitBack = inner:CreateTexture(nil, 'BACKGROUND')
	self.PortraitBack:SetAllPoints()
	self.PortraitGlow = inner:CreateTexture(nil, 'BORDER')
	self.PortraitGlow:SetAllPoints()
	self.PortraitGlow:SetTexture(Media.Glow)

	local model = CreateFrame('PlayerModel', nil, inner)
	model:SetAllPoints()
	model:SetFrameLevel(inner:GetFrameLevel() + 1)
	self.Portrait = model
	model.Override = PortraitOverride

	self.PortraitInner = inner
	self.PortraitIcon = inner:CreateTexture(nil, 'ARTWORK')
	self.shaped = shaped
	if shaped then
		self.PortraitSlot = Art.Ring(self, artParent or self.ArtFrame, slotName, box, 'portraitBorder', self.mirrored)
	else
		self.PortraitSlot = Art.Slot(self, self.ArtFrame, slotName, box)
	end

	OnGeometry(self, function()
		local db = self.db
		local frameInset = inset
		if shaped then
			-- The frame's thickness grows with the frame, so the picture keeps its place.
			frameInset = inset * db.height / Size.barHeight
			inner:SetPoint('TOPLEFT', frameInset, -frameInset)
			inner:SetPoint('BOTTOMRIGHT', -frameInset, frameInset)
		end
		-- The icon keeps the mockup's 50/80 proportion at any portrait size.
		self.iconInset = db.height * Size.iconRatio - frameInset
		local small = self.iconSmall ~= false
		self.iconSmall = nil
		FitIcon(self, small)
	end)
end

--- A party cell's portrait (setting `portrait` other than 'none'): a square on the left of the cell, touching the health / resource
-- bars (their edge, inside the aggro ring), as tall as those bars together and growing with the cell, with the same shapes,
-- pictures and options as the main frames' (the cell's own role icon stays). The aggro ring and the highlight are over it.
-- `self.FitCellPortrait(inset)` is called by the cell's own geometry (Raid.lua) with the room of its rings.
function ns.BuildCellPortrait(self)
	local level = self:GetFrameLevel()
	local box = CreateFrame('Frame', nil, self)
	box:SetFrameLevel(level + 2) -- (under the cell's art, level + 10: the rings)
	local art = CreateFrame('Frame', nil, self) -- the portrait's own frame (its ring), also under the cell's art
	art:SetAllPoints()
	art:SetFrameLevel(level + 4)
	self.PortraitBox = box
	self.mirrored = false
	BuildPortrait(self, box, Size.portraitInset, 'portrait_droplet', true, art)
	self.FitCellPortrait = function(inset)
		local db = self.db
		local none = db.portrait == 'none'
		box:SetShown(not none)
		self.PortraitSlot:SetShown(not none)
		local size = math.max(1, db.height - 2 * inset) -- (the health and resource bars, without the rings round them)
		box:ClearAllPoints()
		box:SetPoint('TOPRIGHT', self, 'TOPLEFT', inset, -inset)
		box:SetSize(size, size)
		local shape = db.portraitShape
		if shape ~= 'circle' and shape ~= 'square' then
			shape = 'droplet'
		end
		self.shape = shape
		self.PortraitSlot:SetPiece('portrait_' .. shape)
		self.PortraitSlot:Fit(size)
		-- The picture and its background are cut to the same shape.
		local cut = shape == 'circle' and '_c' or (shape == 'droplet' and '_d') or ''
		if cut ~= self.iconSuffix then
			self.iconSuffix = cut
			self.PortraitIcon.apakIcon = nil -- the next update loads the cut one
		end
		local inner = self.PortraitInner
		if inner.SetClipsChildren then
			inner:SetClipsChildren(true)
		end
		local modelInset = 0
		if shape ~= 'square' then
			modelInset = (size - 2 * Size.portraitInset * size / Size.barHeight) * (1 - 1 / math.sqrt(2)) / 2
		end
		self.Portrait:ClearAllPoints()
		self.Portrait:SetPoint('TOPLEFT', inner, 'TOPLEFT', modelInset, -modelInset)
		self.Portrait:SetPoint('BOTTOMRIGHT', inner, 'BOTTOMRIGHT', -modelInset, modelInset)
		if cut == '' then
			self.PortraitBack:SetTexture([[Interface\Buttons\WHITE8X8]])
		else
			self.PortraitBack:SetTexture(Media.Shape .. cut)
		end
		if not none and self.unit and UnitExists(self.unit) and self.Portrait.ForceUpdate then
			self.Portrait:ForceUpdate() -- (the picture is made now)
		end
	end
end

-- Bars ----------------------------------------------------------------------

-- A main frame (Frames 22): the portrait is a square as tall as the frame; the
-- bars (a header, and a border round health + resource) sit beside it, a bit
-- lower. Without a portrait the frame is just the bars. All of it keeps the
-- mockup's proportions at any `height` (t = height / 89.1).
local function BarMetrics(db)
	local t = db.height / Size.barHeight
	local top, bottom = Size.barTop * t, Size.barBottom * t
	if db.portrait == 'none' then
		bottom = Size.npCut * t -- a bar-only frame is shorter than the portrait (Bigger Health does not change its height: the
		-- health only gets the room of the header, inside the same frame)
	end
	return top, math.max(30, db.height - top - bottom), t -- bars' top offset, bars' height, scale
end

-- Width of a main/party frame: portrait + gap + bar, or just the bar.
local function FrameWidth(db)
	if db.portrait == 'none' then
		return db.width
	end
	return db.height + Size.gap * db.height / Size.barHeight + db.width
end

local function FrameHeight(db)
	if db.cell then
		return db.height -- a group cell: the settings' size as it is
	end
	if db.portrait == 'none' then
		local _, height = BarMetrics(db)
		return height
	end
	return db.height
end

-- Where a text stands (Options: a frame's Health and Resource Bars tab, Name / Health / Resource / Special):
-- `cfg.point` is a place of its container (top left, top, ... bottom right), `cfg.x` / `cfg.y` the offset in px
-- from it (+x right, +y up). The text is held between the container's two sides at that height, so it can
-- never spill out sideways, and it is justified to the side its place is on.
function ns.PlaceText(text, container, cfg)
	local point = cfg.point or 'CENTER'
	local v = point:find('TOP') and 'TOP' or (point:find('BOTTOM') and 'BOTTOM' or '')
	local h = point:find('LEFT') and 'LEFT' or (point:find('RIGHT') and 'RIGHT' or 'CENTER')
	local x, y = cfg.x or 0, cfg.y or 0
	text:ClearAllPoints()
	text:SetPoint(v .. 'LEFT', container, v .. 'LEFT', h == 'RIGHT' and 0 or x, y)
	text:SetPoint(v .. 'RIGHT', container, v .. 'RIGHT', h == 'LEFT' and 0 or x, y)
	text:SetJustifyH(h)
end

-- The name's container: the header strip of the frame, as wide as the bar up to where the badges begin (`right`
-- is where they begin, negative from the right edge). The strip is as tall as twice the text's centre line, so
-- "left, middle" is where the name has always been (a small frame keeps its text a little lower).
function ns.PlaceName(self, name, box, right)
	local area = self.NameArea
	if not area then
		area = CreateFrame('Frame', nil, self.TextFrame)
		self.NameArea = area
	end
	area:ClearAllPoints()
	area:SetPoint('TOPLEFT', box, 'TOPLEFT', 0, 0)
	area:SetPoint('TOPRIGHT', box, 'TOPRIGHT', right, 0)
	area:SetHeight(math.max(1, 2 * (self.textCenterY or 0)))
	local texts = self.db and self.db.textPos
	local cfg = texts and texts.name or ns.TextPos().name
	ns.PlaceText(name, ns.TextContainer(self, 'name', cfg.anchor), cfg)
end

--- The part of the frame a text is anchored to: its own bar ('own'), or another part (header, health bar,
-- resource bar, special bar, the whole frame). A part the frame doesn't have falls back to the text's own.
function ns.TextContainer(self, key, anchor)
	local own = { name = self.NameArea, health = self.Health, power = self.Power, special = self.SpecialArea }
	if anchor == nil or anchor == 'own' then
		return own[key]
	end
	local parts = { header = self.NameArea, health = self.Health, power = self.Power, special = self.SpecialArea,
		frame = self.BarBox }
	return parts[anchor] or own[key]
end

--- Puts every text of a main frame where its settings say (name, health, resource, special resource).
function ns.PlaceTexts(self)
	local texts = self.db and self.db.textPos or {}
	local defaults = ns.TextPos()
	if self.NameText and self.BarBox and self.levelInName then
		ns.PlaceName(self, self.NameText, self.BarBox, self.badgeLimit or -6)
	end
	if self.HealthText and self.Health then
		local cfg = texts.health or defaults.health
		ns.PlaceText(self.HealthText, ns.TextContainer(self, 'health', cfg.anchor), cfg)
	end
	if self.PowerText and self.Power then
		local cfg = texts.power or defaults.power
		ns.PlaceText(self.PowerText, ns.TextContainer(self, 'power', cfg.anchor), cfg)
	end
	if self.SpecialText and self.SpecialArea then
		local cfg = texts.special or defaults.special
		ns.PlaceText(self.SpecialText, ns.TextContainer(self, 'special', cfg.anchor), cfg)
	end
end

--- All the frames again (a text's place was changed in the options): out of combat or in, they are only texts.
function ns.PlaceAllTexts()
	for _, frame in pairs(ns.Frames) do
		ns.PlaceTexts(frame)
	end
	for _, frame in pairs(ns.BossFrames or {}) do
		ns.PlaceTexts(frame)
	end
	-- The group cells (Raid.lua): their whole layout is placed again (a text is only a part of it).
	if ns.CellGeometry then
		for _, frame in pairs(ns.PartyFrames or {}) do
			ns.CellGeometry(frame)
		end
		for _, header in pairs(ns.RaidHeaders or {}) do
			for _, frame in pairs(header.apakFrames or {}) do
				ns.CellGeometry(frame)
			end
		end
	end
end

local function BuildMainBars(self)
	local box, art = self.BarBox, self.BarArt
	local mirrored = self.mirrored

	-- One flat panel holds the header, health and resource (Unit Frames 02). Its dark
	-- fill sits behind the bars, its light edge over them. Both are white art coloured
	-- from Media > Colours. The aggro border and the red glow over the header are
	-- shown by Overlays; a vehicle recolours the edge instead of drawing something new.
	self.PanelBack = CreateFrame('Frame', nil, self)
	self.PanelBack:SetAllPoints()
	self.PanelBack:SetFrameLevel(self:GetFrameLevel())
	self.PanelBox, self.HeaderBox = Box(art), Box(art)
	self.BorderBox = self.PanelBox -- (the aggro element and the cast bar read this name)
	-- (Unit Frames 03) The panel is plain colour: a rounded rectangle in the background colour and, behind it, the same
	-- shape a line larger in the border colour (so the border lies outside the panel). Only the corners are a picture.
	self.PanelBg = Art.Round(self, self.PanelBack, self.PanelBox, 'BACKGROUND', 0, 'frameBg', Size.cornerRadius, 0)
	self.PanelArt = Art.Round(self, self.PanelBack, self.PanelBox, 'BACKGROUND', -1, 'frameBorder', Size.cornerRadius + Size.panelLine, Size.panelLine)
	-- Aggro (Unit Frames 03): only a 1 px red border, round the health AND the resource bar together (no overlay,
	-- no gradient). It stands just outside the bars, over the panel's own room round them.
	self.BarsBox = Box(art)
	self.Over = {
		aggroBorder = Art.Border(self, art, self.BarsBox, 'OVERLAY', 3, 'aggroLine', Size.cornerRadius + 1, 1),
	}

	local Health = StatusBar(self, box)
	Health.frequentUpdates = true
	Health.colorTapping = true
	Health.colorDisconnected = true
	Health.colorClass = true
	Health.colorReaction = true
	self.HealthBack = Back(self, Health, Color.missingHealth)
	self.HealthBack.color = nil -- UpdateState colours it
	self.Health = Health

	local Power = StatusBar(self, box)
	Power.frequentUpdates = true
	Power.colorPower = true
	Power.colorDisconnected = true
	self.PowerBack = Back(self, Power, Color.emptyPower)
	self.PowerBack.color = nil -- coloured from the resource's own colour (PaintPowerBack)
	self.Power = Power
	-- The corners of the health bar stand on their own frame above the heal / shield bars (children of Health),
	-- or those would cover them at full health and show square ends.
	local cornerHolder = CreateFrame('Frame', nil, Health)
	cornerHolder:SetAllPoints(Health)
	cornerHolder:SetFrameLevel(Health:GetFrameLevel() + 3)
	local healthCorners = Art.Corners(self, Health, Size.cornerRadius, 'frameBg', cornerHolder) -- rounded ends ("Corner radius")
	local powerCorners = Art.Corners(self, Power, Size.cornerRadius, 'frameBg')
	self.healthCorners, self.powerCorners = healthCorners, powerCorners

	local name = Text(self, self.TextFrame, 0, nil, 'name')
	self:Tag(name, '[apak:name]')
	self.NameText, self.levelInName = name, true -- the unlocked samples write here too

	-- Which pieces, and where the bars sit inside them, depends on the frame:
	-- with / without a portrait, and the circle's border (slanted, reaching under it).
	OnGeometry(self, function(db)
		local none = db.portrait == 'none'
		local _, barHeight = BarMetrics(db)
		-- One setting: the gap between health and resource; the space round them is 1.8 times it.
		local gap = db.barGap or Size.panelGap
		-- The bars' rounded ends are four small pieces in the panel's colour. A piece must lie inside the panel's own
		-- curve, or its square outer corner shows beyond the rounded outline (a dark nub). That needs the bar to stand at
		-- least 0.3 x the corner radius from the panel's edge, so the room around the bars never goes below that.
		local radius = db.cornerRadius or Size.cornerRadius
		-- (room 0 and square corners: the bars touch the border; the 1 px aggro border is then drawn over it)
		local least = radius > 0.05 and (radius * 0.3 + 0.4) or 0
		-- With corner masks the bars may stand closer than that: the masks then cut the bars themselves.
		local cut = self.cornerMasks and gap * 1.8 < least
		local pad = cut and gap * 1.8 or math.max(gap * 1.8, least)
		-- "Bigger Health" (example 2): no header zone, the health bar goes up to the top of the frame, at the same
		-- distance from it as the resource bar is from the health bar; the name and the badges stand over the bar.
		local bigger = db.biggerHealth and true or false
		self.borderless, self.biggerHealth = false, bigger
		local headerHeight = bigger and pad or (none and Size.npHeader or Size.panelHeader) -- (the same space as at the sides)
		self.nameTop = false -- (the name keeps the header's place in both modes)
		self.textCenterY = (none and Size.npHeader or Size.panelHeader) / 2 -- the same place with or without Bigger Health
		local small = db.scale or 1
		if small < 0.8 then
			self.textCenterY = self.textCenterY + 3 / small -- small frames (Pet, ToT): the text a few screen pixels lower
		end
		local circle = not none and db.portraitShape == 'circle'
		-- the panel runs under the portrait up to the portrait's middle (the frames overlap by -gap)
		local extra = none and 0 or db.height * (0.5 + Size.gap / Size.barHeight)

		-- The panel reaches under the portrait (left, or right when mirrored); the header
		-- zone (where the red glow goes) is its top part.
		local panelLeft, panelRight = mirrored and 0 or -extra, mirrored and extra or 0
		self.PanelBox:ClearAllPoints()
		self.PanelBox:SetPoint('TOPLEFT', box, 'TOPLEFT', panelLeft, 0)
		self.PanelBox:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', panelRight, 0)
		self.HeaderBox:ClearAllPoints()
		self.HeaderBox:SetPoint('TOPLEFT', box, 'TOPLEFT', panelLeft, 0)
		self.HeaderBox:SetPoint('BOTTOMRIGHT', box, 'TOPRIGHT', panelRight, -headerHeight)

		-- Bars: health on top, resource under it, inside the panel. nearIn = how far the
		-- edge facing the portrait is inside the bar box (negative: under the portrait).
		local side = pad
		local first = headerHeight
		local avail = barHeight - first - pad -- health + gap + resource
		local resource = math.max(4, math.min(db.powerHeight, avail - gap - 8))
		-- "No resources": the health takes the whole room. The (invisible) resource bar keeps its size at the bottom of
		-- it, so a text hung on it still has a place.
		local hidden = db.hideResource and true or false
		local healthHeight = hidden and avail or (avail - gap - resource)
		local function Place(bar, nearIn, y, height)
			local left, right = nearIn, -side
			if mirrored then
				left, right = side, -nearIn
			end
			bar:ClearAllPoints()
			bar:SetPoint('TOPLEFT', box, 'TOPLEFT', left, y)
			bar:SetPoint('TOPRIGHT', box, 'TOPRIGHT', right, y)
			bar:SetHeight(height)
		end
		local top = -first
		-- (a health that reaches the bottom goes as far under the circle as the resource bar does)
		Place(Health, circle and -(hidden and Size.circle.power or Size.circle.health) or side, top, healthHeight)
		Place(Power, circle and -Size.circle.power or side, hidden and (top - avail + resource) or (top - healthHeight - gap), resource)
		-- Corner radius: the panel and the bar ends (never more than half of what they round).
		self.PanelBg:SetRadius(math.min(radius, barHeight / 2))
		self.PanelArt:SetRadius(math.min(radius, barHeight / 2) + Size.panelLine)
		-- Corner masks: where a bar reaches into a corner of the panel (on the side away from the portrait), it is cut on
		-- a curve that runs along the panel's own; the covering piece of that corner is then not used.
		local outer = math.min(radius, barHeight / 2)
		local inside = outer - pad -- the radius of that curve
		local function CutCorners(corners, barTop, height)
			local at = {}
			if cut and inside > 0.5 then
				local up, down = barTop < outer, barTop + height > barHeight - outer
				local left, right = none or mirrored, none or not mirrored
				at[1], at[2], at[3], at[4] = up and left, up and right, down and left, down and right
			end
			corners.cut = at
			return at
		end
		local healthCut = CutCorners(healthCorners, first, healthHeight)
		local powerCut = CutCorners(powerCorners, hidden and (first + avail - resource) or (first + healthHeight + gap), resource)
		if self.cornerMasks then
			-- Bars right on the border: the dark corner of the panel is left out where a bar is cut. Both have the same soft
			-- edge there, and the dark showed through it as a faint line; now only the border's own colour is under it.
			local bare = {}
			for index = 1, 4 do
				bare[index] = pad < 0.5 and (healthCut[index] or powerCut[index]) or false
			end
			self.PanelBg.hideDisc = bare
			self.PanelBg:SetRadius(outer)
			for index = 1, 4 do
				Art.Cut(Health, index, healthCut[index], self.PanelBox, pad, inside, Health:GetStatusBarTexture(), self.HealthBack)
				Art.Cut(Power, index, powerCut[index], self.PanelBox, pad, inside, Power:GetStatusBarTexture(), self.PowerBack)
				for _, bar in ipairs(self.prediction and self.prediction.all or {}) do
					Art.Cut(bar, index, healthCut[index], self.PanelBox, pad, inside, bar:GetStatusBarTexture())
				end
			end
		end
		-- Room 0 and a resource bar: the two bars touch, so where they meet they are straight (no rounded ends there).
		local joined = gap < 0.05 and not hidden
		healthCorners.bottom, powerCorners.top = not joined, not joined
		healthCorners:SetRadius(math.min(radius, healthHeight / 2))
		powerCorners:SetRadius(math.min(radius, resource / 2))
		-- The aggro border: round the two bars together (its outer edge 1 px outside them).
		self.BarsBox:ClearAllPoints()
		self.BarsBox:SetPoint('TOPLEFT', Health, 'TOPLEFT')
		self.BarsBox:SetPoint('BOTTOMRIGHT', hidden and Health or Power, 'BOTTOMRIGHT')
		-- (the top corners are the health bar's, the bottom ones the resource bar's: each outer radius = its bar's + 1)
		local topRadius = (healthCut[1] or healthCut[2]) and inside or math.min(radius, healthHeight / 2)
		local lowCut = hidden and healthCut or powerCut
		local lowRadius = (lowCut[3] or lowCut[4]) and inside or math.min(radius, (hidden and healthHeight or resource) / 2)
		self.Over.aggroBorder:SetRadius(topRadius + 1, lowRadius + 1)
		ns.Overlays(self)

		-- The texts stand where the settings say (the name in the header, from the border's end).
		ns.PlaceTexts(self)
	end)

	local hp = Text(self, self.TextFrame, 0, 'RIGHT', 'health')
	self:Tag(hp, '[apak:hp]')
	self.HealthText = hp
	ns.BuildPrediction(self)
	ns.UseDispel(self, true) -- (dispellable debuffs tint the health bar, if the frame's settings ask for it)

	local pp = Text(self, self.TextFrame, 0, 'CENTER', 'power') -- the resource text is in the middle of its bar (by default)
	self:Tag(pp, '[apak:pp]')
	self.PowerText = pp
	ns.PlaceTexts(self)
end

-- Small class icon on the portrait's inner bottom corner, the one towards the bars (shown with the "Spec icons with class"
-- portrait). The Target / Focus portrait is on the right, so its icon is at the bottom left; the Player's is the mirror of it.
-- Scale and X/Y offset come from the frame's settings, from that corner; +X = right, +Y = up.
local function BuildClassIcon(self, mirrored)
	local icon = self.TextFrame:CreateTexture(nil, 'ARTWORK')
	self.ClassIcon = icon
	OnGeometry(self, function(db)
		local size = 28 * db.height / Size.barHeight * db.classIconScale
		icon:SetSize(size, size)
		icon:ClearAllPoints()
		local inner = self.PortraitInner or self.Health
		if mirrored then
			icon:SetPoint('BOTTOMLEFT', inner, 'BOTTOMLEFT', db.classIconX, db.classIconY)
		else
			icon:SetPoint('BOTTOMRIGHT', inner, 'BOTTOMRIGHT', db.classIconX, db.classIconY)
		end
	end)
end

-- Combo points and runes. oUF hides empty points, so the art and dark
-- background live on permanent slots with the bar sitting inside.
-- Special resources (Frames 22, "Combos and Special Resource"): combo points, chi, holy power,
-- arcane charges, soul shards (and the runes) as pips. Three looks: `orb` (art orbs), `flat`
-- (simple bars) and `art` (bars with the art on them), each in the resource's colour. Every
-- pip is a status bar (oUF drives it: shows, hides, values) that is itself invisible; its art
-- texture follows it (a status bar would stretch and reset the piece's texture coordinates).
-- The empty ones are the same piece dark (the shard's own empty shard).
local COMBO_RESOURCE = { ROGUE = 'rogue', DRUID = 'feral', PALADIN = 'paladin', MONK = 'chi', MAGE = 'arcane', WARLOCK = 'warlock' }
local RUNE_RESOURCE = { [250] = 'dkblood', [251] = 'dkfrost', [252] = 'dkunholy' }

local function ComboResource()
	if PLAYER_CLASS == 'DEATHKNIGHT' then
		local spec = GetSpecialization()
		return RUNE_RESOURCE[spec and GetSpecializationInfo(spec) or 0] or 'dkblood'
	end
	return COMBO_RESOURCE[PLAYER_CLASS] or 'paladin'
end

--- The pips are one look now (Unit Frames 02): a border round a dark box, with a rounded fill in the
-- class colour (Media > Colours > Classes). The old three looks and their art are gone.
local function ApplyPips(row)
	row.resource, row.style = ComboResource(), 'flat'
end

local PIP_GAP = 3

local function LayoutPips(row)
	local max = row.max
	local columns = max == 10 and 5 or max
	local rows = max == 10 and 2 or 1
	local height = row.pipHeight
	local width = (row.width - PIP_GAP * (columns - 1)) / columns
	row.offset = 0
	for index, slot in ipairs(row.slots) do
		slot:ClearAllPoints()
		if index > max then
			slot:Hide()
		else
			local line, column = math.floor((index - 1) / columns), (index - 1) % columns
			slot:SetSize(width, height)
			slot:SetPoint('TOPLEFT', row, 'TOPLEFT', row.offset + column * (width + PIP_GAP), -line * (height + PIP_GAP))
			slot:Show()
		end
	end
	row:SetHeight(rows * height + (rows - 1) * PIP_GAP)
end

-- Unlocked: show a sample of 3 filled points, so the row can be placed.
local function DummyPips(self)
	local row = self.PipRow
	if not row then
		return
	end
	if self.ClassPower then
		row.max = row.realMax or 5
		ApplyPips(row)
		LayoutPips(row)
		for index, pip in ipairs(self.ClassPower) do
			pip:SetMinMaxValues(0, 1)
			pip:SetValue(1)
			pip:SetStatusBarColor(1, 1, 1)
			pip:SetShown(index <= math.min(3, row.max))
		end
	end
	row:Show()
end

local PIP_INSET = 1.7 -- the fill (and the empty background) sit just inside the border

local function BuildPips(self, count, alwaysShown)
	local row = CreateFrame('Frame', nil, self)
	row:Hide()
	row.max = count
	row.owner = self

	local pips = {}
	row.slots = {}
	for index = 1, count do
		local slot = CreateFrame('Frame', nil, row)
		-- The dark box behind (always there, lit or not) and the border over everything.
		local box = Art.Frame(self, slot, 'special_frame_bg', slot, 'BACKGROUND', 0, 'frameBg')
		box.slice = { 7, 7 }
		box:Layout()
		-- (not made with StatusBar(): the bar texture setting must not replace anything)
		local bar = CreateFrame('StatusBar', nil, slot)
		bar:SetAllPoints()
		bar:SetStatusBarTexture([[Interface\Buttons\WHITE8X8]])
		bar:SetAlpha(0) -- invisible: oUF drives it, the fill below is what shows
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(1)
		local piece = ns.Atlas.frames.special
		-- The empty background (the class colour at 20 %, like the frames' bars) is always there; a
		-- lit point fills all of it.
		local empty = slot:CreateTexture(nil, 'BACKGROUND', nil, 1)
		local art = slot:CreateTexture(nil, 'ARTWORK')
		for _, texture in ipairs({ empty, art }) do
			texture:SetPoint('TOPLEFT', PIP_INSET, -PIP_INSET)
			texture:SetPoint('BOTTOMRIGHT', -PIP_INSET, PIP_INSET)
			texture:SetTexture(Media.Frames)
			texture:SetTexCoord(piece[1], piece[2], piece[3], piece[4])
		end
		slot.bar, slot.art = bar, art
		-- Both follow the class colour (also when Colours change).
		local paint = {
			Paint = function()
				local c = classColors[PLAYER_CLASS] or GREY
				art:SetVertexColor(c[1], c[2], c[3])
				empty:SetVertexColor(c[1] * ns.BAR_BACK, c[2] * ns.BAR_BACK, c[3] * ns.BAR_BACK)
			end,
		}
		self.FrameSlots = self.FrameSlots or {}
		self.FrameSlots[#self.FrameSlots + 1] = paint
		paint.Paint()
		local over = CreateFrame('Frame', nil, slot)
		over:SetAllPoints()
		over:SetFrameLevel(bar:GetFrameLevel() + 2)
		local edge = Art.Frame(self, over, 'special_frame', slot, 'OVERLAY', 0, 'frameBorder')
		edge.slice = { 7, 7 }
		edge:Layout()
		-- The fill follows the bar: shown with it, dimmer while it is only partly full (charging
		-- runes, partial shards).
		hooksecurefunc(bar, 'Show', function() art:Show() end)
		hooksecurefunc(bar, 'Hide', function() art:Hide() end)
		hooksecurefunc(bar, 'SetShown', function(_, shown) art:SetShown(shown and true or false) end)
		-- (a charging rune comes here every frame: the anchors and the alpha change only when the state
		-- changes - empty / charging / full - and each tick only sets the width and the crop)
		local state = 'full'
		hooksecurefunc(bar, 'SetValue', function(_, value)
			local low, high = bar:GetMinMaxValues()
			local fraction = high > low and (value - low) / (high - low) or 1
			-- empty: nothing but the background; charging (a rune): a dimmer fill that grows from the
			-- left; full: the whole piece, bright
			if fraction >= 1 then
				if state ~= 'full' then
					state = 'full'
					art:ClearAllPoints()
					art:SetPoint('TOPLEFT', PIP_INSET, -PIP_INSET)
					art:SetPoint('BOTTOMRIGHT', -PIP_INSET, PIP_INSET)
					art:SetTexCoord(piece[1], piece[2], piece[3], piece[4])
					art:SetAlpha(1)
				end
			elseif fraction <= 0 then
				if state ~= 'empty' then
					state = 'empty'
					art:SetAlpha(0)
				end
			else
				if state ~= 'charging' then
					state = 'charging'
					art:ClearAllPoints()
					art:SetPoint('TOPLEFT', PIP_INSET, -PIP_INSET)
					art:SetPoint('BOTTOMLEFT', PIP_INSET, PIP_INSET)
					art:SetAlpha(0.6)
				end
				art:SetWidth(math.max(0.01, (slot:GetWidth() - 2 * PIP_INSET) * fraction))
				art:SetTexCoord(piece[1], piece[1] + (piece[2] - piece[1]) * fraction, piece[3], piece[4])
			end
		end)
		if not alwaysShown then
			bar:Hide() -- oUF shows the pips that are lit
			art:Hide()
		end
		row.slots[index] = slot
		pips[index] = bar
	end
	ApplyPips(row)

	OnGeometry(self, function(db)
		row.width, row.pipHeight = db.width, db.comboHeight
		ApplyPips(row)
		LayoutPips(row)
	end)
	return row, pips
end

local function BuildClassPower(self)
	local row, pips
	if PLAYER_CLASS == 'DEATHKNIGHT' then
		row, pips = BuildPips(self, 6, true) -- (the runes are always there; they only charge)
		pips.colorSpec = false
		pips.PostUpdate = function(_, rune)
			rune:SetStatusBarColor(1, 1, 1)
			if row.resource ~= ComboResource() then -- another spec: blood, frost or unholy pieces
				ApplyPips(row)
			end
		end
		self.Runes = pips
		row:Show()
	else
		row, pips = BuildPips(self, 10)
		pips.PostUpdate = function(element, _, max, changed)
			row.realMax = max
			if ns.ConfigOn(self) then
				DummyPips(self)
				return
			end
			if not max then
				row:Hide()
				return
			end
			if changed or row.resource ~= ComboResource() then
				row.max = max
				ApplyPips(row)
				LayoutPips(row)
			end
			for index = 1, max do
				element[index]:SetStatusBarColor(1, 1, 1)
			end
			if not row:IsShown() then
				row:Show()
			end
		end
		self.ClassPower = pips
	end
	self.PipRow = row
	row.special = true -- (can be detached)
	AddRow(self, row)
end

-- A thin bar with its border. The StatusBar is only the opening inside the
-- border; ArtHolder is the full border-sized box around it.
local function SetStripHeight(bar, height)
	local hole = bar.hole
	bar:SetHeight(math.max(1, height - hole[3] - hole[4]))
	bar.boxHeight = height
end

local FLAT_STRIP = { special = 'special_frame', cast = 'cast_frame' }

local function BuildStripBar(self, slotName, heightKey, holeName)
	local hole = Hole[holeName or slotName]
	local bar = StatusBar(self, self)
	bar:Hide()
	bar.hole = hole
	bar.Back = Back(self, bar, Color.emptyPower)
	local art = CreateFrame('Frame', nil, bar)
	art:SetPoint('TOPLEFT', bar, 'TOPLEFT', -hole[1], hole[3])
	art:SetPoint('BOTTOMRIGHT', bar, 'BOTTOMRIGHT', hole[2], -hole[4])
	art:SetFrameLevel(bar:GetFrameLevel() + 2)
	local flat = slotName and FLAT_STRIP[slotName]
	if flat then
		-- The flat strip: a dark panel behind the fill (a texture of the bar itself, so it
		-- sits under the fill) and its light edge over the fill.
		Art.Frame(self, bar, flat .. '_bg', art, 'BACKGROUND', -1, 'frameBg')
		bar.EdgeArt = Art.Frame(self, art, flat, art, 'OVERLAY', 0, 'frameBorder')
	elseif slotName then
		Art.Slot(self, art, slotName, art)
	end
	bar.ArtHolder = art
	OnGeometry(self, function(db)
		SetStripHeight(bar, db[heightKey])
	end)
	return bar
end

-- Runs after oUF fills the main bar: when the bars are swapped, show mana instead.
local function PowerPostUpdate(element)
	if element.__owner and ns.IsDead(element.__owner) then
		return ns.PowerPost(element)
	end
	if ns.SwappedPower() then
		local c = Color.mana
		element:SetMinMaxValues(0, UnitPowerMax('player', ns.MANA))
		element:SetValue(UnitPower('player', ns.MANA))
		element:SetStatusBarColor(c[1], c[2], c[3])
	end
	ns.PaintPowerBack(element)
end

-- Special bar: the moved resource (Insanity, Maelstrom, Astral Power).
local function SpecialOverride(self, event, unit, powerType)
	if unit ~= 'player' then
		return
	end
	local index, token = ns.SpecialPower()
	if not index then
		return
	end
	-- Power events fire for every resource; ignore the ones this bar isn't showing.
	if powerType and powerType ~= token and event:sub(1, 5) == 'UNIT_' then
		return
	end

	local element = self.AdditionalPower
	element:SetMinMaxValues(0, UnitPowerMax('player', index))
	element:SetValue(UnitPower('player', index))

	local c = self.colors.power[token] or Color.mana
	local mult = ns.BAR_BACK
	element:SetStatusBarColor(c[1], c[2], c[3])
	element.Back:SetColorTexture(c[1] * mult, c[2] * mult, c[3] * mult)
end

-- Replaces oUF's rule for when the bar shows: only for the mockup's class/spec
-- combinations. Power events are only listened to while it is showing.
local function SpecialVisibility(self)
	local element = self.AdditionalPower
	local show = ns.SpecialPower() and true or false
	if show ~= element.active then
		element.active = show
		if show then
			self:RegisterEvent('UNIT_POWER_FREQUENT', SpecialOverride)
			self:RegisterEvent('UNIT_MAXPOWER', SpecialOverride)
			element:Show()
		else
			self:UnregisterEvent('UNIT_POWER_FREQUENT', SpecialOverride)
			self:UnregisterEvent('UNIT_MAXPOWER', SpecialOverride)
			element:Hide()
		end
	end
	if show then
		SpecialOverride(self, 'ForceUpdate', 'player')
	end
end

local function BuildSpecialBars(self)
	local Additional = BuildStripBar(self, 'special', 'specialHeight')
	Additional.Back.color = nil -- SpecialOverride colours it from the resource
	Additional.Override = SpecialOverride
	Additional.OverrideVisibility = SpecialVisibility
	self.AdditionalPower = Additional
	Additional.special = true -- (can be detached)
	AddRow(self, Additional)

	local text = Text(self, Additional.ArtHolder, 0, 'RIGHT', 'special')
	self:Tag(text, '[apak:special]')
	self.SpecialText, self.SpecialArea = text, Additional.ArtHolder
	ns.PlaceTexts(self)

	if PLAYER_CLASS == 'MONK' then
		local Stagger = BuildStripBar(self, 'special', 'specialHeight')
		self.Stagger = Stagger
		Stagger.special = true -- (can be detached)
		AddRow(self, Stagger)
	end
end

-- Boss encounter bar (e.g. Xavius Corruption). Always the fixed red art.
local function BuildBossBar(self)
	local bar = BuildStripBar(self, nil, 'bossHeight', 'bossbar')
	local fill, back = Color.boss, Color.bossBack
	bar:SetStatusBarColor(fill[1], fill[2], fill[3])
	bar.Back:SetColorTexture(back[1], back[2], back[3])
	bar.Back.color = back
	bar.isBoss = true
	Art.FixedSlot(bar.ArtHolder, 'special', 'bossbar', bar.ArtHolder)

	-- (its own font and size: `db.textFont.alt`, set on the Encounter Bar page)
	local text = Text(self, bar.ArtHolder, 0, 'RIGHT', 'alt')
	text:SetPoint('RIGHT', bar.ArtHolder, 'RIGHT', -7, 0)
	self:Tag(text, '[apak:alt]')
	self.AltText = text

	self.AlternativePower = bar
	AddRow(self, bar)
end

-- Cast bar states (Frames 22): the fill's colour says what is being cast, a grey double border
-- and a shield say it can't be interrupted.
local function CastPaint(element, state)
	local c = ns.CastColor[state] or ns.CastColor.normal
	element:SetStatusBarColor(c[1], c[2], c[3])
	element.state = state
	if element.Immune then
		element.Immune:SetShown(state == 'immune')
	end
end

-- What a cast is: a trade skill (green), an item or something not in the spellbook for me (yellow),
-- otherwise normal; "can't be interrupted" wins over those.
local function CastKind(element, unit, channel)
	if element.notInterruptible then
		return 'immune'
	end
	local _, _, _, _, _, _, tradeSkill, _, _, spellID
	if channel then
		_, _, _, _, _, _, tradeSkill, _, spellID = UnitChannelInfo(unit)
	else
		_, _, _, _, _, _, tradeSkill, _, _, spellID = UnitCastingInfo(unit)
	end
	if tradeSkill then
		return 'craft'
	end
	if unit == 'player' and spellID and IsPlayerSpell and not IsPlayerSpell(spellID) then
		return 'item'
	end
	return 'normal'
end

local function BuildCastbar(self, withShield)
	-- Boss cast bars have a plain rectangular border (the others the mockup's chamfered one).
	local rectangle = false -- (the boss cast bar used to be a plain rectangle; it is the rounded strip now)
	local Castbar = BuildStripBar(self, (not rectangle) and 'cast' or nil, 'castHeight', rectangle and 'castrect' or 'cast')
	self.CastBack = Castbar:CreateTexture(nil, 'BACKGROUND', nil, 1)
	self.CastBack:SetAllPoints()
	local back = ns.CastColor.back
	self.CastBack:SetColorTexture(back[1], back[2], back[3], back[4])

	local holder = Castbar.ArtHolder
	local baseHole = Castbar.hole
	-- Over the fill: the inner shadow, then the border; the grey double border replaces it for a
	-- spell that can't be interrupted.
	if rectangle then
		Art.Outline(self, holder, holder, 1) -- 1 px, in the frame's border colour
		Castbar.Immune = Art.Outline(self, holder, holder, 2, true)
		local grey = ns.CastColor.immune
		Castbar.Immune:SetColor(grey[1], grey[2], grey[3])
	else
		-- A spell that can't be interrupted turns the strip's edge the "cannot interrupt" grey.
		local edge = Castbar.EdgeArt
		Castbar.Immune = {
			SetShown = function(_, shown)
				edge.tint = shown and ns.CastColor.immune or nil
				edge:Paint()
			end,
			IsShown = function() return edge.tint ~= nil end,
			Hide = function(self) self:SetShown(false) end,
			Show = function(self) self:SetShown(true) end,
		}
	end
	Castbar.Immune:Hide()
	-- The spark: height follows the bar; its width grows with it, up to a third more.
	-- Stacking inside the holder (the strip's border is on it): border, then the spark over it, then the texts.
	local sparkFrame = CreateFrame('Frame', nil, holder)
	sparkFrame:SetAllPoints(holder)
	sparkFrame:SetFrameLevel(holder:GetFrameLevel() + 1)
	local textFrame = CreateFrame('Frame', nil, holder)
	textFrame:SetAllPoints(holder)
	textFrame:SetFrameLevel(holder:GetFrameLevel() + 2)
	local spark = sparkFrame:CreateTexture(nil, 'OVERLAY', nil, 2)
	Art.UsePiece(spark, 'frames', 'cast_spark')
	spark:SetBlendMode('ADD')
	Castbar.Spark = spark
	-- The lag at the end of the cast (Player, an option): the mockup's pink, over the fill.
	if self.apakKey == 'player' then
		local lag = Castbar:CreateTexture(nil, 'OVERLAY', nil, 1)
		local c = ns.CastColor.latency
		lag:SetColorTexture(c[1], c[2], c[3], c[4])
		lag:Hide()
		Castbar.LagTexture = lag
	end
	CastPaint(Castbar, 'normal')
	Castbar.PostCastStart = function(element, unit)
		CastPaint(Castbar, CastKind(element, unit))
	end
	Castbar.PostChannelStart = function(element, unit)
		CastPaint(Castbar, CastKind(element, unit, true))
	end
	Castbar.PostCastNotInterruptible = function(element)
		CastPaint(Castbar, 'immune')
	end
	Castbar.PostCastInterruptible = function(element, unit)
		CastPaint(Castbar, CastKind(element, unit))
	end
	Castbar.PostCastFailed = function()
		CastPaint(Castbar, 'interrupted')
	end
	Castbar.PostCastInterrupted = function()
		CastPaint(Castbar, 'interrupted')
	end

	local text = Text(self, textFrame, -2)
	text:SetPoint('RIGHT', holder, 'RIGHT', -42, 0)
	Castbar.Text = text

	local time = Text(self, textFrame, -2, 'RIGHT')
	time:SetPoint('RIGHT', holder, 'RIGHT', -6, 0)
	Castbar.Time = time

	-- The spell icon stands outside the bar, on the left or the right (settings: castIcon, castIconSide). It is
	-- always made and shown or hidden by the settings, so it can be switched on and off at once.
	local iconBox = CreateFrame('Frame', nil, holder)
	iconBox:SetPoint('LEFT', holder, 'LEFT')
	local icon = holder:CreateTexture(nil, 'ARTWORK')
	FitHole(icon, iconBox, Hole.casticon)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Castbar.Icon = icon

	-- The spell's name starts at the bar's left; when the shield shows (a spell that can't be
	-- interrupted) it is where the name would be, so the name moves right, past it.
	function Castbar.PlaceText()
		local left = (Castbar.Shield and Castbar.Shield:IsShown()) and (12 + (Castbar.shieldWidth or 28) / 2 + 3) or 6
		text:ClearAllPoints()
		text:SetPoint('LEFT', holder, 'LEFT', left, 0)
		text:SetPoint('RIGHT', holder, 'RIGHT', (self.db.castTime ~= false) and -42 or -6, 0) -- (room for the time, if shown)
	end

	OnGeometry(self, function(db)
		-- Spark: a 25 px bar has a 35 px spark; the width stops growing at a third more.
		local scale = db.castHeight / 27.5
		local piece = ns.Atlas.frames.cast_spark
		spark:SetSize(piece[5] * math.min(scale, 4 / 3), piece[6] * scale)
		-- The latency overlay is an option (off in the mockup); oUF positions it when it exists.
		if Castbar.LagTexture then
			Castbar.SafeZone = db.castLatency and Castbar.LagTexture or nil
			-- (oUF only sizes and places it when a cast starts; it never shows it. It was hidden when made, so it
			-- has to be shown here when the option is on, or the lag never appeared.)
			Castbar.LagTexture:SetShown(db.castLatency and true or false)
			local lag = ns.CastColor.latency -- (oUF paints a texture without a picture red when it enables the bar: ours again)
			Castbar.LagTexture:SetColorTexture(lag[1], lag[2], lag[3], lag[4])
		end
		-- The icon stands outside the bar, on its left (Cast bard, mockup) or right, as tall as the bar.
		local showIcon = db.castIcon and true or false
		local iconSize = db.castHeight
		iconBox:SetShown(showIcon)
		icon:SetShown(showIcon)
		iconBox:SetSize(iconSize, iconSize)
		Castbar.iconWidth = showIcon and (iconSize + 3) or 0
		Castbar.iconSide = db.castIconSide == 'RIGHT' and 'RIGHT' or 'LEFT'
		iconBox:ClearAllPoints()
		if Castbar.iconSide == 'RIGHT' then
			iconBox:SetPoint('LEFT', holder, 'RIGHT', 3, 0)
		else
			iconBox:SetPoint('RIGHT', holder, 'LEFT', -3, 0)
		end
		-- The spell's name and the time left: each can be switched off.
		text:SetShown(db.castName ~= false)
		time:SetShown(db.castTime ~= false)
		-- The shield (a spell that can't be interrupted) is a little taller than the bar.
		if Castbar.Shield then
			local piece = ns.Atlas.indicators.cast_shield
			Art.Fixed(Castbar.Shield, 'indicators', 'cast_shield', db.castHeight * 1.3 * 0.75 / (piece[6] - 2 * ns.Atlas.margin)) -- (a quarter smaller than the first drawing)
			Castbar.shieldWidth = Castbar.Shield.artW * Art.BODY.cast_shield -- (the glow does not count)
		end
		Castbar.PlaceText()

		-- Attached: under the frame, following its width and scale. Free: its own place on the
		-- screen (movable when unlocked), scale and width.
		-- (only Player, Target and Focus can have it free; Pet, ToT and Boss follow their frame)
		local free = not db.castAttach and (self.apakKey == 'player' or self.apakKey == 'target' or self.apakKey == 'focus')
		if free ~= Castbar.detached then
			Castbar.detached = free
			Castbar:SetParent(free and UIParent or self)
		end
		if free then
			local scale = db.castScale or 1
			Castbar:SetScale(scale)
			local hole = Castbar.hole
			Castbar:SetWidth(math.max(20, (db.castWidth or 250) - hole[1] - hole[2]))
			local point = db.castPoint or { 'CENTER', 'UIParent', 'CENTER', 0, -300 }
			Castbar:ClearAllPoints()
			Castbar:SetPoint(point[1], UIParent, point[3], point[4] / scale, point[5] / scale)
		else
			Castbar:SetScale(1)
		end
	end)
	-- A free cast bar goes with its frame when that hides (no target, no pet...).
	self:HookScript('OnHide', function()
		if Castbar.detached and not ns.GroupConfig('bars') then
			Castbar:Hide()
		end
	end)

	if withShield then
		local shield = holder:CreateTexture(nil, 'OVERLAY', nil, 2)
		Art.Fixed(shield, 'indicators', 'cast_shield')
		shield:SetPoint('CENTER', holder, 'LEFT', 12, 0)
		Castbar.Shield = shield
		-- (oUF shows and hides the shield: the name follows)
		hooksecurefunc(shield, 'Show', function() Castbar.PlaceText() end)
		hooksecurefunc(shield, 'Hide', function() Castbar.PlaceText() end)
		hooksecurefunc(shield, 'SetShown', function() Castbar.PlaceText() end)
	end

	self.Castbar = Castbar
	AddRow(self, Castbar, true)
end

-- Auras ---------------------------------------------------------------------

-- Debuffs: border by type (magic, curse, disease, poison; black with no type).
-- Buffs: one colour. Both read the live colours, so Colours changes show at once.
local function BorderColor(element, debuffType)
	if element.isDebuffs then
		return Color.debuffType[debuffType] or Color.debuffType.none
	end
	return element.borderColor
end

-- The stack count on an aura icon: 60 % of the icon's size, between 8 and 12 px (it was always 12: too big on small icons).
local function CountSize(element)
	return math.max(8, math.min(12, (element.size or 20) * 0.6))
end

-- The time left on an aura icon: our own text instead of the game's cooldown numbers (their size is the game's choice and can
-- be as big as the icon). Rule (user's): never more than 30 % of the icon's height, and never a font bigger than 24.
-- One shared ticker (10 times a second, only while some icon counts down) writes all the texts.
-- (A font size is the height of its line, not of the digits: a digit is about 0.7 of it. "30 % of the icon" is the height of
-- the digits, so the size is 0.3 / 0.7 = 0.43 of the icon; the first try used 0.3 of it for the size and the digits came out at 21 %.)
local TIME_FRACTION, TIME_MAX = 0.43, 24
local function TimeSize(element)
	return math.max(2, math.min(TIME_MAX, (element.size or 20) * TIME_FRACTION))
end

-- Whole numbers only: seconds, then minutes, then hours.
local function TimeText(left)
	if left >= 3600 then
		return format('%dh', math.ceil(left / 3600))
	elseif left >= 60 then
		return format('%dm', math.ceil(left / 60))
	end
	return format('%d', math.ceil(left))
end

local timers, tick = {}, 0 -- [icon] = when its aura ends
local timeTicker = CreateFrame('Frame')
timeTicker:Hide()
timeTicker:SetScript('OnUpdate', function(self, elapsed)
	tick = tick + elapsed
	if tick < 0.1 then
		return
	end
	tick = 0
	local now, any = GetTime(), false
	for button, expiration in pairs(timers) do
		local left = expiration - now
		if left <= 0 or not button:IsShown() then
			timers[button] = nil
			button.apakTime:SetText('')
		else
			any = true
			button.apakTime:SetText(TimeText(left))
		end
	end
	if not any then
		self:Hide()
	end
end)

local AURA_BORDER = 0.5 -- the coloured edge round an aura icon, in px (it was 1)

local function PostCreateIcon(element, button)
	local cd = button.cd
	if cd then
		if cd.SetHideCountdownNumbers then
			cd:SetHideCountdownNumbers(true) -- (the game's numbers are replaced by ours)
		end
		button.apakTime = cd:CreateFontString(nil, 'OVERLAY')
		button.apakTime:SetPoint('CENTER', button, 'CENTER', 0, 0)
		button.apakTime:SetFont((FontOf(element.__owner)), TimeSize(element), 'OUTLINE')
		button.apakTimeSize = TimeSize(element)
	end
	local c = element.borderColor
	-- Four thin edges, 1 px INSIDE the icon's edge, over its picture (a border outside the icon is covered by the next icon when
	-- the icons touch). Not a solid square behind it: the first time an icon is shown the game may still be loading its picture,
	-- and a solid square would flash (the whole icon in the border colour) for a moment.
	local edges = {}
	local function Edge(p1, x1, y1, p2, x2, y2, width, height)
		local edge = button:CreateTexture(nil, 'OVERLAY', nil, -8) -- (over the picture, under the count and the time)
		edge:SetPoint(p1, x1, y1)
		edge:SetPoint(p2, x2, y2)
		if width then
			edge:SetWidth(width)
		end
		if height then
			edge:SetHeight(height)
		end
		edge:SetColorTexture(c[1], c[2], c[3])
		edges[#edges + 1] = edge
	end
	-- (Unit Frames 03: half the old thickness, 0.5 px)
	local T = AURA_BORDER
	Edge('TOPLEFT', 0, 0, 'TOPRIGHT', 0, 0, nil, T)
	Edge('BOTTOMLEFT', 0, 0, 'BOTTOMRIGHT', 0, 0, nil, T)
	Edge('TOPLEFT', 0, -T, 'BOTTOMLEFT', 0, T, T)
	Edge('TOPRIGHT', 0, -T, 'BOTTOMRIGHT', 0, T, T)
	button.apakBorder = {
		edges = edges,
		SetColorTexture = function(_, r, g, b)
			for _, edge in ipairs(edges) do
				edge:SetColorTexture(r, g, b)
			end
		end,
	}
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	button.count:SetFont((FontOf(element.__owner)), 12, 'OUTLINE')
end

local function PostUpdateIcon(element, unit, button, index, position, duration, expiration, debuffType)
	local c = BorderColor(element, debuffType)
	button.apakBorder:SetColorTexture(c[1], c[2], c[3])
	local size = CountSize(element)
	if button.apakCountSize ~= size then
		button.apakCountSize = size
		button.count:SetFont((FontOf(element.__owner)), size, 'OUTLINE')
	end
	local text = button.apakTime
	if text then
		local timeSize = TimeSize(element)
		if button.apakTimeSize ~= timeSize then
			button.apakTimeSize = timeSize
			text:SetFont((FontOf(element.__owner)), timeSize, 'OUTLINE')
		end
		if duration and duration > 0 and expiration and expiration > 0 then
			timers[button] = expiration
			text:SetText(TimeText(math.max(0, expiration - GetTime())))
			timeTicker:Show()
		else
			timers[button] = nil
			text:SetText('')
		end
	end
end

-- Filters, read live from the frame's settings (no /reload needed).
-- "Mine" includes my pet and vehicle, like the default UI.
local MINE = { player = true, pet = true, vehicle = true }

-- Aura Filters (Filters.lua) are asked first: blacklists hide, a frame with a whitelist hides what is not on it,
-- "without duration" hides. What is left goes through the frame's own filter (My buffs, Only my debuffs...).
local function DebuffFilter(element, unit, button, name, _, _, _, _, duration, _, _, _, _, spellID)
	if not name then
		return false
	end
	if ns.AuraVerdict(element:GetParent(), spellID, duration, true) == false then
		return false
	end
	-- (whitelisted or not decided: the frame's own caster filter)
	return not element:GetParent().db.onlyMyDebuffs or MINE[button.caster] or false
end

local function BuffFilter(element, unit, button, name, _, _, _, _, duration, _, _, _, _, spellID)
	if not name then
		return false
	end
	if ns.AuraVerdict(element:GetParent(), spellID, duration, false) == false then
		return false
	end
	-- (whitelisted or not decided: the frame's own caster filter, "My buffs")
	local db = element:GetParent().db
	if not (db.buffsOwn or db.buffsMine) then
		return true
	end
	local caster = button.caster
	if db.buffsMine and MINE[caster] then
		return true
	end
	return db.buffsOwn and caster ~= nil and UnitIsUnit(caster, unit) or false
end

-- Size, count and position are set by AuraGeometry from the frame's settings.
local function BuildAuras(self, key, color, anchor, growX, growY)
	local element = CreateFrame('Frame', nil, self)
	element.CustomFilter = key == 'Debuffs' and DebuffFilter or BuffFilter
	element.initialAnchor = anchor
	element['growth-x'] = growX
	element['growth-y'] = growY
	element.borderColor = color
	element.isDebuffs = key == 'Debuffs'
	element.PostCreateIcon = PostCreateIcon
	element.PostUpdateIcon = PostUpdateIcon
	self[key] = element
	return element
end

-- Placeholder squares where buffs/debuffs will appear (unlocked frames only),
-- laid out on the same grid as the real icons.
local SAMPLE_ICON = [[Interface\Icons\INV_Misc_QuestionMark]]
-- Debuff samples go through every type, so their border colours can be checked.
local SAMPLE_TYPES = { 'Magic', 'Curse', 'Disease', 'Poison', 'none' }
local function SampleAuras(element, show)
	if not element then
		return
	end
	local samples = element.samples or {}
	element.samples = samples
	local count = show and element.num or 0
	if show then
		local size, spacing = element.size, element.spacing
		local perRow = math.max(1, math.floor(element:GetWidth() / (size + spacing) + 0.5))
		local anchor = element.initialAnchor
		local up = element['growth-y'] == 'UP'
		local left = element['growth-x'] == 'LEFT'
		for index = 1, count do
			local sample = samples[index]
			if not sample then
				sample = { border = element:CreateTexture(nil, 'OVERLAY'), icon = element:CreateTexture(nil, 'OVERLAY', nil, 1) }
				sample.icon:SetTexture(SAMPLE_ICON)
				sample.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				sample.icon:SetPoint('CENTER', sample.border)
				samples[index] = sample
			end
			local c = BorderColor(element, SAMPLE_TYPES[(index - 1) % #SAMPLE_TYPES + 1])
			sample.border:SetColorTexture(c[1], c[2], c[3])
			local column, line = (index - 1) % perRow, math.floor((index - 1) / perRow)
			local x, y = column * (size + spacing) * (left and -1 or 1), line * (size + spacing) * (up and 1 or -1)
			-- As the real icons: the border is the outer pixel of the icon itself (inside its edge), so the icons beside it never
			-- cover it.
			sample.border:SetSize(size, size)
			sample.border:ClearAllPoints()
			sample.border:SetPoint(anchor, element, anchor, x, y)
			sample.icon:SetSize(math.max(1, size - 2 * AURA_BORDER), math.max(1, size - 2 * AURA_BORDER))
		end
	end
	for index, sample in ipairs(samples) do
		sample.border:SetShown(index <= count)
		sample.icon:SetShown(index <= count)
	end
end

-- Splits a length into `per` icons with `spacing` between them, so icons plus
-- padding always add up to exactly `total`. If the padding would squeeze the
-- icons below MIN_AURA, the padding shrinks instead (the total never grows).
local MIN_AURA = 8
local function FitAuras(total, per, spacing)
	if per > 1 then
		spacing = math.max(0, math.min(spacing, (total - per * MIN_AURA) / (per - 1)))
	end
	return (total - spacing * (per - 1)) / per, spacing
end

-- N icons per column, M columns, filling the frame's height.
local function AuraColumns(element, height, per, columns, spacing, maxSize)
	local size
	size, spacing = FitAuras(height, per, spacing)
	if maxSize and maxSize > 0 and size > maxSize then
		size = maxSize -- a limit the user set (0: the frame's height decides)
	end
	element.size, element.spacing, element.num = size, spacing, per * columns
	element:SetSize(columns * (size + spacing), per * (size + spacing))
	element:ClearAllPoints()
end

-- Auras (Frames 22, Unit Frames 4): each group (buffs, debuffs) has its own place and growth.
-- Place: on a side of the frame (top / bottom / left / right), or on a side of the other group
-- ("relative position rule": if that group has no icons right now, it takes the frame's side
-- itself). Growth: icons fill left to right or right to left; lines stack up or down.
-- Sizes: debuffs fill the frame's width (N per line, M lines; the whole frame for Pet/ToT),
-- buffs fill its height (N per column, M columns). Boss frames fill the height with both.

-- How many icons an aura group shows now, and the size they use of their box.
local function AuraUsed(element)
	local count = 0
	if ns.ConfigOn(element.__owner or (element.GetParent and element:GetParent())) then
		count = element.num or 0
	else
		for index = 1, element.createdIcons or 0 do
			if element[index] and element[index]:IsShown() then
				count = count + 1
			end
		end
	end
	local step = (element.size or 0) + (element.spacing or 0)
	local perRow = step > 0 and math.max(1, math.floor(element:GetWidth() / step + 0.5)) or 1
	return count, math.min(count, perRow) * step, math.ceil(count / perRow) * step
end

ns.AuraUsed = AuraUsed -- (the group cells place their auras the same way: Raid.lua)
local AURA_SIDES = { TOP = true, BOTTOM = true, LEFT = true, RIGHT = true }

--- Puts one aura group (`which` = 'Buffs' or 'Debuffs') where its settings say.
local function PlaceAuraGroup(self, which, other, otherUsed)
	local db, element = self.db, self[which]
	if not element then
		return
	end
	local prefix = which == 'Buffs' and 'buff' or 'debuff'
	local gx = db[prefix .. 'GrowX'] == 'LEFT' and 'LEFT' or 'RIGHT'
	local gy = db[prefix .. 'GrowY'] == 'UP' and 'UP' or 'DOWN'
	local side = AURA_SIDES[db[prefix .. 'Side']] and db[prefix .. 'Side'] or 'TOP'
	local gap = db[prefix .. 'Gap'] or 0
	local horizontal = gx == 'RIGHT' and 'LEFT' or 'RIGHT' -- the corner the icons start from
	local vertical = gy == 'UP' and 'BOTTOM' or 'TOP'
	element['growth-x'], element['growth-y'] = gx, gy
	element.initialAnchor = vertical .. horizontal

	-- The box's own corner, and the corner of what it is placed against.
	local point, relPoint, x, y
	if side == 'TOP' then
		point, relPoint, x, y = 'BOTTOM' .. horizontal, 'TOP' .. horizontal, 0, gap
	elseif side == 'BOTTOM' then
		point, relPoint, x, y = 'TOP' .. horizontal, 'BOTTOM' .. horizontal, 0, -gap
	elseif side == 'LEFT' then
		point, relPoint, x, y = vertical .. 'RIGHT', vertical .. 'LEFT', -gap, 0
	else
		point, relPoint, x, y = vertical .. 'LEFT', vertical .. 'RIGHT', gap, 0
	end

	local relative = self
	if other and otherUsed and otherUsed.count > 0 then
		-- On the other group: the space its icons leave unused in its box is closed up.
		relative = other
		local unusedW = math.max(0, other:GetWidth() - otherUsed.width)
		local unusedH = math.max(0, other:GetHeight() - otherUsed.height)
		if side == 'RIGHT' and other['growth-x'] == 'RIGHT' then
			x = x - unusedW
		elseif side == 'LEFT' and other['growth-x'] == 'LEFT' then
			x = x + unusedW
		elseif side == 'TOP' and other['growth-y'] == 'UP' then
			y = y - unusedH
		elseif side == 'BOTTOM' and other['growth-y'] == 'DOWN' then
			y = y + unusedH
		end
	elseif side == 'TOP' and self.BarBox and not self.isSmall then
		relative = self.BarBox -- above the bar (not above the portrait)
	elseif side == 'BOTTOM' then
		-- Under the frame, and under the rows (cast bar...) that hang from the bar.
		local top = self.noPortrait and 0 or Size.barTop * db.height / Size.barHeight
		local below = (self.rowsBottom or 0) + top - FrameHeight(db)
		if below > 0 then
			y = y - below
		end
	end
	-- The group's own empty space: the box is as big as its full setting (e.g. 2 lines), but the icons
	-- start from the box's far corner. Close the empty part up on the side that touches the frame (or
	-- the other group), so a single icon sits right against it, with no gap of unused lines.
	local count, usedW, usedH = AuraUsed(element)
	if count > 0 then
		local freeW = math.max(0, element:GetWidth() - usedW)
		local freeH = math.max(0, element:GetHeight() - usedH)
		if side == 'TOP' and gy == 'DOWN' then
			y = y - freeH
		elseif side == 'BOTTOM' and gy == 'UP' then
			y = y + freeH
		elseif side == 'LEFT' and gx == 'RIGHT' then
			x = x + freeW
		elseif side == 'RIGHT' and gx == 'LEFT' then
			x = x - freeW
		end
	end
	element:ClearAllPoints()
	element:SetPoint(point, relative, relPoint, x, y)
end

--- Places both groups (after a size change, and whenever icons come or go).
function ns.PlaceAuras(self)
	local db, buffs, debuffs = self.db, self.Buffs, self.Debuffs
	if not (buffs or debuffs) then
		return
	end
	-- A group anchored on the other one needs that one's place first (two groups anchored on
	-- each other: the debuffs keep to the frame).
	local buffsOnDebuffs = debuffs and buffs and db.buffAnchor == 'debuffs'
	local debuffsOnBuffs = debuffs and buffs and db.debuffAnchor == 'buffs' and not buffsOnDebuffs
	local function Used(element)
		local count, width, height = AuraUsed(element)
		return { count = element:IsShown() and count or 0, width = width, height = height }
	end
	if buffsOnDebuffs then
		PlaceAuraGroup(self, 'Debuffs')
		PlaceAuraGroup(self, 'Buffs', debuffs, Used(debuffs))
	else
		PlaceAuraGroup(self, 'Buffs')
		PlaceAuraGroup(self, 'Debuffs', debuffsOnBuffs and buffs or nil, debuffsOnBuffs and Used(buffs) or nil)
	end
end

-- Size and count of one group's box: beside the frame (left / right) it fills the frame's
-- height (N per column, M columns); above or below it fills a width (N per line, M lines).
local function AuraBox(self, element, prefix)
	local db = self.db
	local side = db[prefix .. 'Side']
	if side == 'LEFT' or side == 'RIGHT' then
		AuraColumns(element, FrameHeight(db), db[prefix .. 'sPerColumn'], db[prefix .. 'Columns'], db[prefix .. 'Spacing'],
			db[prefix .. 'MaxSize'])
	else
		local per, lines = db[prefix .. 'sPerLine'], db[prefix .. 'Lines']
		local width = self.isSmall and FrameWidth(db) or db.width
		local size, spacing = FitAuras(width, per, db[prefix .. 'Spacing'])
		local maxSize = db[prefix .. 'MaxSize']
		if maxSize and maxSize > 0 and size > maxSize then
			size = maxSize
		end
		element.size, element.spacing, element.num = size, spacing, per * lines
		element:SetSize(per * (size + spacing), lines * (size + spacing))
	end
end

local function AuraGeometry(self)
	if self.Debuffs then
		AuraBox(self, self.Debuffs, 'debuff')
	end
	if self.Buffs then
		AuraBox(self, self.Buffs, 'buff')
	end
	ns.PlaceAuras(self)
	ns.ReplaceAuras(self)
end

--- After a size change: oUF only sizes and places icons when it makes them, so
-- resize the ones it already made and have it place them all again.
function ns.ReplaceAuras(self)
	for _, element in ipairs({ self.Debuffs or false, self.Buffs or false }) do
		if element then
			for index = 1, element.createdIcons or 0 do
				if element[index] then
					element[index]:SetSize(element.size, element.size)
				end
			end
			element.anchoredIcons = 0
			if element.ForceUpdate and self.unit and UnitExists(self.unit) then
				element:ForceUpdate()
			end
			if element.samples then
				SampleAuras(element, ns.ConfigOn(self))
			end
		end
	end
end

-- Indicators ----------------------------------------------------------------

local function Fixed(parent, name, point, relative, relPoint, x, y)
	local texture = parent:CreateTexture(nil, 'OVERLAY')
	Art.Fixed(texture, 'indicators', name)
	texture:SetPoint(point, relative, relPoint, x, y)
	return texture
end

local function Standard(parent, size, point, relative, relPoint, x, y)
	local texture = parent:CreateTexture(nil, 'OVERLAY')
	texture:SetSize(size, size)
	texture:SetPoint(point, relative, relPoint, x, y)
	return texture
end

-- Badges (Unit Frames 02): one row at the right end of the header, in this order from the left:
-- in combat, leader / assist, master looter, faction or role, group role, rank (elite, rare), skull. They
-- close up when some are missing, and the name stops where the row starts.
local STACK = { 'CombatBadge', 'LeaderIndicator', 'AssistantIndicator', 'MasterLooterIndicator', 'BadgeSlot', 'GroupRoleIndicator',
	'RankBadge', 'SkullBadge' }
local BADGE_GAP = 2

local BADGE = 20 -- the faction / role badge's frame: the disc is 20 mockup px (the examples)

--- Sets a badge to `factor` times its full size (a picture made by Art.Fixed; the faction / role badge is a frame
-- with pictures in it).
function ns.ScaleBadge(icon, factor)
	local function Texture(texture)
		if texture and texture.fullW then
			texture:SetSize(texture.fullW * factor, texture.fullH * factor)
			texture.artW, texture.artH = texture.artW0 * factor, texture.artH0 * factor
		end
	end
	if icon.disc then -- the faction / role badge
		icon:SetSize(BADGE * factor, BADGE * factor)
		icon.artW, icon.artH = BADGE * factor, BADGE * factor
		Texture(icon.disc)
		Texture(icon.icon)
		Texture(icon.vignette)
	else
		Texture(icon)
	end
end

local function PackBadges(self)
	if self.PackIcons then -- raid cells stack them in their own way (Raid.lua)
		return self:PackIcons()
	end
	local box = self.BarBox
	if not (box and self.db) then
		return
	end
	local scale = self.db.height / Size.barHeight
	local headerHeight = self.noPortrait and Size.npHeader or Size.panelHeader
	local x = -math.max(3 * scale, 3) -- (never closer than 3 px to the right edge, however low the frame)
	-- Fail-safe: the header gets lower with the frame's height but the badges are fixed pictures, so on a low
	-- frame they would run over the name and the bars. They shrink with the height (never bigger than the
	-- mockup's), and also so that the whole row takes at most 60 % of the bar's width (the name needs room).
	local factor = scale >= 0.97 and 1 or scale -- (the mockup's height 89.1: untouched)
	local row, shown = 0, 0
	for _, key in ipairs(STACK) do
		local icon = self[key]
		if icon and icon:IsShown() then
			row = row + (icon.artW0 or icon.artW or icon:GetWidth())
			shown = shown + 1
		end
	end
	if shown > 0 then
		row = row + BADGE_GAP * scale * (shown - 1)
		local room = box:GetWidth() or 0
		if room > 0 and row * factor > room * 0.6 then
			factor = room * 0.6 / row
		end
		factor = math.max(factor, 0.3) -- (never gone altogether)
	end
	-- placed from the right end, so the first of the list ends up leftmost
	for index = #STACK, 1, -1 do
		local icon = self[STACK[index]]
		if icon and icon:IsShown() then
			ns.ScaleBadge(icon, factor)
			local width = icon.artW or icon:GetWidth()
			local margin = math.max(0, (icon:GetWidth() - width) / 2) -- (old art has an empty margin)
			-- Hung from the top: the badge's top edge stays where it is at full size (the gap to the top does not
			-- grow when the badge shrinks); it shrinks downwards.
			local centre = self.textCenterY or headerHeight / 2
			local full = icon.fullH or (icon.disc and BADGE) or icon:GetHeight()
			local top = math.max(0, centre - full / 2)
			icon:ClearAllPoints()
			icon:SetPoint('RIGHT', box, 'TOPRIGHT', x + margin, -(top + icon:GetHeight() / 2))
			x = x - width - BADGE_GAP * factor
		end
	end
	-- the name ends where the row begins
	self.badgeLimit = math.min(x, -6)
	local name = self.NameText
	if name and name.SetPoint and self.levelInName then
		ns.PlaceName(self, name, box, self.badgeLimit)
	end
end

-- The faction / role badge (Player, Target, Focus): a ring in the border colour with a
-- disc and an icon inside. Role (tank, healer, damage) in a dungeon or raid; outside
-- one, the faction (Horde / Alliance) while PvP flagged, and the role when not.
local ROLE_PIECE = { TANK = 'tank', HEALER = 'healer', DAMAGER = 'dps' }
local BADGE_SCALE = 0.855 -- (the old 22 px disc, shrunk so the new art comes out at 20 px)

local function BuildBadgeSlot(self)
	local slot = CreateFrame('Frame', nil, self.TextFrame)
	slot:SetSize(BADGE, BADGE)
	slot:Hide()
	slot.artW, slot.artH, slot.artScale = BADGE, BADGE, 0 -- the frame is the art: no margin
	slot.disc = slot:CreateTexture(nil, 'ARTWORK')
	slot.disc:SetPoint('CENTER')
	slot.icon = slot:CreateTexture(nil, 'ARTWORK', nil, 1)
	slot.icon:SetPoint('CENTER')
	-- The faction disc's shading (the mockup's "vignette"), under the ring.
	slot.vignette = slot:CreateTexture(nil, 'OVERLAY', nil, -1)
	Art.Fixed(slot.vignette, 'special', 'slot_vignette', BADGE / 20)
	slot.vignette:SetPoint('CENTER')
	-- The ring round the badge: the portrait's round ring, scaled down (the colour sheets are gone).
	slot.ring = Art.Ring(self, slot, 'portrait_circle', slot, 'portraitBorder')
	slot.ring:Fit(BADGE)
	slot.ring:Hide() -- (the new faction and role badges are finished discs: no ring)
	self.BadgeSlot = slot
end

function ns.UpdateBadgeSlot(self)
	local slot = self.BadgeSlot
	if not slot then
		return
	end
	local role, faction
	if ns.ConfigOn(self) then
		role = self.sample and self.sample.role or 'DAMAGER'
	else
		local unit = self.unit
		if unit and UnitExists(unit) then
			local assigned = ns.UnitRole(unit)
			if assigned then
				role = assigned
			end
			if UnitIsPVP(unit) then
				local group = UnitFactionGroup(unit)
				if group == 'Horde' or group == 'Alliance' then
					faction = group
				end
			end
		end
	end
	if role and ROLE_PIECE[role] and (not faction or IsInInstance()) then
		Art.Fixed(slot.disc, 'indicators', 'disc_' .. ROLE_PIECE[role], BADGE_SCALE)
		slot.icon:Hide() -- (the new role badge is the whole icon: disc and symbol together)
		slot.isRole = true
		slot.vignette:Hide()
		slot:Show()
	elseif faction then
		Art.Fixed(slot.disc, 'indicators', faction == 'Horde' and 'horde' or 'alliance', BADGE_SCALE)
		slot.icon:Hide()
		slot.vignette:Hide() -- (the new faction badge has its own shading)
		slot.isRole = false
		slot:Show()
	else
		slot:Hide()
	end
	PackBadges(self)
end

-- A badge of the column: oUF calls this after showing/hiding it, so the rest close up.
local function Stacked(self, texture)
	texture.PostUpdate = function()
		PackBadges(self)
	end
end

-- Indicator positions with and without a portrait. Each spot is
-- { point, 'portrait' or 'bar', relativePoint, x, y }; rowKey (the quest shield)
-- instead of a no-portrait spot puts the icon in the column.
local function Spot(self, texture, withPortrait, without, rowKey)
	self.Spots[#self.Spots + 1] = { texture, withPortrait, without or withPortrait, rowKey }
	if rowKey then
		Stacked(self, texture)
	end
end

local function PlaceSpots(self)
	for _, spot in ipairs(self.Spots) do
		if not (self.noPortrait and spot[4]) then
			local p = self.noPortrait and spot[3] or spot[2]
			spot[1]:ClearAllPoints()
			local x, y = p[4], p[5]
			if spot[1] == self.RaidTargetIndicator then
				-- The raid marker: its size and its place can be set (Widgets: Marker size).
				local scale = self.db.markerScale or 1
				spot[1]:SetSize((self.markBase or 22) * scale, (self.markBase or 22) * scale)
				x, y = x + (self.db.markerX or 0), y + (self.db.markerY or 0)
			end
			spot[1]:SetPoint(p[1], p[2] == 'bar' and self.BarBox or self.PortraitBox, p[3], x, y)
		end
	end
	PackBadges(self)
end

-- Group role (party): our art at the mockup's size; the width changes per role.
local ROLE_ART = { TANK = 'tank', HEALER = 'healer', DAMAGER = 'damager' }

local function ShowRole(self, role)
	local icon = self.GroupRoleIndicator
	local name = ROLE_ART[role]
	if name then
		Art.Fixed(icon, 'indicators', name, self.roleScale or ns.RoleScale) -- raid cells: smaller
		icon:Show()
	else
		icon:Hide()
	end
	PackBadges(self)
end

local function RoleOverride(self)
	if self.GroupRoleIndicator and not ns.ConfigOn(self) then -- unlocked: the sample role stays
		ShowRole(self, ns.UnitRole(self.unit))
	end
end

local function BuildIndicators(self, box, key)
	local top = self.TextFrame
	self.Spots = self.Spots or {}

	-- The column of badges (see PackBadges): leader / assist, looter, role. (Boss frames have none.)
	if key ~= 'boss' then
		self.LeaderIndicator = Fixed(top, 'leader', 'TOP', box, 'TOP', 0, 0)
		Stacked(self, self.LeaderIndicator)
		self.AssistantIndicator = Fixed(top, 'assist', 'TOP', box, 'TOP', 0, 0)
		Stacked(self, self.AssistantIndicator)
		self.MasterLooterIndicator = Fixed(top, 'looter', 'TOP', box, 'TOP', 0, 0)
		Stacked(self, self.MasterLooterIndicator)
	end

	if key == 'party' then
		-- The role icon is last in the column (the mockup's role slot comes later).
		local role = top:CreateTexture(nil, 'OVERLAY')
		role.Override = RoleOverride
		role:Hide()
		self.GroupRoleIndicator = role
	end

	if key == 'player' or key == 'target' or key == 'focus' then
		BuildBadgeSlot(self)
	end

	-- Not in the mockup: placed here for review, standard game icons.
	-- Without a portrait they take the same places on the bar.
	local function Review(texture, point, relPoint, x, y, onBar)
		-- onBar: always inside the bars' frame, portrait or not
		Spot(self, texture, { point, onBar and 'bar' or 'portrait', relPoint, x, y }, { point, 'bar', relPoint, x, y })
		return texture
	end
	-- The raid marker at the top middle of the frame, ready check and resurrect in its middle
	-- (inside the bars, even with a portrait).
	-- (twice the standard size on Player, Target and Focus; its middle on the border's top edge)
	local markSize = (key == 'player' or key == 'target' or key == 'focus') and 44 or 22
	self.RaidTargetIndicator = Review(Standard(top, markSize, 'CENTER', box, 'TOP', 0, 0), 'CENTER', 'TOP', 0, 0, true)
	self.markBase = markSize
	if key == 'party' then -- (the other frames show the faction in the badge slot)
		self.PvPIndicator = Review(Standard(top, 30, 'CENTER', box, 'BOTTOMLEFT', 6, 6), 'CENTER', 'BOTTOMLEFT', 6, 6)
	end
	if key ~= 'boss' then -- (a boss frame keeps only the raid marker and the aggro border)
		self.PhaseIndicator = Review(Standard(top, 24, 'CENTER', box, 'CENTER', 0, 0), 'CENTER', 'CENTER', 0, 0)
		self.ReadyCheckIndicator = Review(Standard(top, 32, 'CENTER', box, 'CENTER', 0, 0), 'CENTER', 'CENTER', 0, 0, true)
		self.ResurrectIndicator = Review(Standard(top, 32, 'CENTER', box, 'CENTER', 0, 0), 'CENTER', 'CENTER', 0, 0, true)
	end

	-- Aggro: the red border (oUF's threat element, shown by Overlays with the
	-- red portrait ring and the combat badge).
	local aggro = self.Over.aggroBorder
	aggro.PostUpdate = function(element, _, status)
		self.hasAggro = ns.ConfigOn(self) or (status and status >= 2) or false
		Art.Recolor(self) -- (oUF tinted the border with the threat colour: back to ours)
		ns.Overlays(self)
	end
	-- Target/focus: their threat on me. Party: whether they have aggro on anything.
	if key ~= 'player' and key ~= 'party' then
		aggro.feedbackUnit = 'player'
	end
	self.ThreatIndicator = aggro
end

-- Frame state: border colour, rank badge, combat / aggro / rested / vehicle --------

-- Classification badge on the header (NPCs only): rare, elite, rare elite, boss.
local RANK_BADGE = { rare = 'rare', elite = 'elite', rareelite = 'rareelite', worldboss = 'boss' }

local function ShowSkull(self, shown)
	local skull = self.SkullBadge
	if shown then
		Art.Fixed(skull, 'indicators', self.noPortrait and 'boss' or 'skull')
		skull:Show()
	else
		skull:Hide()
	end
end

local function ShowRank(self, piece)
	local badge = self.RankBadge
	if piece then
		Art.Fixed(badge, 'indicators', piece)
		badge:Show()
	else
		badge:Hide()
	end
	-- At the header's end (on the border's end with a portrait, inside it without),
	-- or just left of the skull when there is one.
	badge:ClearAllPoints()
	if self.skullShown then
		badge:SetPoint('RIGHT', self.SkullBadge, 'LEFT', -2, 0)
	elseif self.noPortrait then
		badge:SetPoint('CENTER', self.BarBox, 'TOPRIGHT', -10, -9.6)
	else
		badge:SetPoint('CENTER', self.BarBox, 'TOPRIGHT', 0.6, -9.4)
	end
end

-- The panel edge colour from the frame's Border setting: default (Media > Colours),
-- class (players by their class, your pet by yours; NPCs keep the default) or custom.
local function BorderColor(self)
	local mode, custom = self.db.border, self.db.customColor
	if ns.db.border and ns.db.border ~= 'unit' then
		mode, custom = ns.db.border, ns.db.customColor
	end
	if mode == 'custom' and custom then
		local c = self.customEdge or {}
		self.customEdge = c
		c[1], c[2], c[3] = custom.r, custom.g, custom.b -- (one table per frame, so "unchanged" can be told)
		return c
	elseif mode == 'class' then
		local unit = self.unit
		if self.sample then
			return classColors[self.sample.class]
		elseif unit == 'player' or unit == 'pet' then
			return classColors[select(2, UnitClass('player'))]
		elseif unit and UnitIsPlayer(unit) then
			return classColors[select(2, UnitClass(unit))]
		end
	end
	return nil -- the default: Color.frameBorder
end

-- Red / gold / vehicle versions of the header, border and portrait ring.
-- Priority: vehicle (replaces the header and ring), then combat or aggro (red
-- header; aggro adds the red border and ring), then rested (gold). The combat
-- badge takes the Player arrow's place. Unlocked, it shows combat + aggro.
-- Dead / ghost: everything goes much darker than the grey colours (this share of them), and the bars are empty.
local DEAD_DIM = 0.4
local deadEdge = { 0, 0, 0 }

local function DeadEdge()
	local c = Color.deadBorder
	deadEdge[1], deadEdge[2], deadEdge[3] = c[1] * DEAD_DIM, c[2] * DEAD_DIM, c[3] * DEAD_DIM
	return deadEdge
end

function ns.Overlays(self)
	local over = self.Over
	if not over then
		return
	end
	local unit = self.unit
	local vehicle, combat, aggro, rested = false, false, false, false
	if ns.ConfigOn(self) then
		combat, aggro = true, true
	elseif unit and UnitExists(unit) then
		vehicle = (UnitHasVehicleUI(unit) or UnitInVehicle(unit)) and true or false
		combat = UnitAffectingCombat(unit) and true or false
		aggro = self.hasAggro and true or false
		rested = self.isResting and true or false
	end
	if self.isBossFrame then
		aggro = false -- (the aggro border and gradient are for the frames of units, never for a boss)
	end
	local fight = combat or aggro
	if self.isBossFrame then
		fight = aggro -- a boss is always in combat: only the aggro on me shows (red), no combat badge
	end
	local none = self.noPortrait

	-- Flat frames: aggro is a red border and a pink gradient on the health bar.
	-- A vehicle turns the panel's edge and the portrait ring silver-grey; aggro turns the
	-- ring red. (Resting is only the Zz badge.)
	over.aggroBorder:SetShown(not vehicle and aggro)
	local dead = not vehicle and self.deadLook
	local state = vehicle and 'vehicle' or (dead and 'dead') or (aggro and 'aggro' or 'normal')
	local edge = BorderColor(self)
	if state ~= self.overState or edge ~= self.edgeTint or (edge and edge == self.customEdge) then
		self.overState, self.edgeTint = state, edge
		self.PanelArt.tint = vehicle and Color.vehicleBorder or (dead and DeadEdge()) or edge
		if self.PortraitSlot and self.PortraitSlot.light then
			self.PortraitSlot.tint = (vehicle and Color.vehicleBorder) or (dead and DeadEdge()) or (aggro and Color.aggroLine) or edge
		end
		if self.Arrow then
			self.Arrow.tint = dead and DeadEdge() or edge -- the corner arrow goes grey too, or follows the Border setting
		end
		Art.Recolor(self)
	end

	if self.CombatBadge then
		self.CombatBadge:SetShown(not vehicle and fight and not self.isBossFrame)
		PackBadges(self) -- (it is the first badge of the header row)
	end
	-- The portrait's pieces are anchored to the portrait box, which is hidden
	-- without a portrait: hide them themselves then.
	if self.PortraitSlot and self.PortraitSlot.light then
		self.PortraitSlot:SetShown(not none)
		if self.Arrow then
			-- (the circle has no arrow in the mockup, only the droplet and the square)
			self.Arrow:SetShown(not none and not vehicle and self.shape ~= 'circle')
		end
	end
end

--- Dead or ghost (real units only, not the unlock samples).
local function IsDead(owner)
	local unit = owner and owner.unit
	return unit and not owner.sample and not ns.ConfigOn(owner) and UnitExists(unit) and UnitIsDeadOrGhost(unit) and true or false
end

ns.IsDead = IsDead

local DESATURATE = { 'PortraitIcon', 'PortraitBack', 'PortraitGlow', 'ClassIcon', 'RankBadge', 'SkullBadge',
	'LeaderIndicator', 'AssistantIndicator', 'MasterLooterIndicator', 'QuestIndicator', 'PvPIndicator',
	'GroupRoleIndicator', 'BadgeSlot', 'CombatBadge' }

--- A dead frame is grey all over: full grey bars, "Dead" / "Ghost" in the middle of health.
local function DeadLook(owner)
	local dead = IsDead(owner)
	if dead == owner.deadLook then
		return dead
	end
	owner.deadLook = dead
	local hp = owner.HealthText
	if hp and owner.Health and not owner.cellKind then -- (a cell keeps its text at the bottom left)
		-- Dead: "Dead" / "Ghost" in the middle of the bar. Alive (the first time it is looked at, and after a resurrection):
		-- where the frame's settings put the health text (never a fixed place: that undid the Placement choice at every login).
		local cfg = (owner.db and owner.db.textPos and owner.db.textPos.health) or ns.TextPos().health
		local container = ns.TextContainer(owner, 'health', cfg.anchor) or owner.Health
		if dead then
			hp:ClearAllPoints()
			hp:SetPoint('CENTER', container, 'CENTER')
			hp:SetJustifyH('CENTER')
		else
			ns.PlaceText(hp, container, cfg)
		end
	end
	if owner.Over then
		ns.Overlays(owner)
	end
	-- Everything that has a picture loses its colour (the icons, the portrait, the badges).
	for _, key in ipairs(DESATURATE) do
		local texture = owner[key]
		if texture and texture.SetDesaturated then
			texture:SetDesaturated(dead)
			texture:SetAlpha(dead and 0.45 or 1) -- (and dim)
		end
	end
	if owner.Portrait and owner.Portrait.SetDesaturation then
		owner.Portrait:SetDesaturation(dead and 1 or 0) -- a 3D model (NPCs) too
		owner.Portrait:SetAlpha(dead and 0.45 or 1)
	end
	if owner.UpdateElement then
		owner:UpdateElement('ApakState') -- the portrait background and glow go grey
	end
	-- Death does not change the resource, so nothing would repaint it: do it now (and
	-- hide its number while dead).
	if owner.Power and owner.Power.ForceUpdate then
		owner.Power:ForceUpdate()
	end
	if owner.PowerText and not owner.isSmall then
		owner.PowerText:SetShown(not dead)
	end
	return dead
end

--- Health/power hooks: the unlocked samples, then the dead and neutral greys.
function ns.HealthPost(element, unit, min, max)
	ns.SampleHealth(element, unit, min, max)
	local owner = element.__owner
	if owner and DeadLook(owner) then
		local c = Color.deadBar
		element:SetMinMaxValues(0, 1)
		element:SetValue(0) -- (an empty bar: only its dark background is left)
		element:SetStatusBarColor(c[1] * DEAD_DIM, c[2] * DEAD_DIM, c[3] * DEAD_DIM)
		return
	end
	if unit == 'pet' then
		-- The pet's health is in the player's class colour (what the player frame's health bar has).
		local c = classColors[select(2, UnitClass('player'))]
		if c then
			element:SetStatusBarColor(c[1], c[2], c[3])
		end
	end
	-- A debuff I can dispel (Unit Frames 03): the bar itself takes the debuff's colour.
	local kind = owner and owner.debuffKind
	if kind then
		local c = Color.debuffType[kind] or Color.debuffType.none
		element:SetStatusBarColor(c[1], c[2], c[3])
	end
end

--- The resource bar's background is 20 % of the bar's own colour.
function ns.PaintPowerBack(element)
	local owner = element.__owner
	if owner and owner.PowerBack and element.GetStatusBarColor then
		local r, g, b = element:GetStatusBarColor()
		if r then
			local m = ns.BAR_BACK
			owner.PowerBack:SetColorTexture(r * m, g * m, b * m)
		end
	end
end

function ns.PowerPost(element, ...)
	ns.SamplePower(element, ...)
	local owner = element.__owner
	if owner and IsDead(owner) then
		local c = Color.deadPower
		element:SetMinMaxValues(0, 1)
		element:SetValue(0)
		element:SetStatusBarColor(c[1] * DEAD_DIM, c[2] * DEAD_DIM, c[3] * DEAD_DIM)
		ns.PaintPowerBack(element)
		return
	end
	ns.PaintPowerBack(element)
end

local function UpdateState(self)
	local unit = self.unit
	if not UnitExists(unit) then
		return
	end

	local tint, tr, tg, tb = Art.PickTint(self)
	Art.Paint(self, tint, tr, tg, tb)

	local r, g, b, isPlayer
	if self.sample then
		local c = classColors[self.sample.class] or GREY
		r, g, b, isPlayer = c[1], c[2], c[3], true
	else
		r, g, b, isPlayer = UnitColor(unit)
	end
	if self.deadLook then
		local c = Color.deadBar -- dead / ghost: no colour anywhere, and dark
		r, g, b = c[1] * DEAD_DIM, c[2] * DEAD_DIM, c[3] * DEAD_DIM
	end
	local mult = ns.SECONDARY
	if self.PortraitBack then -- raid cells have no portrait at all
		if self.shaped then
			self.PortraitBack:SetVertexColor(r * mult, g * mult, b * mult)
		else
			self.PortraitBack:SetColorTexture(r * mult, g * mult, b * mult)
		end
		self.PortraitGlow:SetVertexColor(r, g, b)
	end

	if self.HealthBack then
		local back = ns.BAR_BACK -- the missing health: 10 % of the bar's colour (the portrait background stays at 20 %)
		local debuff = self.debuffKind and not self.deadLook and (Color.debuffType[self.debuffKind] or Color.debuffType.none)
		if debuff then
			self.HealthBack:SetColorTexture(debuff[1] * back, debuff[2] * back, debuff[3] * back) -- (10 % of the bar's colour)
		elseif isPlayer then
			self.HealthBack:SetColorTexture(r * back, g * back, b * back)
		else
			local c = Color.missingHealth
			self.HealthBack:SetColorTexture(c[1], c[2], c[3])
		end
	end
	if self.Divider then
		self.Divider:SetColorTexture(r, g, b, 0.8)
	end

	if self.cellKind then
		ns.UpdateCell(self) -- the role disc of a group cell
	end

	if self.RankBadge then
		local piece = RANK_BADGE[UnitClassification(unit)]
		if UnitIsPlayer(unit) then
			piece = nil
		end
		-- A unit 10 or more levels above me (or "??") gets a skull: on the portrait,
		-- or at the header's end without one. It keeps that place; the rank badge
		-- moves to its left. (A boss's own badge is that skull: not shown twice.)
		local level = UnitLevel(unit)
		local skull = level and (level == -1 or level >= (UnitLevel('player') or 0) + 10) or false
		if skull and piece == 'boss' then
			piece = nil
		end
		if piece ~= self.rankPiece or skull ~= self.skullShown then
			self.rankPiece, self.skullShown = piece, skull
			ShowSkull(self, skull)
			ShowRank(self, piece)
		end
	end
	ns.UpdateBadgeSlot(self)

	if self.Over then
		ns.Overlays(self)
	end
end

local function Refresh(self)
	return UpdateState(self)
end

--- A debuff I can dispel colours the health bar itself (kind: Magic / Curse / Disease / Poison / none, or nil = back to
-- the normal colour). Only when the kind changes: the bar's colour (HealthPost) and the missing health behind it (UpdateState).
function ns.SetDebuffTint(owner, kind)
	if owner.debuffKind == kind then
		return
	end
	owner.debuffKind = kind
	if not (owner.Health and owner.unit) then
		return
	end
	UpdateState(owner)
	if kind and not owner.deadLook then
		local c = Color.debuffType[kind] or Color.debuffType.none
		owner.Health:SetStatusBarColor(c[1], c[2], c[3]) -- (at once; the update below keeps it through HealthPost)
	end
	if owner.Health.ForceUpdate then
		owner.Health:ForceUpdate()
	end
end

local function EnableState(self, unit)
	if not self.ApakState then
		return
	end
	self:RegisterEvent('UNIT_CLASSIFICATION_CHANGED', Refresh)
	self:RegisterEvent('UNIT_FACTION', Refresh)
	self:RegisterEvent('UNIT_FLAGS', Refresh)
	self:RegisterEvent('UNIT_ENTERED_VEHICLE', Refresh)
	self:RegisterEvent('UNIT_EXITED_VEHICLE', Refresh)
	if self.BadgeSlot or self.cellKind then -- role and instance changes (the PvP flag comes with UNIT_FACTION)
		self:RegisterEvent('PLAYER_ROLES_ASSIGNED', Refresh, true)
		self:RegisterEvent('GROUP_ROSTER_UPDATE', Refresh, true)
		self:RegisterEvent('PLAYER_ENTERING_WORLD', Refresh, true)
	end
	if self.GroupRoleIndicator then
		-- oUF only listens to roster changes for group members; roles can also
		-- change on their own (role check).
		self:RegisterEvent('PLAYER_ROLES_ASSIGNED', RoleOverride, true)
	end
	if unit == 'player' then
		self:RegisterEvent('PLAYER_REGEN_DISABLED', Refresh, true)
		self:RegisterEvent('PLAYER_REGEN_ENABLED', Refresh, true)
		-- A new spec or reaching spec level changes the icon and the special bar.
		local function SpecChanged(frame)
			frame.Portrait:ForceUpdate()
			UpdateState(frame) -- the role badge follows the new spec
			if frame.AdditionalPower and frame.AdditionalPower.ForceUpdate then
				frame.AdditionalPower:ForceUpdate()
			end
		end
		self:RegisterEvent('PLAYER_SPECIALIZATION_CHANGED', SpecChanged, true)
		self:RegisterEvent('UNIT_LEVEL', SpecChanged)
	end
	return true
end

local function DisableState(self)
	if self.ApakState then
		self:UnregisterEvent('UNIT_CLASSIFICATION_CHANGED', Refresh)
		self:UnregisterEvent('UNIT_FACTION', Refresh)
		self:UnregisterEvent('UNIT_FLAGS', Refresh)
		self:UnregisterEvent('UNIT_ENTERED_VEHICLE', Refresh)
		self:UnregisterEvent('UNIT_EXITED_VEHICLE', Refresh)
		if self.BadgeSlot or self.cellKind then
			self:UnregisterEvent('PLAYER_ROLES_ASSIGNED', Refresh)
			self:UnregisterEvent('GROUP_ROSTER_UPDATE', Refresh)
			self:UnregisterEvent('PLAYER_ENTERING_WORLD', Refresh)
		end
	end
end

oUF:AddElement('ApakState', Refresh, EnableState, DisableState)

-- Styles --------------------------------------------------------------------

local function Layers(self)
	self.ArtSlots = {}
	self.Rows = {}
	self.Texts = {}
	self.Bars = {}
	self.Backs = {}
	self.Geometry = {}
	self.colors = colors

	local level = self:GetFrameLevel()
	self.ArtFrame = CreateFrame('Frame', nil, self)
	self.ArtFrame:SetAllPoints()
	self.ArtFrame:SetFrameLevel(level + 10)
	self.TextFrame = CreateFrame('Frame', nil, self)
	self.TextFrame:SetAllPoints()
	self.TextFrame:SetFrameLevel(level + 12)
end

-- Incoming heals and absorbs (Phase 3, optional): oUF's HealthPrediction, built for every
-- frame but only switched on (events and all) for frames that ask for it in their settings.
local PREDICTION = {
	my = { 0.25, 0.95, 0.55, 0.6 }, other = { 0.1, 0.7, 0.4, 0.6 },
	absorb = { 1, 1, 1, 0.5 }, healAbsorb = { 0.7, 0.1, 0.1, 0.7 },
	overAbsorb = { 1, 1, 1, 0.6 }, -- a shield that is bigger than the missing health: from the right end of the bar
}

local function BuildPrediction(self)
	local Health = self.Health
	local bars = {}
	local function Bar(key, left, reverse, fromEdge)
		local bar = StatusBar(self, Health)
		bar:SetStatusBarColor(unpack(PREDICTION[key]))
		bar:SetPoint('TOP', Health, 'TOP')
		bar:SetPoint('BOTTOM', Health, 'BOTTOM')
		if reverse then
			bar:SetPoint('RIGHT', fromEdge and Health or Health:GetStatusBarTexture(), 'RIGHT')
			bar:SetReverseFill(true)
		else
			bar:SetPoint('LEFT', left, 'RIGHT')
		end
		-- A status bar that never had a value draws FULL (the flash of long green and grey bars when a unit first
		-- shows): give each an empty range of its own from the start.
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0)
		bar:Hide()
		bars[#bars + 1] = bar
		return bar
	end
	local my = Bar('my', Health:GetStatusBarTexture())
	local other = Bar('other', my:GetStatusBarTexture())
	local absorb = Bar('absorb', other:GetStatusBarTexture())
	local healAbsorb = Bar('healAbsorb', nil, true)
	local overAbsorb = Bar('overAbsorb', nil, true, true) -- (from the bar's right end, filling to the left)
	-- A status bar's values are scaled by its width: keep them as wide as the health bar.
	Health:HookScript('OnSizeChanged', function(_, width)
		for _, bar in ipairs(bars) do
			bar:SetWidth(width)
		end
	end)
	self.prediction = { my = my, other = other, absorb = absorb, healAbsorb = healAbsorb, overAbsorb = overAbsorb, all = bars,
		element = {
			maxOverflow = 1.05, frequentUpdates = true,
			-- The first time a unit is shown the game may not know its health yet (max 0): a status bar
			-- with a range of 0 to 0 draws FULL, a flash of three green/grey bars across the frame.
			-- Keep the bars hidden until there is a real range (the next update shows them).
			PostUpdate = function(element, unit, _, _, absorbAmount) -- (not `absorb`: that is the shield bar)
				local maxHealth = UnitHealthMax(unit) or 0
				if maxHealth <= 0 then
					for _, bar in ipairs(bars) do
						bar:Hide()
					end
					return
				end
				-- A bar with nothing in it is hidden (never left to be drawn as a full one): only what has an amount shows.
				for _, bar in ipairs(bars) do
					if bar ~= overAbsorb and bar:IsShown() and (bar:GetValue() or 0) <= 0 then
						bar:Hide()
					end
				end
				-- Each bar starts where the one before it ends. They used to hang from the previous bar's texture, but a hidden bar's
				-- texture keeps the size it last had (a whole bar's width, after it was drawn full once): the shield then drew far
				-- to the right of the frame, once a hit made it fit in the missing health. So the ones after the first are
				-- placed from the health's own end, by what the bars before them hold.
				local width = Health:GetWidth()
				local mine = my:IsShown() and my:GetValue() or 0
				local others = other:IsShown() and other:GetValue() or 0
				local function Place(bar, held)
					local x = width * held / maxHealth
					if bar.apakHeld ~= x then
						bar.apakHeld = x
						bar:ClearAllPoints()
						bar:SetPoint('TOP', Health, 'TOP')
						bar:SetPoint('BOTTOM', Health, 'BOTTOM')
						bar:SetPoint('LEFT', Health:GetStatusBarTexture(), 'RIGHT', x, 0)
					end
				end
				Place(other, mine)
				Place(absorb, mine + others)
				-- A shield that does not fit in the missing health (a full bar has no room at all) shows as an
				-- overlay from the right end of the bar, so it is seen at full health too. (oUF only draws the part
				-- that fits after the current health.)
				local over = element.overAbsorbWanted and ((UnitGetTotalAbsorbs(unit) or 0) - (absorbAmount or 0)) or 0
				if over > 0 then
					overAbsorb:SetMinMaxValues(0, maxHealth)
					overAbsorb:SetValue(math.min(over, maxHealth))
					overAbsorb:Show()
				else
					overAbsorb:Hide()
				end
			end,
		} }
	OnGeometry(self, function()
		ns.UsePrediction(self)
	end)
end

ns.BuildPrediction = BuildPrediction

--- Switches a frame's heal prediction / absorb bars on or off by its settings.
function ns.UsePrediction(self)
	local pred, db = self.prediction, self.db
	if not pred then
		return
	end
	local heals, absorbs = db.healPrediction and true or false, db.absorbs and true or false
	local element = pred.element
	element.myBar, element.otherBar = heals and pred.my or nil, heals and pred.other or nil
	element.absorbBar, element.healAbsorbBar = absorbs and pred.absorb or nil, absorbs and pred.healAbsorb or nil
	element.overAbsorbWanted = absorbs
	for _, bar in ipairs(pred.all) do
		if bar ~= element.myBar and bar ~= element.otherBar and bar ~= element.absorbBar and bar ~= element.healAbsorbBar then
			bar:Hide()
		end
	end
	-- The bars' width must equal the health bar's (their values are scaled by it): set it again
	-- here, in case the size changed before anything was listening.
	local width = self.Health:GetWidth()
	if width and width > 0 then
		for _, bar in ipairs(pred.all) do
			bar:SetWidth(width)
		end
	end
	local on = self:IsElementEnabled('HealthPrediction')
	if heals or absorbs then
		self.HealthPrediction = element
		if not on then
			-- (while the frame is still being built oUF cannot enable it yet; it does so itself
			-- afterwards, for any element whose table is already on the frame)
			pcall(self.EnableElement, self, 'HealthPrediction')
		end
		if self:IsShown() and element.ForceUpdate then
			element:ForceUpdate()
		end
	elseif on then
		self:DisableElement('HealthPrediction')
		self.HealthPrediction = nil
	end
end

-- /apauiheal: what the heal bars are doing (for when they don't show).
SLASH_APAKUIHEAL1 = '/apauiheal'
local watcher
SlashCmdList.APAKUIHEAL = function(arg)
	if arg == 'watch' then
		-- Prints every time the game reports heal prediction or absorbs (for any unit), so it can
		-- be seen whether the server sends them at all. Type it again to stop.
		if watcher then
			watcher:UnregisterAllEvents()
			watcher = nil
			return Core.Print('heal watch off')
		end
		watcher = CreateFrame('Frame')
		for _, event in ipairs({ 'UNIT_HEAL_PREDICTION', 'UNIT_ABSORB_AMOUNT_CHANGED', 'UNIT_HEAL_ABSORB_AMOUNT_CHANGED' }) do
			watcher:RegisterEvent(event)
		end
		watcher:SetScript('OnEvent', function(_, event, unit)
			Core.Print(string.format('%s %s: incoming=%s mine=%s absorb=%s healAbsorb=%s', event, tostring(unit),
				tostring(UnitGetIncomingHeals(unit)), tostring(UnitGetIncomingHeals(unit, 'player')),
				tostring(UnitGetTotalAbsorbs(unit)), tostring(UnitGetTotalHealAbsorbs and UnitGetTotalHealAbsorbs(unit))))
		end)
		return Core.Print('heal watch on: cast a heal or get a shield. Nothing printed = the game sends nothing.')
	end
	for _, key in ipairs({ 'player', 'party1', 'target' }) do
		local frame = ns.Frames[key]
		if frame and frame.prediction then
			local pred = frame.prediction
			local unit = frame.unit
			Core.Print(string.format('%s: unit=%s shown=%s heals=%s absorbs=%s enabled=%s healthWidth=%s myBar(shown=%s width=%s) incoming=%s',
				key, tostring(unit), tostring(frame:IsShown()), tostring(frame.db.healPrediction), tostring(frame.db.absorbs),
				tostring(frame:IsElementEnabled('HealthPrediction')), tostring(frame.Health:GetWidth()),
				tostring(pred.my:IsShown()), tostring(pred.my:GetWidth()),
				tostring(unit and UnitGetIncomingHeals(unit) or nil)))
		end
	end
end

function ns.RefreshPrediction()
	for _, frame in pairs(ns.Frames) do
		ns.UsePrediction(frame)
	end
end

-- The building blocks other files of this module use (Raid.lua), so the
-- raid cells share the same text, bars, colours, auras and icons.
ns.Kit = {
	Layers = Layers, Text = Text, StatusBar = StatusBar, Back = Back, Box = Box, OnGeometry = OnGeometry,
	Fixed = Fixed, Standard = Standard, BuildAuras = BuildAuras, SampleAuras = SampleAuras,
	ShowRole = ShowRole, RoleOverride = RoleOverride, FontOf = FontOf, BuildPrediction = BuildPrediction,
}

-- key: player, target, focus or party. Party frames are laid out like the
-- player's (portrait on the left, if one is chosen).
-- "No resources": the power element is switched off (no events, no work) while the frame hides it. Only once the
-- frame is built (ApakState): oUF enables its elements after the style, so UpdateAllElements syncs once more.
local function SyncPower(self)
	if not self.ApakState then
		return
	end
	if self.db.hideResource then
		if self:IsElementEnabled('Power') then
			self:DisableElement('Power')
			self.apakPowerOff = true
		end
	elseif self.apakPowerOff then
		self.apakPowerOff = nil
		pcall(self.EnableElement, self, 'Power')
		if self.Power.ForceUpdate and self.unit and UnitExists(self.unit) then
			self.Power:ForceUpdate()
		end
	end
end

local function MainStyle(self, key)
	local isPlayer = key == 'player'
	-- Pet and ToT (Frames 22): the same frame as the Player's / Target's, drawn at a
	-- smaller scale. They tuck under those frames, so they must draw above that
	-- frame's art: this runs at spawn, before any child exists, so every child
	-- inherits the higher level.
	local isSmall = key == 'pet' or key == 'targettarget'
	self.isSmall = isSmall
	self.cornerMasks = false -- (mask textures, Art.Cut: off, the client crashed with them, 8 Dec 2026)
	if isSmall then
		self:SetFrameLevel(self:GetFrameLevel() + 14)
	end
	local leftPortrait = isPlayer or self.isParty or key == 'pet' or key == 'boss'
	self.mirrored = not leftPortrait -- Target, Focus and ToT are the Player's frame mirrored
	Layers(self)

	-- Stacking, bottom to top: bars (children of `bar`), the frame's metal
	-- (BarArt, so the portrait covers the ends that reach under it), the
	-- portrait, then rings, overlays and badges (ArtFrame) and texts.
	local level = self:GetFrameLevel()
	local portrait = CreateFrame('Frame', nil, self)
	local bar = CreateFrame('Frame', nil, self)
	bar:SetFrameLevel(level + 1)
	self.BarArt = CreateFrame('Frame', nil, self)
	self.BarArt:SetAllPoints()
	-- (above the health bar's rounded ends, at level + 5: at + 4 they covered the aggro border's two top corners)
	self.BarArt:SetFrameLevel(level + 6)
	portrait:SetFrameLevel(level + 7)
	if leftPortrait then
		portrait:SetPoint('TOPLEFT')
		bar:SetPoint('TOPRIGHT')
	else
		bar:SetPoint('TOPLEFT')
		portrait:SetPoint('TOPRIGHT')
	end
	self.PortraitBox, self.BarBox = portrait, bar
	self.Spots = {}

	-- The portrait is square and `height` tall; the bars sit beside it, a bit
	-- lower, as in the mockup. Without a portrait the frame is just the bars
	-- (this runs first: the rest reads noPortrait).
	OnGeometry(self, function(db)
		local none = db.portrait == 'none'
		self.noPortrait = none
		portrait:SetShown(not none)
		self.PortraitSlot:SetShown(not none)
		-- A party frame made during combat already got its size from the
		-- header's secure snippet; resizing it now would be blocked.
		if not (self.isParty and InCombatLockdown()) then
			self:SetSize(FrameWidth(db), FrameHeight(db))
		end
		local top, barHeight = BarMetrics(db)
		self.barHeight = barHeight
		portrait:SetSize(db.height, db.height)
		bar:SetSize(db.width, barHeight)
		bar:ClearAllPoints()
		local side = leftPortrait and 'TOPRIGHT' or 'TOPLEFT'
		bar:SetPoint(side, self, side, 0, none and 0 or -top)
	end)

	BuildPortrait(self, portrait, Size.portraitInset, 'portrait_droplet', true)
	BuildMainBars(self)
	BuildClassIcon(self, not leftPortrait)
	if isSmall then -- no numbers on the small frames (the mockup has none)
		self.HealthText:Hide()
		self.PowerText:Hide()
	end

	-- The shape of the portrait: its frame, the red / gold / vehicle rings, the
	-- picture's cut and its background. Plates scale evenly with the frame.
	-- (the aggro / vehicle looks recolour the ring itself: see ns.Overlays)
	if isPlayer then
		-- The corner arrow: the Player's only (the combat badge replaces it).
		self.Arrow = Art.Ring(self, self.ArtFrame, 'arrow', portrait, 'portraitBorder', self.mirrored)
	end
	self.CombatBadge = self.ArtFrame:CreateTexture(nil, 'OVERLAY', nil, 4)
	Art.Fixed(self.CombatBadge, 'indicators', 'combat')
	self.CombatBadge:Hide()
	OnGeometry(self, function(db)
		local shape = db.portraitShape
		if shape ~= 'circle' and shape ~= 'square' then
			shape = 'droplet'
		end
		if isSmall and shape == 'square' then
			shape = 'circle' -- Pet and ToT only have the circle and the droplet
		end
		local size = db.height
		self.shape = shape
		self.PortraitSlot:SetPiece('portrait_' .. shape)
		self.PortraitSlot:Fit(size)
		-- The picture and its background are cut to the same shape.
		local cut = shape == 'circle' and '_c' or (shape == 'droplet' and (self.mirrored and '_dm' or '_d')) or ''
		if cut ~= self.iconSuffix then
			self.iconSuffix = cut
			self.PortraitIcon.apakIcon = nil -- the next update loads the cut one
			if self.unit and UnitExists(self.unit) and self.Portrait.ForceUpdate then
				self.Portrait:ForceUpdate()
			end
		end
		-- A 3D model is a rectangle, and the game can't mask it. It is clipped to the
		-- picture's box, and in a round frame shrunk into the square that fits inside
		-- the circle, so no corner sticks out past the ring.
		local inner = self.PortraitInner
		if inner.SetClipsChildren then
			inner:SetClipsChildren(true)
		end
		local modelInset = 0
		if shape ~= 'square' then
			modelInset = (size - 2 * Size.portraitInset * size / Size.barHeight) * (1 - 1 / math.sqrt(2)) / 2
		end
		self.Portrait:ClearAllPoints()
		self.Portrait:SetPoint('TOPLEFT', inner, 'TOPLEFT', modelInset, -modelInset)
		self.Portrait:SetPoint('BOTTOMRIGHT', inner, 'BOTTOMRIGHT', -modelInset, modelInset)
		if cut == '' then
			self.PortraitBack:SetTexture([[Interface\Buttons\WHITE8X8]])
		else
			self.PortraitBack:SetTexture(Media.Shape .. cut)
		end
		-- The arrow sits in the portrait's lower corner (on the side the shape's point is).
		if self.Arrow then
			local scale = size / Size.barHeight
			self.Arrow:Fit(25 * scale)
			self.Arrow:Place('BOTTOMRIGHT', -7.3 * scale, 7.3 * scale) -- inside the ring, as in the examples
		end
		ns.Overlays(self)
	end)

	if isPlayer then
		self.Power.PostUpdate = PowerPostUpdate
		BuildClassPower(self)
		BuildSpecialBars(self)
		self.DetachBox = CreateFrame('Frame', nil, self) -- (where the combo points and special bars go when detached)
		self.DetachBox:SetSize(1, 1)
		if self.db.bossBar ~= false then -- (Encounter Bar page: the copy of the encounter bar on the frame)
			BuildBossBar(self)
		end
		if self.db.castbar then
			BuildCastbar(self, false)
		end
		-- The Zz badge at the portrait's top left; resting also turns the header gold.
		-- The mockup puts the Zz inside the portrait's top right corner (12.55 from the right, 12.6 down);
		-- without a portrait on the bar's top left corner.
		self.RestingIndicator = Fixed(self.TextFrame, 'rested', 'CENTER', portrait, 'TOPRIGHT', 3.2, -5.3)
		Spot(self, self.RestingIndicator, { 'CENTER', 'portrait', 'TOPRIGHT', 3.2, -5.3 }, { 'CENTER', 'bar', 'TOPLEFT', 0.5, -0.5 })
		self.RestingIndicator.PostUpdate = function(_, isResting)
			self.isResting = isResting
			ns.Overlays(self)
		end
	elseif self.isParty then
		-- Page 3 has no cast bar; when switched on it sits under the frame and
		-- the header leaves room for it.
		if self.db.castbar then
			BuildCastbar(self, true)
		end
		-- Out of range: faded (settings come with the Range Checker options).
		self.Range = { insideAlpha = 1, outsideAlpha = 0.55 }
	elseif key == 'boss' then
		-- Boss frames: the bars, with a cast bar under each.
		if self.db.castbar then
			BuildCastbar(self, true)
		end
	elseif isSmall then
		if self.db.castbar then
			BuildCastbar(self, true)
		end
	else
		-- Target and Focus: a rank badge (rare, elite, rare elite, boss) at the
		-- header's end.
		self.RankBadge = self.TextFrame:CreateTexture(nil, 'OVERLAY')
		self.RankBadge:Hide()
		self.SkullBadge = self.TextFrame:CreateTexture(nil, 'OVERLAY')
		Art.Fixed(self.SkullBadge, 'indicators', 'skull')
		self.SkullBadge:Hide()
		Spot(self, self.SkullBadge, { 'CENTER', 'portrait', 'TOPLEFT', 2.1, -23.1 }, { 'CENTER', 'bar', 'TOPRIGHT', -8.6, -9.5 })
		OnGeometry(self, function()
			self.rankPiece = false -- forces the badges to be drawn again on the next update
		end)
		if key == 'target' then
			if self.db.bossBar ~= false then
				BuildBossBar(self)
			end
			self.QuestIndicator = Fixed(self.TextFrame, 'questsingle', 'BOTTOMRIGHT', portrait, 'BOTTOMRIGHT', -2, 4)
			Art.Fixed(self.QuestIndicator, 'indicators', 'questsingle', 1.2) -- 20 % bigger than the mockup's
			-- The quest shield (!): with a portrait, at its lower middle, inside the ring (Unit Frames
			-- 3), clear of the other badges; without one, on the bar's right edge at the bottom:
			-- half inside, half outside.
			-- (the art has a 2 px margin all round: -2.4 puts its visible edge flush with the frame's bottom)
			Spot(self, self.QuestIndicator, { 'BOTTOMRIGHT', 'bar', 'BOTTOMRIGHT', -1, 1 }, { 'BOTTOMRIGHT', 'bar', 'BOTTOMRIGHT', -1, 1 })
		end
		if self.db.castbar then
			BuildCastbar(self, true)
		end
	end

	if not isSmall then
		BuildIndicators(self, portrait, key)
	else
		-- Pet and ToT: of the indicators only the raid marker (drawn at the frame's own scale, as on the Target).
		self.RaidTargetIndicator = Standard(self.TextFrame, 44, 'CENTER', bar, 'TOP', 0, 0)
		self.markBase = 44
		Spot(self, self.RaidTargetIndicator, { 'CENTER', 'bar', 'TOP', 0, 0 })
	end
	-- "No resources": the resource bar and its text. "Hide special resource" (Player): the combo points and special bars.
	OnGeometry(self, function(db)
		local alpha = db.hideResource and 0 or 1
		self.Power:SetAlpha(alpha)
		self.PowerText:SetAlpha(alpha)
		for _, row in ipairs(self.Rows) do
			if row.special then
				row:SetAlpha(db.hideSpecial and 0 or 1)
			end
		end
		SyncPower(self)
	end)
	hooksecurefunc(self, 'UpdateAllElements', SyncPower)
	OnGeometry(self, function()
		PlaceSpots(self)
		Restack(self)
	end)

	-- Pet and ToT: debuffs under the frame; buffs left of the pet, right of the ToT.
	if self.db.debuffs then
		if key == 'boss' then
			BuildAuras(self, 'Debuffs', Color.debuffBorder, 'TOPRIGHT', 'LEFT', 'DOWN')
		elseif self.isParty or isSmall then
			BuildAuras(self, 'Debuffs', Color.debuffBorder, 'TOPLEFT', 'RIGHT', 'DOWN')
		else
			BuildAuras(self, 'Debuffs', Color.debuffBorder, 'BOTTOMLEFT', 'RIGHT', 'UP')
		end
	end
	if self.db.buffs then
		if key == 'pet' or key == 'boss' then
			BuildAuras(self, 'Buffs', Color.buffBorder, 'TOPRIGHT', 'LEFT', 'DOWN')
		else
			BuildAuras(self, 'Buffs', Color.buffBorder, 'TOPLEFT', 'RIGHT', 'DOWN')
		end
	end
	-- Icons coming and going move a group that another one is anchored on.
	for _, element in ipairs({ self.Buffs or false, self.Debuffs or false }) do
		if element then
			element.PostUpdate = function()
				ns.PlaceAuras(self)
			end
		end
	end
	OnGeometry(self, function()
		AuraGeometry(self)
	end)
end

local function OnEnter(self, ...)
	if ns.db.hideTooltipsInCombat and InCombatLockdown() then
		return
	end
	return UnitFrame_OnEnter(self, ...)
end

local LABELS = { player = 'PLAYER', target = 'TARGET', focus = 'FOCUS', pet = 'PET', targettarget = 'TARGET OF TARGET', party = 'PARTY', boss = 'BOSS' }
ns.PartyFrames = {}
ns.BossFrames = {}
ns.MAX_BOSS = 8     -- the frames made
ns.BOSS_PREVIEW = 5 -- the samples shown while unlocked
ns.RaidFrames = {}

oUF:RegisterStyle('ApakUI', function(self, unit)
	-- Group frames are made by a header (party, raid groups), which names their
	-- settings; the unit oUF passes them is only a guess ('raid').
	local parent = self:GetParent()
	local key = parent and parent.GetAttribute and parent:GetAttribute('apakKey') or unit
	if type(key) == 'string' and key:match('^boss%d+$') then
		key = 'boss' -- every boss frame shares one set of settings
	end
	local isMain = MAIN_UNITS[key] or key == 'party' or key == 'boss'
	self.apakKey = key -- which settings it uses (ns.UseProfile re-reads them)
	self.db = ns.db.units[key]
	-- The font size is the size on the screen for every frame, Pet and ToT included (they are made bigger to
	-- cancel their scale). Their default is 12, not 16. (Group cells size their own texts, from General's size.)
	self.fontRatio = 1
	self:RegisterForClicks('AnyUp')
	self:SetScript('OnEnter', OnEnter)
	self:SetScript('OnLeave', UnitFrame_OnLeave)

	local label = LABELS[key]
	if key == 'party' then
		self.isParty = true
		local index = #ns.PartyFrames + 1
		ns.PartyFrames[index] = self
		ns.Frames['party' .. index] = self
		self.partyIndex = index
		label = label .. ' ' .. index
	elseif key == 'boss' then
		local index = tonumber(unit:match('%d')) or (#ns.BossFrames + 1)
		self.isBossFrame = true
		ns.BossFrames[index] = self
		ns.Frames['boss' .. index] = self
		label = label .. ' ' .. index
	elseif key == 'raid' then
		local index = #ns.RaidFrames + 1
		ns.RaidFrames[index] = self
		ns.Frames['raid' .. index] = self
		-- Place in its group (1-5) and in the raid, for the sample roles while unlocked.
		self.partyIndex = (index - 1) % 5 + 1
		self.raidIndex = index
		label = '' -- the "Group N" title above the column says which group it is
	end

	if key == 'raid' or key == 'party' then
		ns.CellStyle(self, key) -- group cells (Raid.lua)
	else
		MainStyle(self, key) -- all of them: Pet and ToT are the same frame, scaled down
	end
	-- Unlocked, these keep the made-up member's colours (see ns.SampleHealth).
	self.Health.PostUpdate = ns.HealthPost
	if self.Power and not self.Power.PostUpdate then
		self.Power.PostUpdate = ns.PowerPost
	end

	-- Name shown while frames are unlocked (they all show your own data then).
	local text = self.TextFrame:CreateFontString(nil, 'OVERLAY')
	text:SetFont(Media.Font, (isMain and 18) or (key == 'raid' and 10) or 26, 'OUTLINE')
	text:SetTextColor(1, 0.82, 0)
	text:SetPoint('CENTER', self.BarBox, 'CENTER')
	text:SetText(label)
	text:Hide()
	self.ConfigLabel = text
	for _, func in ipairs(self.Geometry) do
		func(self.db, self)
	end
	self.ApakState = true

	-- Any redraw while unlocked puts the samples back on top.
	hooksecurefunc(self, 'UpdateAllElements', function(frame)
		if ns.ConfigOn(frame) then
			ns.ShowSamples(frame)
		end
	end)
end)

-- Size, position and live settings ------------------------------------------

-- Pet and ToT hang under the player's / target's portrait: their bar sits right
-- under it (the pet's portrait sticks out to the left, the ToT's to the right).
-- If the player/target has no portrait, the pet hangs off the bar's bottom-left
-- corner and the ToT off its bottom-right, clear of the rows under the bar.
-- X/Y offsets in /apaui move them from these places.
local PARENT = { pet = 'player', targettarget = 'target' }

-- Party header ----------------------------------------------------------------
-- One group header makes the five party frames (page 3). It shows in a party,
-- or in a raid of up to 5 players; bigger raids are for the raid frames.

local function PartyCondition(db)
	local raid = db.hideInRaid and '[group:raid] hide; ' or '[@raid6,exists] hide; '
	if db.showSolo then
		return raid .. 'show'
	end
	return raid .. '[group] show; hide'
end

-- From one frame to the next: the spacing, plus room for a cast bar under it.
local function PartyLayout(db)
	local step = db.spacing
	if ns.CellOverlap and db.cell then
		step = step - ns.CellOverlap(db, 'party') -- (0 = the visible edges touch)
	end
	if db.growth == 'UP' then
		return 'BOTTOM', step
	end
	return 'TOP', -step
end

-- A frame the header makes later gets its size from this secure snippet, which
-- may run in combat. (Normally all five are made at login, see below.)
local function PartySnippet(db)
	return string.format('self:SetWidth(%.3f) self:SetHeight(%.3f)', FrameWidth(db), FrameHeight(db))
end

--- The solid square behind the party ("Background around the party"; it shows in the cells' rounded corners too): one texture
-- of the header, hung from the two frames at the ends of the group, `backSize` px beyond them. So it follows the gap,
-- the direction and who is in the group by itself (in combat too: a texture is not protected).
function ns.PartyBack()
	local header = ns.PartyHeader
	if not header then
		return
	end
	local db = ns.db.units.party
	local grow = db.backSize or 0
	local first, last
	for _, frame in ipairs(ns.PartyFrames) do
		if frame:IsShown() then
			first = first or frame
			last = frame
		end
	end
	local back = header.apakBack
	if grow <= 0 or not first then
		if back then
			back:Hide()
		end
		return
	end
	if not back then
		back = header:CreateTexture(nil, 'BACKGROUND', nil, -8)
		header.apakBack = back
		-- (repainted with the first frame's pieces when Colours change)
		local piece = { Paint = function()
			local c = Color.cellBg
			back:SetColorTexture(c[1], c[2], c[3])
		end }
		piece.Paint()
		local slots = ns.PartyFrames[1].FrameSlots
		slots[#slots + 1] = piece
	end
	if db.growth == 'UP' or db.growth == 'LEFT' then
		first, last = last, first -- (the first frame is at the bottom / right end)
	end
	back:ClearAllPoints()
	back:SetPoint('TOPLEFT', first, 'TOPLEFT', -grow, grow)
	back:SetPoint('BOTTOMRIGHT', last, 'BOTTOMRIGHT', grow, -grow)
	back:Show()
end

--- Gives the header the party settings. Out of combat only.
-- Unlocked (or `build`): five frames that show your own data, as samples. A
-- starting index of -3 makes the header add 4 empty places before the real ones.
local function PartySync(build)
	local header = ns.PartyHeader
	if not header then
		return
	end
	local db = ns.db.units.party
	local samples = build or ns.GroupConfig('party')
	UnregisterAttributeDriver(header, 'state-visibility')
	header:Show() -- the header only lays its frames out while it is shown
	header:SetAttribute('oUF-initialConfigFunction', PartySnippet(db))
	header:SetAttribute('showPlayer', samples or db.showPlayer)
	header:SetAttribute('showSolo', samples or db.showSolo)
	local point, offset = PartyLayout(db)
	-- The header adds its new anchors without removing the old ones, so a
	-- frame would stay pinned to both TOP and BOTTOM and stretch: clear them.
	for _, frame in ipairs(ns.PartyFrames) do
		frame:ClearAllPoints()
	end
	header:SetAttribute('point', point)
	header:SetAttribute('yOffset', offset)
	header:SetAttribute('startingIndex', samples and -3 or 1)
	for _, frame in ipairs(ns.PartyFrames) do
		if samples then
			UnregisterUnitWatch(frame)
			frame:SetAttribute('unit', 'player')
			frame:Show()
		else
			RegisterUnitWatch(frame)
		end
	end
	if not ns.GroupConfig('party') then
		RegisterAttributeDriver(header, 'state-visibility', PartyCondition(db))
	end
	-- A member joining or leaving, in combat too: the background follows. Hooked here, once the frames are made: oUF
	-- SETS OnShow after the style, which would throw a hook made there away.
	for _, frame in ipairs(ns.PartyFrames) do
		if not frame.apakBackHooked then
			frame.apakBackHooked = true
			frame:HookScript('OnShow', ns.PartyBack)
			frame:HookScript('OnHide', ns.PartyBack)
		end
	end
	ns.PartyBack()
end

--- A cast bar that is not attached to its frame: dragged while unlocked, its place saved.
function ns.CastDrag(frame, locked)
	local cast = frame.Castbar
	if not cast then
		return
	end
	if not locked and cast.detached then
		cast:SetMovable(true)
		cast:EnableMouse(true)
		cast:RegisterForDrag('LeftButton')
		cast:SetScript('OnDragStart', function(self)
			self:StartMoving()
		end)
		cast:SetScript('OnDragStop', function(self)
			self:StopMovingOrSizing()
			local point, _, relPoint, x, y = self:GetPoint()
			local scale = self:GetScale()
			frame.db.castPoint = { point, 'UIParent', relPoint, x * scale, y * scale }
		end)
	else
		cast:EnableMouse(false)
		cast:RegisterForDrag()
		cast:SetScript('OnDragStart', nil)
		cast:SetScript('OnDragStop', nil)
	end
end

--- A free cast bar hangs from another place of the screen (Options: Anchor): its offsets are worked out so it stays where it
-- is on the screen (a bar that is not on the screen now keeps its numbers). `anchor`: TOPLEFT ... BOTTOMRIGHT.
function ns.SetCastAnchor(keys, anchor)
	for _, key in ipairs(keys) do
		local db = ns.db.units[key]
		if db then
			local old = db.castPoint or { 'CENTER', 'UIParent', 'CENTER', 0, -300 }
			local x, y = old[4], old[5]
			local frame = ns.Frames[key]
			local cast = frame and frame.Castbar
			if cast and cast.detached and cast.GetLeft and cast:GetLeft() then
				local k = cast:GetEffectiveScale() / UIParent:GetEffectiveScale()
				local l, r, t, b = cast:GetLeft() * k, cast:GetRight() * k, cast:GetTop() * k, cast:GetBottom() * k
				local px = anchor:find('LEFT') and l or (anchor:find('RIGHT') and r or (l + r) / 2)
				local py = anchor:find('TOP') and t or (anchor:find('BOTTOM') and b or (t + b) / 2)
				local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
				local sx = anchor:find('LEFT') and 0 or (anchor:find('RIGHT') and sw or sw / 2)
				local sy = anchor:find('BOTTOM') and 0 or (anchor:find('TOP') and sh or sh / 2)
				x, y = math.floor((px - sx) * 10 + 0.5) / 10, math.floor((py - sy) * 10 + 0.5) / 10
			end
			db.castPoint = { anchor, 'UIParent', anchor, x, y }
		end
	end
	ns.Apply()
end

--- Puts the cast bar of the given frames (keys) back at the default place.
function ns.ResetCastPosition(keys)
	for _, key in ipairs(keys) do
		local default = ns.Defaults.units[key] and ns.Defaults.units[key].castPoint
		if default and ns.db.units[key] then
			ns.db.units[key].castPoint = { unpack(default) }
		end
	end
	ns.Apply()
end

local function SaveBoss()
	local first = ns.BossFrames[1]
	first:StopMovingOrSizing()
	local point, _, relPoint, x, y = first:GetPoint()
	ns.db.units.boss.point = { point, 'UIParent', relPoint, x, y }
end

local function SaveParty()
	local header = ns.PartyHeader
	header:StopMovingOrSizing()
	local point, _, relPoint, x, y = header:GetPoint()
	ns.db.units.party.point = { point, 'UIParent', relPoint, x, y }
end

local function Place(unit)
	if unit == 'boss' then
		-- Boss 1 sits at the setting's place; the others are stacked below it (or above, when
		-- growing up), a cast bar and the spacing apart.
		local db, first = ns.db.units.boss, ns.BossFrames[1]
		if not first then
			return
		end
		local up = db.growth == 'UP'
		local corner = up and 'BOTTOMLEFT' or 'TOPLEFT'
		local step = FrameHeight(db) + db.spacing + (db.castbar and (db.castHeight + ns.db.barSpacing) or 0)
		-- A whole number of pixels: with a fractional step every frame sits at a different sub-pixel
		-- place, and the game rounds each one's bars and overlays differently (1 px off by boss 4-5).
		step = math.floor(step + 0.5)
		for index, frame in pairs(ns.BossFrames) do
			frame:SetScale(db.scale)
			frame:ClearAllPoints()
			if index == 1 then
				frame:SetPoint(unpack(db.point))
			else
				frame:SetPoint(corner, first, corner, 0, (index - 1) * step * (up and 1 or -1))
			end
		end
		return
	end
	if unit == 'party' then
		local header, db = ns.PartyHeader, ns.db.units.party
		header:SetScale(db.scale)
		header:ClearAllPoints()
		header:SetPoint(unpack(db.point))
		return
	end
	local frame = ns.Frames[unit]
	local db = frame.db
	frame:SetScale(db.scale)
	frame:ClearAllPoints()
	local parent = PARENT[unit] and ns.Frames[PARENT[unit]]
	if parent then
		-- The offsets are in screen px; the frame's anchors count in its own, scaled, units.
		local s = db.scale > 0 and db.scale or 1
		local x, y = db.offset.x / s, db.offset.y / s
		local pet = unit == 'pet'
		if parent.noPortrait then
			if pet then
				x = x - ns.Defaults.units.pet.offset.x / s -- the default offset is for the portrait layout
				frame:SetPoint('TOPRIGHT', parent.BarBox, 'BOTTOMLEFT', x, y)
			else
				frame:SetPoint('TOPLEFT', parent.BarBox, 'BOTTOMRIGHT', x, y)
			end
		else
			-- Flush with the parent's portrait, counting its red aggro overlay, which
			-- reaches a little past the normal frame (1.5 mockup px): the small frame's
			-- bars (not the empty space above its header) touch the overlay's lower
			-- edge, and the ToT's left edge lines up with its left edge.
			local overlay = 1.5 * (parent.db.height / Size.barHeight) * (parent.db.scale or 1) / s
			local headerGap = frame.noPortrait and 0 or BarMetrics(db)
			y = y + headerGap - overlay
			if not pet then
				x = x - overlay
			end
			if pet then
				-- Mirror of the ToT: the pet's right edge lines up with the player portrait's
				-- right edge and it grows to the left (the X offset is mirrored too).
				frame:SetPoint('TOPRIGHT', parent.PortraitBox, 'BOTTOMRIGHT', -(db.offset.x / s) + overlay, y)
			else
				frame:SetPoint('TOPLEFT', parent.PortraitBox, 'BOTTOMLEFT', x, y) -- the ToT grows to the right
			end
		end
	elseif PARENT[unit] then
		frame:SetPoint('CENTER', UIParent, 'CENTER', unit == 'pet' and -400 or 400, -300)
	else
		frame:SetPoint(unpack(db.point))
	end
end

-- Sets every frame's font and bar texture from the settings.
local function SetMedia()
	for _, frame in pairs(ns.Frames) do
		local font, size, flags = FontOf(frame)
		for _, entry in ipairs(frame.Texts) do
			if entry[3] then
				local ownFont, ownSize, ownFlags = FontOf(frame, entry[3]) -- (a text with its own size / outline)
				entry[1]:SetFont(ownFont, math.max(4, ownSize + entry[2]), ownFlags)
			else
				entry[1]:SetFont(font, math.max(4, size + entry[2]), flags)
			end
		end
		-- Stack counts on aura icons (made by oUF as they are needed).
		for _, element in ipairs({ frame.Buffs or false, frame.Debuffs or false }) do
			for index = 1, element and element.createdIcons or 0 do
				local button = element[index]
				if button and button.count then
					button.apakCountSize = CountSize(element)
					button.count:SetFont(font, button.apakCountSize, 'OUTLINE')
				end
				if button and button.apakTime then
					button.apakTimeSize = TimeSize(element)
					button.apakTime:SetFont(font, button.apakTimeSize, 'OUTLINE')
				end
			end
		end
		local texture = TextureOf(frame)
		for _, bar in ipairs(frame.Bars) do
			bar:SetStatusBarTexture(texture)
			if bar.texture then
				bar.texture = texture -- oUF's power element re-applies this one
			end
		end
	end
end

-- The game loads a font file the first time it is used, and text already on
-- screen keeps the old look until something redraws it (so a new font showed
-- up only with the NEXT choice). A moment later the file is loaded: set the
-- font again and nudge every text so the game redraws it.
local redrawPending
local function Redraw()
	redrawPending = false
	SetMedia()
	for _, frame in pairs(ns.Frames) do
		for _, entry in ipairs(frame.Texts) do
			local text = entry[1]:GetText()
			if text and text ~= '' then
				entry[1]:SetText('')
				entry[1]:SetText(text)
			end
		end
	end
end

--- Re-applies fonts and bar textures. Purely visual, so it works in combat too.
function ns.ApplyMedia()
	SetMedia()
	if not redrawPending then
		redrawPending = true
		C_Timer.After(0.1, Redraw)
	end
end

local pending
--- Re-applies every size, position, font and texture setting. Unit frames are
-- protected in combat, so sizes wait until combat ends (fonts don't have to).
function ns.Apply()
	SetMedia()
	if InCombatLockdown() then
		if not pending then
			pending = true
			Core.Print('Size changes will apply when combat ends.')
		end
		return false
	end
	pending = false
	-- Sizes first (pet/ToT placement reads their parent's layout), then positions.
	for _, frame in pairs(ns.Frames) do
		for _, func in ipairs(frame.Geometry) do
			func(frame.db, frame)
		end
	end
	for _, unit in ipairs({ 'player', 'target', 'focus', 'pet', 'targettarget' }) do
		if ns.Frames[unit] then
			Place(unit)
		end
	end
	if ns.PartyHeader then
		PartySync()
		Place('party')
	end
	if ns.BossFrames[1] then
		Place('boss')
	end
	if ns.RaidSync then
		ns.RaidSync() -- raid groups: settings, places and titles (Raid.lua)
	end
	ns.Refresh()
	if ns.RefreshTexts then
		ns.RefreshTexts()
	end
	return true
end

--- A change of place only (the X / Y sliders): moves the frames and nothing else. Apply() also redoes every size, font and
-- text, and the raid headers; run on every step of a slider drag that froze the game while the frames were unlocked.
function ns.Reposition()
	if InCombatLockdown() then
		return ns.Apply() -- (it waits for the end of combat)
	end
	for _, unit in ipairs({ 'player', 'target', 'focus', 'pet', 'targettarget' }) do
		if ns.Frames[unit] then
			Place(unit)
		end
	end
	if ns.PartyHeader then
		Place('party')
	end
	if ns.BossFrames[1] then
		Place('boss')
	end
	if ns.RaidPlace then
		ns.RaidPlace()
	end
	return true
end

-- Unlocked preview --------------------------------------------------------------
-- While frames are unlocked every bar and icon is shown with sample values, so
-- you can see where everything sits. Locking hides them again and lets oUF
-- redraw the real state. None of this exists until frames are first unlocked.

local SAMPLE_INDICATORS = {
	'LeaderIndicator', 'AssistantIndicator', 'MasterLooterIndicator', 'RestingIndicator', 'QuestIndicator',
	'RaidTargetIndicator', 'PvPIndicator', 'PhaseIndicator', 'ReadyCheckIndicator', 'ResurrectIndicator',
	'GroupRoleIndicator',
}
local SAMPLE_BARS = { 'AdditionalPower', 'AlternativePower', 'Stagger' }
local SAMPLE_ROLES = { 'TANK', 'HEALER', 'DAMAGER', 'DAMAGER', 'DAMAGER' } -- party 1-5, as on page 3

-- Made-up members, so unlocked groups look like real ones: every sample frame
-- except Player and Pet gets a class that can play its role, a spec, that
-- spec's power, a health level and the class name. New ones on every unlock.
local ROLE_CLASSES = {
	TANK = { 'WARRIOR', 'PALADIN', 'DEATHKNIGHT', 'MONK', 'DRUID', 'DEMONHUNTER' },
	HEALER = { 'PRIEST', 'PALADIN', 'SHAMAN', 'MONK', 'DRUID' },
	DAMAGER = { 'WARRIOR', 'PALADIN', 'HUNTER', 'ROGUE', 'PRIEST', 'DEATHKNIGHT', 'SHAMAN', 'MAGE', 'WARLOCK',
		'MONK', 'DRUID', 'DEMONHUNTER' },
}
-- Spec ids of 7.3.5 (the spec icons in Media/Icons) by class and role.
local SPECS = {
	WARRIOR = { TANK = { 73 }, DAMAGER = { 71, 72 } },
	PALADIN = { TANK = { 66 }, HEALER = { 65 }, DAMAGER = { 70 } },
	HUNTER = { DAMAGER = { 253, 254, 255 } },
	ROGUE = { DAMAGER = { 259, 260, 261 } },
	PRIEST = { HEALER = { 256, 257 }, DAMAGER = { 258 } },
	DEATHKNIGHT = { TANK = { 250 }, DAMAGER = { 251, 252 } },
	SHAMAN = { HEALER = { 264 }, DAMAGER = { 262, 263 } },
	MAGE = { DAMAGER = { 62, 63, 64 } },
	WARLOCK = { DAMAGER = { 265, 266, 267 } },
	MONK = { TANK = { 268 }, HEALER = { 270 }, DAMAGER = { 269 } },
	DRUID = { TANK = { 104 }, HEALER = { 105 }, DAMAGER = { 102, 103 } },
	DEMONHUNTER = { TANK = { 581 }, DAMAGER = { 577 } },
}
local SPEC_POWER = {
	[71] = 'RAGE', [72] = 'RAGE', [73] = 'RAGE', [104] = 'RAGE',
	[259] = 'ENERGY', [260] = 'ENERGY', [261] = 'ENERGY', [103] = 'ENERGY', [268] = 'ENERGY', [269] = 'ENERGY',
	[253] = 'FOCUS', [254] = 'FOCUS', [255] = 'FOCUS',
	[250] = 'RUNIC_POWER', [251] = 'RUNIC_POWER', [252] = 'RUNIC_POWER',
	[577] = 'FURY', [581] = 'PAIN', [102] = 'LUNAR_POWER', [262] = 'MAELSTROM', [263] = 'MAELSTROM', [258] = 'INSANITY',
} -- every other spec: mana

local function Pick(list)
	return list[math.random(#list)]
end

-- Party: tank, healer, 3 damage (as on page 3). Raid: two tanks in group 1
-- and a healer third in every group. Target, focus, ToT: any role.
local function SampleRole(frame)
	local key = frame.apakKey
	if key == 'raid' then
		if (frame.raidIndex or 0) <= 2 then
			return 'TANK'
		end
		return frame.partyIndex == 3 and 'HEALER' or 'DAMAGER'
	elseif key == 'party' then
		return SAMPLE_ROLES[frame.partyIndex] or 'DAMAGER'
	end
	return Pick({ 'TANK', 'HEALER', 'DAMAGER', 'DAMAGER' })
end

-- `used`: classes already in this group (party: five different ones).
local function MakeSample(frame, used)
	local key = frame.apakKey
	if key == 'player' or key == 'pet' then
		return nil -- these show you
	end
	local role = SampleRole(frame)
	local choices = {}
	for _, class in ipairs(ROLE_CLASSES[role]) do
		if classColors[class] and not (used and used[class]) then
			choices[#choices + 1] = class
		end
	end
	local class = Pick(#choices > 0 and choices or ROLE_CLASSES[role])
	if used then
		used[class] = true
	end
	local spec = Pick(SPECS[class][role])
	return {
		class = class, spec = spec, role = role, power = SPEC_POWER[spec] or 'MANA',
		health = role == 'TANK' and 0.5 + math.random() * 0.5 or 0.25 + math.random() * 0.75,
		powerFill = 0.35 + math.random() * 0.65, -- the resource bar of the sample (it shows YOUR real power otherwise: often empty)
		name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class,
	}
end

-- Unlocked: a made-up member for every sample frame; locked: none.
local function SetSamples(on)
	local party = {}
	for _, frame in pairs(ns.Frames) do
		frame.sample = on and ns.ConfigOn(frame) and MakeSample(frame, frame.apakKey == 'party' and party or nil) or nil
	end
end

--- Health/power hooks: while a frame shows a made-up member, its bars keep
-- that member's colours and health (oUF would repaint them as you).
function ns.SampleHealth(element, _, _, max)
	local sample = element.__owner and element.__owner.sample
	if not (sample and ns.ConfigOn(element.__owner)) then
		return
	end
	local c = classColors[sample.class]
	if c then
		element:SetStatusBarColor(c[1], c[2], c[3])
	end
	if max and max > 0 then
		element:SetValue(max * sample.health)
	end
end

function ns.SamplePower(element)
	local sample = element.__owner and element.__owner.sample
	if not (sample and ns.ConfigOn(element.__owner)) then
		return
	end
	local c = powerColors[sample.power]
	if c then
		element:SetStatusBarColor(c[1], c[2], c[3])
	end
	if sample.powerFill then
		element:SetMinMaxValues(0, 1)
		element:SetValue(sample.powerFill)
	end
end

-- Name and health text of a made-up member (oUF writes the real ones back on lock).
local function SampleTexts(self)
	local sample = self.sample
	if not sample then
		return
	end
	if self.NameText then
		self.NameText:SetText(self.levelInName and ns.NameLine(UnitLevel('player'), true, sample.name, nil, self.db.nameLength)
			or sample.name)
	end
	local max = UnitHealthMax('player')
	if self.HealthText then
		if self.percentOnly then
			self.HealthText:SetText(string.format('%d%%', math.floor(sample.health * 100 + 0.5)))
		elseif max > 0 then
			self.HealthText:SetText(ns.HealthText(max * sample.health, max, self.db.healthFormat))
		end
	end
	ns.SampleHealth(self.Health, nil, nil, max)
	if self.Power then
		ns.SamplePower(self.Power)
	end
end

--- After a text setting changed: redraws the name and health text of every frame.
function ns.RefreshTexts()
	for _, frame in pairs(ns.Frames) do
		if ns.ConfigOn(frame) and frame.sample then
			SampleTexts(frame)
		else
			for _, text in ipairs({ frame.NameText or false, frame.HealthText or false }) do
				if text and text.UpdateTag and frame:IsShown() then
					text:UpdateTag()
				end
			end
		end
	end
end

local function ShowSamples(self)
	SampleTexts(self)
	local cast = self.Castbar
	if cast then
		-- oUF hides an idle cast bar every frame; pause that while unlocked.
		if cast.savedOnUpdate == nil then
			cast.savedOnUpdate = cast:GetScript('OnUpdate') or false
			cast:SetScript('OnUpdate', nil)
		end
		cast:SetMinMaxValues(0, 1)
		cast:SetValue(0.6)
		cast:Show()
		if cast.Text then cast.Text:SetText('Cast bar') end
		if cast.Time then cast.Time:SetText('1.5') end
		if cast.Icon then cast.Icon:SetTexture(SAMPLE_ICON) end
		if cast.Shield then
			cast.Shield:Show()
			CastPaint(cast, 'immune') -- the sample shows a spell that can't be interrupted
		end
	end

	for _, key in ipairs(SAMPLE_BARS) do
		local bar = self[key]
		if bar then
			bar:SetMinMaxValues(0, 1)
			bar:SetValue(0.7)
			bar:Show()
		end
	end
	if self.AdditionalPower then
		local c = Color.special.INSANITY
		self.AdditionalPower:SetStatusBarColor(c[1], c[2], c[3])
	end
	if self.AltText then
		self.AltText:SetText('70%') -- (the encounter bar on the Player frame shows a made-up number: its font can be judged)
	end
	DummyPips(self)

	for _, key in ipairs(SAMPLE_INDICATORS) do
		local texture = self[key]
		if texture then
			texture:Show()
		end
	end
	if self.RaidTargetIndicator then
		SetRaidTargetIconTexture(self.RaidTargetIndicator, 8)
	end
	if self.PvPIndicator then
		self.PvPIndicator:SetTexture([[Interface\TargetingFrame\UI-PVP-FFA]])
		self.PvPIndicator:SetTexCoord(0, 0.65625, 0, 0.65625)
	end
	if self.ReadyCheckIndicator then
		self.ReadyCheckIndicator:SetTexture(READY_CHECK_READY_TEXTURE)
	end
	if self.GroupRoleIndicator then
		ShowRole(self, self.sample and self.sample.role or SAMPLE_ROLES[self.partyIndex] or 'DAMAGER')
	end
	PackBadges(self)
	if self.ThreatIndicator then
		self.ThreatIndicator:PostUpdate(nil, 3) -- red header, border, ring and the combat badge
	end
	if self.ClassIcon then
		-- Only for the portrait that has it ("Flat style Spec and Class"); otherwise it is not there to place.
		if self.db.portrait == 'specclass' and not self.noPortrait then
			ns.ApplyIcon(self.ClassIcon, 'class', self.sample and self.sample.class or PLAYER_CLASS, '', self.db.portraitSet)
			self.ClassIcon:Show()
		else
			self.ClassIcon:Hide()
		end
	end
	ns.CellSample(self, true)
	if self.RankBadge then
		self.rankPiece, self.skullShown = 'sample', true -- both, to show where each sits
		ShowSkull(self, true)
		ShowRank(self, 'rareelite')
	end
	ns.UpdateBadgeSlot(self)
	SampleAuras(self.Buffs, true)
	SampleAuras(self.Debuffs, true)
	self.ConfigLabel:Show()
end

local function HideSamples(self)
	local cast = self.Castbar
	if cast and cast.savedOnUpdate ~= nil then
		cast:SetScript('OnUpdate', cast.savedOnUpdate or nil)
		cast.savedOnUpdate = nil
		cast:Hide()
	end
	if cast and cast.Shield then
		cast.Shield:Hide()
	end
	for _, key in ipairs(SAMPLE_BARS) do
		if self[key] then
			self[key]:Hide()
		end
	end
	if self.AltText then
		self.AltText:SetText('') -- (the real one comes back with the bar)
	end
	if self.AdditionalPower then
		self.AdditionalPower.active = nil -- make the special bar re-check if it belongs
	end
	local row = self.PipRow
	if row then
		row.max = row.realMax or #row.slots
		LayoutPips(row)
		row:SetShown(self.Runes ~= nil)
	end
	for _, key in ipairs(SAMPLE_INDICATORS) do
		if self[key] then
			self[key]:Hide()
		end
	end
	if self.ThreatIndicator then
		self.ThreatIndicator:Hide()
		if self.BarAggro then
			self.BarAggro:Hide() -- raid cells
		end
		self.hasAggro = false
		ns.Overlays(self)
	end
	ns.CellSample(self, false)
	if self.RankBadge then
		self.skullShown = false
		ShowSkull(self, false)
		ShowRank(self, nil)
	end
	self.rankPiece = false
	SampleAuras(self.Buffs, false)
	SampleAuras(self.Debuffs, false)
	self.ConfigLabel:Hide()

	-- Let oUF redraw everything that should really be there.
	for _, key in ipairs({ 'ClassPower', 'Runes', 'AdditionalPower', 'AlternativePower', 'Stagger', 'ThreatIndicator',
		unpack(SAMPLE_INDICATORS) }) do
		local element = self[key]
		if element and element.ForceUpdate then
			element:ForceUpdate()
		end
	end
end
ns.ShowSamples = ShowSamples

local MOVABLE = { 'player', 'target', 'focus' }
local OTHERS = { 'target', 'focus', 'pet', 'targettarget' }

local function SavePosition(frame)
	frame:StopMovingOrSizing()
	local point, _, relPoint, x, y = frame:GetPoint()
	frame.db.point = { point, 'UIParent', relPoint, x, y }
end

--- Changes a frame's anchor point without moving it on screen.
-- `db`: the settings to change, if not the frame's usual ones (raid: 1-30 or 31+).
function ns.SetAnchor(unit, point, db)
	-- Party: the header that holds the five frames is what gets anchored.
	-- Raid: the frame that holds the eight group columns.
	local frame = (unit == 'party' and ns.PartyHeader) or (unit == 'raid' and ns.RaidAnchor)
		or (unit == 'boss' and ns.BossFrames[1]) or ns.Frames[unit]
	db = db or ns.db.units[unit]
	-- Raid settings of the layout that isn't showing: nothing on screen to measure.
	if unit == 'raid' and ns.RaidDB and db ~= ns.RaidDB() then
		frame = nil
	end
	if not frame or not frame:GetLeft() then
		-- Not on screen yet (disabled, or a party header never shown): keep the offsets.
		db.point = { point, 'UIParent', point, db.point[4], db.point[5] }
		return
	end
	if InCombatLockdown() then
		return
	end
	local ratio = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
	local width, height = UIParent:GetWidth() * ratio, UIParent:GetHeight() * ratio
	local function X(p, left, right, full)
		if p:find('LEFT') then return left, 0 elseif p:find('RIGHT') then return right, full end
		return (left + right) / 2, full / 2
	end
	local function Y(p, bottom, top, full)
		if p:find('BOTTOM') then return bottom, 0 elseif p:find('TOP') then return top, full end
		return (bottom + top) / 2, full / 2
	end
	local fx, px = X(point, frame:GetLeft(), frame:GetRight(), width)
	local fy, py = Y(point, frame:GetBottom(), frame:GetTop(), height)
	db.point = { point, 'UIParent', point, fx - px, fy - py }
	if unit == 'raid' then
		ns.RaidSync()
	else
		Place(unit)
	end
end

--- Unlocks or locks frames. Unlocked, all frames show (with your own data) and
-- every bar and icon appears as a sample, so they can be placed with no target,
-- pet or group. Secure frames can't change during combat.
function ns.SetLocked(locked)
	if InCombatLockdown() then
		Core.Print(ERR_NOT_IN_COMBAT)
		return false
	end
	ns.db.locked = locked
	ns.configMode = not locked
	SetSamples(not locked)
	-- Each group is unlocked only if its check is ticked in the unlock window; the others stay as when locked.
	local lockedMain, lockedParty = not ns.GroupConfig('main'), not ns.GroupConfig('party')
	local lockedBars, lockedRaid = not ns.GroupConfig('bars'), not ns.GroupConfig('raid')
	local lockedBoss = not ns.GroupConfig('boss')
	for _, unit in ipairs(MOVABLE) do
		local frame = ns.Frames[unit]
		if frame then
			frame:SetMovable(not lockedMain)
			if lockedMain then
				frame:RegisterForDrag()
			else
				frame:RegisterForDrag('LeftButton')
			end
			frame:SetScript('OnDragStart', not lockedMain and frame.StartMoving or nil)
			frame:SetScript('OnDragStop', not lockedMain and SavePosition or nil)
		end
	end
	for _, unit in ipairs(OTHERS) do
		local frame = ns.Frames[unit]
		if frame then
			if lockedMain then
				frame:SetAttribute('unit', unit)
				RegisterUnitWatch(frame)
			else
				UnregisterUnitWatch(frame)
				frame:SetAttribute('unit', 'player')
				frame:Show()
			end
		end
	end
	-- Party: five sample frames while unlocked; dragging any of them moves the group.
	local header = ns.PartyHeader
	if header then
		PartySync()
		local function StartMoving()
			header:StartMoving()
		end
		for _, frame in ipairs(ns.PartyFrames) do
			if lockedParty then
				frame:RegisterForDrag()
			else
				frame:RegisterForDrag('LeftButton')
			end
			frame:SetScript('OnDragStart', not lockedParty and StartMoving or nil)
			frame:SetScript('OnDragStop', not lockedParty and SaveParty or nil)
		end
	end
	-- Boss: five sample frames while unlocked (the preview); dragging any of them moves the group.
	for index, frame in ipairs(ns.BossFrames) do
		if lockedBoss then
			frame:SetAttribute('unit', 'boss' .. index)
			RegisterUnitWatch(frame)
			frame:RegisterForDrag()
		else
			UnregisterUnitWatch(frame)
			frame:SetAttribute('unit', 'player')
			frame:SetShown(index <= ns.BOSS_PREVIEW)
			frame:RegisterForDrag('LeftButton')
		end
		frame:SetScript('OnDragStart', not lockedBoss and function()
			ns.BossFrames[1]:StartMoving()
		end or nil)
		frame:SetScript('OnDragStop', not lockedBoss and SaveBoss or nil)
	end
	if ns.BossFrames[1] then
		ns.BossFrames[1]:SetMovable(not lockedBoss)
	end
	-- Cast bars on their own place: movable while unlocked.
	for _, frame in pairs(ns.Frames) do
		ns.CastDrag(frame, lockedBars)
	end
	-- Raid: sample groups while unlocked; dragging any frame moves them all.
	if ns.RaidLock then
		ns.RaidLock(lockedRaid)
	end
	for _, frame in pairs(ns.Frames) do
		if not ns.ConfigOn(frame) then
			HideSamples(frame)
		end
		frame.paintedTint = nil
		frame:UpdateAllElements('RefreshUnit') -- shows the samples when unlocked
	end
	return true
end

-- Which parts are unlocked: the checks in the unlock window. A part that is unchecked stays as it is
-- when locked (real units, not draggable, no samples). Groups: main (Player, Target, Focus, Pet, ToT),
-- boss (the boss frames), bars (cast bars on their own place, the encounter bar, the extra action button), party, raid
-- (the 1-30 layout) and raid40 (31+).
ns.unlockGroups = { main = true, boss = true, bars = true, party = true, raid = true, raid40 = true }

--- Is this group unlocked right now? (frames unlocked, and its check ticked)
function ns.GroupConfig(group)
	if not ns.configMode then
		return false
	end
	if group == 'raid' then
		return ns.RaidPreview() ~= nil
	end
	return ns.unlockGroups[group] ~= false
end

--- Which raid layout the unlocked raid previews: 'normal' (1-30), 'large' (31+) or nil (neither is ticked).
-- Only one set of frames exists, so one layout shows at a time: the only one ticked, or, with both
-- ticked, the one ticked last (else the choice in the Raid page).
function ns.RaidPreview()
	local normal, large = ns.unlockGroups.raid ~= false, ns.unlockGroups.raid40 ~= false
	if normal and large then
		if ns.raidPick then
			return ns.raidPick == 'raid40' and 'large' or 'normal'
		end
		return ns.db.units.raid.preview == 'large' and 'large' or 'normal'
	end
	return (large and 'large') or (normal and 'normal') or nil
end

--- Is this frame showing its unlocked (sample) look?
function ns.ConfigOn(frame)
	if not (ns.configMode and frame) then
		return false
	end
	local key = frame.apakKey
	return ns.GroupConfig((key == 'party' and 'party') or (key == 'raid' and 'raid') or (key == 'boss' and 'boss') or 'main')
end

--- Re-applies colours and portraits. Used by the options window.
function ns.Refresh()
	for _, frame in pairs(ns.Frames) do
		frame.paintedTint = nil
		if frame:IsShown() then
			frame:UpdateAllElements('RefreshUnit')
		end
	end
end

--- Re-applies every colour from General > Colours. Purely visual (works in combat).
function ns.ApplyColors()
	for _, frame in pairs(ns.Frames) do
		Art.Recolor(frame) -- the flat panel, rings and arrow
		for _, back in ipairs(frame.Backs) do
			local c = back.color
			if c then
				back:SetColorTexture(c[1], c[2], c[3])
			end
		end
		local boss = frame.AlternativePower
		if boss and boss.isBoss then
			local c = Color.boss
			boss:SetStatusBarColor(c[1], c[2], c[3])
		end
		for _, element in ipairs({ frame.Debuffs or false, frame.Buffs or false }) do
			if element and element.samples then
				SampleAuras(element, ns.ConfigOn(frame))
			end
		end
	end
	ns.Refresh()
end

--- Changes one colour (an entry of ns.ColorGroups). Only non-default ones are saved.
function ns.SetColor(entry, r, g, b)
	local c, d = entry.color, entry.default
	c[1], c[2], c[3] = r, g, b
	local same = math.abs(r - d[1]) + math.abs(g - d[2]) + math.abs(b - d[3]) < 0.002
	ns.db.colors[entry.key] = not same and { r = r, g = g, b = b } or nil
	ns.ApplyColors()
end

function ns.ResetColor(entry)
	local d = entry.default
	ns.SetColor(entry, d[1], d[2], d[3])
end

--- Reads every setting again after the profile changed (switch, copy, reset).
-- Fonts and colours change at once; sizes and positions wait for combat to
-- end, like any size change. Frames are made at login, so a frame that is on
-- in one profile and off in the other only appears/disappears after /reload.
function ns.UseProfile()
	local db = LoadProfile()
	db.locked = not ns.configMode -- the frames on screen stay as they are
	ns.db = db
	for _, frame in pairs(ns.Frames) do
		frame.db = db.units[frame.apakKey]
	end
	LoadColors()
	ns.ApplyColors()
	ns.ApplyMedia()
	ns.Apply()

	for _, info in ipairs(ns.UnitInfo) do
		local made = ns.Frames[info.key] or (info.key == 'boss' and ns.BossFrames[1]) or (info.key == 'party' and ns.PartyHeader)
			or (info.key == 'raid' and ns.RaidAnchor)
		if (made and true or false) ~= (db.units[info.key].enabled and true or false) then
			Core.Print('This profile turns some frames on or off. Type /reload to see that.')
			break
		end
	end
end
Core:OnProfileChanged(ns.UseProfile)

Core.UnitFrames = ns

-- A spec answer arrived: redraw whichever frame shows that player.
Inspect.OnResult = function(guid)
	for _, frame in pairs(ns.Frames) do
		if frame.unit and UnitGUID(frame.unit) == guid then
			frame.Portrait:ForceUpdate()
		end
	end
	-- The role badges and the role discs of the group cells too (their frames are not in ns.Frames).
	for _, frame in next, oUF.objects or {} do
		if frame.ApakState and frame.unit and UnitGUID(frame.unit) == guid then
			UpdateState(frame)
		end
	end
end

-- Spawning ------------------------------------------------------------------

oUF:Factory(function(factory)
	factory:SetActiveStyle('ApakUI')

	-- Parents first, so pet and ToT can anchor to them.
	for _, entry in ipairs({
		{ 'player', 'ApakUI_Player' }, { 'target', 'ApakUI_Target' }, { 'focus', 'ApakUI_Focus' },
		{ 'pet', 'ApakUI_Pet' }, { 'targettarget', 'ApakUI_TargetTarget' },
	}) do
		local unit = entry[1]
		if ns.db.units[unit].enabled then
			local frame = factory:Spawn(unit, entry[2])
			ns.Frames[unit] = frame
			Place(unit)
		end
	end

	local party = ns.db.units.party
	if party.enabled then
		local point, offset = PartyLayout(party)
		-- apakKey first: it tells the style which settings the frames use.
		local header = factory:SpawnHeader('ApakUI_Party', nil, 'custom ' .. PartyCondition(party),
			'apakKey', 'party', 'oUF-initialConfigFunction', PartySnippet(party),
			'showPlayer', party.showPlayer, 'showSolo', party.showSolo, 'showParty', true, 'showRaid', true,
			'unitsPerColumn', 5, 'maxColumns', 1, 'point', point, 'yOffset', offset)
		header:SetMovable(true)
		ns.PartyHeader = header
		Place('party')
		-- Make all five frames now, out of combat (a frame made in combat, when
		-- someone joins mid-fight, couldn't be set up), then back to normal.
		if not InCombatLockdown() then
			PartySync(true)
			PartySync()
		end
	end

	-- Boss frames: one for each boss unit the game can name (boss1 to boss8: it does not limit a fight to five); only
	-- the ones the encounter has show. (Unlocked, five show as a preview.)
	local boss = ns.db.units.boss
	if boss.enabled then
		for index = 1, ns.MAX_BOSS do
			factory:Spawn('boss' .. index, 'ApakUI_Boss' .. index)
		end
		Place('boss')
	end

	ns.db.locked = true -- always start locked, so a reload can't strand test data

	-- Every addon has loaded by now, so SharedMedia names can be looked up.
	ns.RegisterMedia()
	SetMedia() -- texts are still empty at login, so no redraw is needed
	local lsm = ns.LSM()
	if lsm then
		-- A SharedMedia pack registered something later: refresh only if it is
		-- a font or texture one of the frames is set to use.
		lsm.RegisterCallback(ns, 'LibSharedMedia_Registered', function(_, kind, name)
			local field = (kind == 'font' and 'font') or (kind == 'statusbar' and 'barTexture')
			if not field then
				return
			end
			if ns.db[field] == name then
				return ns.ApplyMedia()
			end
			for _, unit in pairs(ns.db.units) do
				if unit.mediaOverride and unit[field] == name then
					return ns.ApplyMedia()
				end
			end
		end)
	end
end)

-- Combat: lock again as it starts (this event fires just before the secure
-- lockdown begins), and apply any size change that had to wait.
local guard = CreateFrame('Frame')
guard:RegisterEvent('PLAYER_REGEN_DISABLED')
guard:RegisterEvent('PLAYER_REGEN_ENABLED')
guard:SetScript('OnEvent', function(_, event)
	if event == 'PLAYER_REGEN_DISABLED' then
		if not ns.db.locked then
			ns.SetLocked(true)
		end
	elseif pending then
		ns.Apply()
	end
end)
