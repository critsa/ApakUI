--[[ Which section an item goes into.

You add the sections yourself and give each one rule (Config.lua: ns.GROUPS; Rules.lua: the menu). Only the rules that are
assigned are ever asked. What an item IS (class, subclass) never changes and is remembered per item id; what only the slot
knows (soulbound or not, an appearance not collected) is read from its tooltip, once, and remembered until the bag
changes; equipment sets, quest items and new items are looked at again for every slot.

Which section wins: New items first; then an assignment by hand (Ctrl + right-click); then the first matching rule of
ns.PRIORITY that is assigned on its own; then the first one that is assigned through its group; else Inventory.

The settings that must outlive a profile live in ApakUIDB.bags (the account's): `assign` (item id -> rule or
'inventory'), `bank` (the bank of each character, for looking at it from afar). --]]

local _, ns = ...
local Core = ApakUI

local store = Core.db.bags
if not store then
	store = {}
	Core.db.bags = store
end
store.assign, store.bank = store.assign or {}, store.bank or {}
store.bags, store.chars = store.bags or {}, store.chars or {} -- (what each character's bags held, and who they are: for the character list of the windows)
store.known = nil -- (the old "seen before" list: new items are told by time now)
ns.store = store

-- Item classes (GetItemInfoInstant): the numbers of 7.3.5.
local CONSUMABLE, CONTAINER, WEAPON, GEM, ARMOR, TRADESKILL, ENHANCEMENT, RECIPE, QUEST, MISC =
	0, 1, 2, 3, 4, 7, 8, 9, 12, 15
local NUM_BAGS = NUM_BAG_SLOTS or 4
local BANK = BANK_CONTAINER or -1
local REAGENT = REAGENTBANK_CONTAINER or -3
local LEGION = 6                -- the expansion number of Legion (GetItemInfo)
local LEGION_FIRST_ID = 120000  -- (when the game gives no expansion number: items from about this id on are Legion's)
local NEW_FOR = 300             -- seconds an item stays in "New items"

local function Set(ids)
	local set = {}
	for _, id in ipairs(ids) do
		set[id] = true
	end
	return set
end

-- The lists below are not complete (the game has no category for these): anything else can be moved there by hand.
-- Hearthstones, rings and the like that take you somewhere.
local TELEPORT = Set({
	6948, 110560, 140192, 64488, 28585, 128353, 118663, 118662, 87215, 48933, 30542, 30544, 18984, 18986, 52251,
	40585, 40586, 44934, 44935, 45688, 45689, 45690, 45691, 48954, 48955, 48956, 48957, 51557, 51558, 51559, 51560,
	32757, 37863, 63378, 63379, 46874, 142542, 141605, 140324, 136849,
})
-- Gliders, invisibility, speed and other tools.
local UTILITY = Set({ 109076, 132514, 141446, 127840, 127841, 9172, 3823, 34440, 5634, 20008, 132511, 109253, 49040 })
-- Healthstones, healing and mana potions (food, drink and bandages are told by their kind).
local HEALTH = Set({
	5512, 127834, 127835, 127846, 152615, 152619, 109223, 76097, 76098, 57191, 57192, 33447, 33448, 43569, 43570,
	22829, 22832, 13446, 13444, 3928, 6149, 1710, 3827, 929, 3385, 858, 2455, 118, 4596,
})
-- Augment runes.
local RUNES = Set({ 140587, 153023, 128475, 128482, 118630, 118631, 118632 })
-- Mining picks, hammers, skinning knives, special fishing poles.
local TOOLS = Set({ 2901, 5956, 7005, 6219, 6256, 133755, 20815, 10498, 40772, 40893, 85663 })
-- Tokens that are used as money.
local TOKENS = Set({ 137642, 71083, 116415, 138019 })

local static = {} -- item id -> { class, subclass }

local function Static(itemID)
	local record = static[itemID]
	if record then
		return record
	end
	local class, subclass = select(6, GetItemInfoInstant(itemID))
	if not class then
		return nil -- (the game does not know the item yet: asked again next time)
	end
	record = { class = class, subclass = subclass }
	static[itemID] = record
	return record
end

-- What the tooltip of a slot says -------------------------------------------------------------------------------------

local scanned = {} -- bag -> slot -> { link, bound = 'soulbound' / 'boa' / 'boe' / nil, uncollected, reputation }
local scanner

--- Forgets what the tooltips of a bag said (nil: of every bag).
function ns.ForgetScan(bag)
	if bag == nil then
		scanned = {}
	else
		scanned[bag] = nil
	end
end

local function Scan(item)
	local bag, slot = item.bag, item.slot
	local known = scanned[bag] and scanned[bag][slot]
	if known and known.link == item.link then
		return known
	end
	local result = { link = item.link }
	if item.offline then
		-- A saved bank or another character: only what the item itself says (how it binds).
		local bind = item.link and select(14, GetItemInfo(item.link))
		result.bound = (bind == 1 and 'soulbound') or (bind == 2 and 'boe') or ((bind == 7 or bind == 8) and 'boa') or nil
		return result
	end
	if not scanner then
		scanner = CreateFrame('GameTooltip', 'ApakUIBagsScan', nil, 'GameTooltipTemplate')
	end
	scanner:SetOwner(WorldFrame or UIParent, 'ANCHOR_NONE')
	scanner:ClearLines()
	if bag == BANK and BankButtonIDToInvSlotID then
		scanner:SetInventoryItem('player', BankButtonIDToInvSlotID(slot))
	else
		scanner:SetBagItem(bag, slot)
	end
	local lines = scanner:NumLines() or 0
	for i = 2, lines do
		local line = _G['ApakUIBagsScanTextLeft' .. i]
		local text = line and line:GetText()
		if text then
			if text == ITEM_SOULBOUND then
				result.bound = 'soulbound'
			elseif text == ITEM_ACCOUNTBOUND or text == ITEM_BNETACCOUNTBOUND or text == ITEM_BIND_TO_ACCOUNT
				or text == ITEM_BIND_TO_BNETACCOUNT then
				result.bound = 'boa'
			elseif text == ITEM_BIND_ON_EQUIP and not result.bound then
				result.bound = 'boe'
			elseif text == TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN then
				result.uncollected = true
			elseif text:lower():find('reputation with', 1, true) then
				result.reputation = true -- (English client)
			end
		end
	end
	scanner:Hide()
	if lines > 1 then -- (an item the game has not loaded yet has an empty tooltip: read again next time)
		scanned[bag] = scanned[bag] or {}
		scanned[bag][slot] = result
	end
	return result
end

-- Equipment sets ------------------------------------------------------------------------------------------------------

-- Is the item in a set? Also the name of the first set we know ("Tank, DPS": an item of two sets is in one only).
local function InASet(item)
	if item.offline or not GetContainerItemEquipmentSetInfo then
		return false
	end
	local inSet, list = GetContainerItemEquipmentSetInfo(item.bag, item.slot)
	if not inSet then
		return false
	end
	if list then
		for part in tostring(list):gmatch('[^,]+') do
			local name = part:match('^%s*(.-)%s*$')
			if ns.setNames[name] then
				return true, name
			end
		end
	end
	return true
end

-- New items -----------------------------------------------------------------------------------------------------------

local fresh = {} -- item id -> the time it arrived
local snapshot -- item id -> how many were carried (bags and worn) the last time
local expiry
local settle = 0 -- (just after entering the world the bags fill up: that is not new)
local spare = {} -- (two tables take turns: nothing new is made on every bag change)

local function Carried()
	local totals, any = spare, false
	for itemID in pairs(totals) do
		totals[itemID] = nil
	end
	for bag = 0, NUM_BAGS do
		for slot = 1, GetContainerNumSlots(bag) or 0 do
			local texture, count, _, _, _, _, _, _, _, itemID = GetContainerItemInfo(bag, slot)
			itemID = itemID or (texture and GetContainerItemID(bag, slot))
			if itemID then
				totals[itemID] = (totals[itemID] or 0) + (count or 1)
				any = true
			end
		end
	end
	if GetInventoryItemID then
		for slot = 1, 19 do -- (taking a thing off is not a new item)
			local itemID = GetInventoryItemID('player', slot)
			if itemID then
				totals[itemID] = (totals[itemID] or 0) + 1
			end
		end
	end
	return totals, any
end

local function Expire()
	expiry = nil
	local now, soonest, gone = GetTime(), nil, false
	for itemID, at in pairs(fresh) do
		if now - at >= NEW_FOR then
			fresh[itemID] = nil
			gone = true
		elseif not soonest or at < soonest then
			soonest = at
		end
	end
	if soonest and C_Timer then
		expiry = true
		C_Timer.After(math.max(1, soonest + NEW_FOR - now), Expire)
	end
	if gone and ns.Regroup then
		ns.Regroup()
	end
end

local function NewAssigned()
	return ns.assigned and (ns.assigned.new or ns.assigned.cleanup) and true or false
end

--- Looks at what arrived since the last time (only while a "New items" rule is assigned).
function ns.TrackNew()
	if not NewAssigned() then
		snapshot = nil
		return
	end
	local totals, any = Carried()
	if not any then
		return -- (the bags are not loaded yet)
	end
	if snapshot and not ns.atBank and GetTime() >= settle then -- (what you take out of the bank is not new)
		local arrived = false
		for itemID, count in pairs(totals) do
			if count > (snapshot[itemID] or 0) then
				fresh[itemID] = GetTime()
				arrived = true
			end
		end
		if arrived and not expiry and C_Timer then
			expiry = true
			C_Timer.After(NEW_FOR, Expire)
		end
		if arrived and ns.Regroup then
			ns.Regroup() -- (a stack that grew is new too, also in a bag that did not change)
		end
	end
	spare, snapshot = snapshot or {}, totals
end

function ns.HasFresh()
	return next(fresh) ~= nil
end

--- Nothing is new from now on ("Clear new").
function ns.ClearNew()
	for itemID in pairs(fresh) do
		fresh[itemID] = nil
	end
	ns.Regroup()
end

local newEvents = CreateFrame('Frame')
newEvents:RegisterEvent('BAG_UPDATE_DELAYED')
newEvents:RegisterEvent('PLAYER_ENTERING_WORLD')
newEvents:SetScript('OnEvent', function(_, event)
	if event == 'PLAYER_ENTERING_WORLD' then
		settle = GetTime() + 5
	end
	ns.TrackNew()
end)

-- The rules -----------------------------------------------------------------------------------------------------------

-- A weapon, a piece of armour or an artifact relic (not a fishing pole or a profession tool).
local function Gear(record)
	local class, subclass = record.class, record.subclass
	if class == WEAPON then
		return subclass ~= 14 and subclass ~= 20
	end
	return class == ARMOR or (class == GEM and subclass == 11)
end

-- A crafting material: 'current' (Legion), 'legacy' (older), or nil (not a material).
local function Reagent(item, record)
	if record.class ~= TRADESKILL and not (record.class == GEM and record.subclass ~= 11) then
		return nil
	end
	local name, expansion = GetItemInfo(item.itemID), select(15, GetItemInfo(item.itemID))
	if not name then
		ns.waitingForInfo = true
		return nil
	end
	if expansion then
		return expansion >= LEGION and 'current' or 'legacy'
	end
	return item.itemID >= LEGION_FIRST_ID and 'current' or 'legacy'
end

local MATCH = {
	new = function(item)
		return not item.offline and item.bag >= 0 and item.bag <= NUM_BAGS and fresh[item.itemID] ~= nil
	end,
	trash = function(item)
		return item.quality == 0
	end,
	quest = function(item, record)
		return item.isQuest or record.class == QUEST
	end,
	sets = function(item)
		local inSet, name = InASet(item)
		item.set = name
		return inSet
	end,
	transmog = function(item, record)
		return Gear(record) and Scan(item).uncollected == true
	end,
	boe = function(item, record)
		if item.quality < 1 or InASet(item) then
			return false
		end
		local gear = Gear(record)
		if not gear and item.quality < 2 then
			return false
		end
		local bound = Scan(item).bound
		return bound == 'boa' or (gear and bound == 'boe')
	end,
	soulbound = function(item, record)
		return Gear(record) and not InASet(item) and Scan(item).bound == 'soulbound'
	end,
	utility = function(item, record)
		return TELEPORT[item.itemID] or UTILITY[item.itemID] or (record.class == CONSUMABLE and record.subclass == 0)
	end,
	health = function(item, record)
		return HEALTH[item.itemID] or (record.class == CONSUMABLE and (record.subclass == 5 or record.subclass == 7))
	end,
	combat = function(item, record)
		local subclass = record.subclass
		return RUNES[item.itemID] or record.class == ENHANCEMENT
			or (record.class == CONSUMABLE and (subclass == 1 or subclass == 2 or subclass == 3 or subclass == 9))
	end,
	openable = function(item, record)
		if item.lootable then
			return true
		end
		-- (reputation tokens: usable things whose tooltip says so)
		return (record.class == CONSUMABLE or record.class == MISC) and GetItemSpell and GetItemSpell(item.itemID) ~= nil
			and Scan(item).reputation == true
	end,
	currency = function(item, record)
		if TOKENS[item.itemID] or (IsArtifactPowerItem and IsArtifactPowerItem(item.itemID)) then
			return true
		end
		-- Tier tokens ("Chest of the Foreseen Conqueror" and the like; English client).
		if record.class == MISC and item.quality >= 4 then
			local name = GetItemInfo(item.itemID)
			return name and (name:find(' of the .*Conqueror') or name:find(' of the .*Protector')
				or name:find(' of the .*Vanquisher')) and true or false
		end
		return false
	end,
	tools = function(item, record)
		local class, subclass = record.class, record.subclass
		return TOOLS[item.itemID] or class == RECIPE or (class == CONTAINER and subclass ~= 0)
			or (class == WEAPON and (subclass == 14 or subclass == 20))
	end,
	current = function(item, record)
		return Reagent(item, record) == 'current'
	end,
	legacy = function(item, record)
		return Reagent(item, record) == 'legacy'
	end,
}

-- The list of sections ------------------------------------------------------------------------------------------------

local function SetNames()
	local names = {}
	if GetNumEquipmentSets and GetEquipmentSetInfo then
		for i = 1, tonumber(GetNumEquipmentSets()) or 0 do
			local name = GetEquipmentSetInfo(i)
			if name then
				names[#names + 1] = name
			end
		end
	end
	return names
end

--- ns.SECTIONS: yours (an "Equipment Sets" one is one for each set), then Inventory and the reagent bank.
-- ns.assigned: rule -> the key of its section. Returns true if the list changed.
function ns.BuildSections()
	local names = SetNames()
	local parts = { table.concat(names, '|') }
	for _, section in ipairs(ns.db.sections) do
		parts[#parts + 1] = section.id .. '=' .. section.rule
	end
	local signature = table.concat(parts, ';')
	if signature == ns.signature and ns.SECTIONS then
		return false
	end
	ns.signature = signature
	local list, live, assigned, known = {}, {}, {}, {}
	for _, name in ipairs(names) do
		known[name] = true
	end
	local function Add(category)
		live[category.key] = true
		list[#list + 1] = category
	end
	for _, section in ipairs(ns.db.sections) do
		local rule = ns.RULES[section.rule]
		if rule then
			local key = 's' .. section.id
			assigned[section.rule] = key
			if section.rule == 'sets' then
				for _, name in ipairs(names) do
					Add({ key = key .. ':' .. name, name = name, id = section.id })
				end
				-- (a set the game does not name goes here; shown only when it holds something, or when there are no sets)
				Add({ key = key, name = rule.name, id = section.id, spare = #names > 0 })
			else
				Add({ key = key, name = rule.name, id = section.id })
			end
		end
	end
	Add({ key = 'inventory', name = 'Inventory' })
	Add({ key = 'reagent', name = 'Reagent bank', bankOnly = true })
	ns.SECTIONS, ns.liveKeys, ns.assigned, ns.setNames = list, live, assigned, known
	if ns.TrackNew then
		ns.TrackNew() -- (a "New items" rule that was just assigned starts from what is carried now)
	end
	return true
end

-- The section key of an item that a rule claimed.
local function KeyOf(sectionKey, rule, item)
	if rule == 'sets' and ns.assigned.sets == sectionKey and item.set then
		return sectionKey .. ':' .. item.set
	end
	return sectionKey
end

local item = {} -- (one table, filled again for every slot: nothing is made for each)

--- The section of the item in this slot: its key.
function ns.CategoryOf(bag, slot, itemID, quality, isQuest, offline, lootable, link)
	if bag == REAGENT then
		return 'reagent'
	end
	local assigned = ns.assigned
	if not next(assigned) then
		return 'inventory'
	end
	item.bag, item.slot, item.itemID, item.quality = bag, slot, itemID, quality
	item.isQuest, item.offline, item.lootable, item.link, item.set = isQuest, offline, lootable, link, nil

	local newKey = assigned.new or assigned.cleanup
	if newKey and MATCH.new(item) then
		return newKey
	end
	local hand = store.assign[itemID]
	if hand == 'inventory' then
		return 'inventory'
	elseif hand and assigned[hand] then
		return assigned[hand]
	end
	local record = Static(itemID)
	if not record then
		ns.waitingForInfo = true -- (asked again when the game has the item's data)
		return 'inventory'
	end
	local groupKey
	for _, rule in ipairs(ns.PRIORITY) do
		local own = assigned[rule]
		local group = assigned[ns.RULES[rule].group]
		if (own or (group and not groupKey)) and MATCH[rule](item, record) then
			if own then
				return KeyOf(own, rule, item)
			end
			groupKey = group
		end
	end
	return groupKey or 'inventory'
end

--- Puts an item by hand into a rule's section or 'inventory' (nil: back to what the rules say). 'known' only takes it out
-- of "New items".
function ns.Assign(itemID, key)
	fresh[itemID] = nil
	if key == 'known' then
		store.assign[itemID] = nil
	else
		store.assign[itemID] = key
	end
end
