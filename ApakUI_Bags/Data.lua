--[[ What is in the bags, and when to look again.

A "view" is one window's worth of bags: the bags (0-4), or the bank (the bank, its bags, the reagent bank). It holds the
items of each bag (`entries[bag]`, tables that are reused, never made again) and the sections they were sorted into.

The game's events only MARK a bag as changed. One update runs on the next frame, however many events came, and only for
a window that is on screen (a hidden window just stays marked and is brought up to date when it opens). Only the bags
that changed are read again; the sections are then made from all of them. --]]

local _, ns = ...
local Core = ApakUI

ns.db = ns.Upgrade(Core:GetModuleDB('Bags', ns.Defaults))
Core.Bags = ns
ns.BuildSections() -- (Categories.lua: the list of sections, from the settings)

local NUM_BAGS, NUM_BANK = NUM_BAG_SLOTS or 4, NUM_BANKBAGSLOTS or 7
local BANK, REAGENT = BANK_CONTAINER or -1, REAGENTBANK_CONTAINER or -3

local bagList = {}
for bag = 0, NUM_BAGS do
	bagList[#bagList + 1] = bag
end
local bankList = { BANK }
for bag = NUM_BAGS + 1, NUM_BAGS + NUM_BANK do
	bankList[#bankList + 1] = bag
end
bankList[#bankList + 1] = REAGENT

local function NewView(name, bags)
	return { name = name, bags = bags, entries = {}, dirty = {}, sections = {}, placed = {}, buttons = {}, count = {} }
end
ns.views = { bags = NewView('bags', bagList), bank = NewView('bank', bankList) }
ns.BANK_BAGS = bankList

--- A key for a slot that is the same every time (bags are -3 .. 11).
function ns.Key(bag, slot)
	return (bag + 10) * 1000 + slot
end

-- Sorting inside a section (each section has its own mode, see ns.SectionSort): "none" keeps the order of the slots (so in
-- Inventory an item stays in the slot you drop it on, the empty slots in their places), "name" is A to Z, "quality" (the
-- saved name; shown as "iLvl > Quality > name > slot") is the highest item level first, then the best quality, then A to Z.
-- What has no item level (not a weapon or a piece of armour) counts as 0. In the sorted modes an empty slot is always last.
local function ByName(a, b)
	if (a.empty and true or false) ~= (b.empty and true or false) then
		return b.empty and true or false
	end
	if a.lname ~= b.lname then
		return a.lname < b.lname
	end
	return ns.Key(a.bag, a.slot) < ns.Key(b.bag, b.slot)
end

local function ByLevel(a, b) -- (`level` is set on the entries just before the sort)
	if a.level ~= b.level then
		return a.level > b.level
	end
	if a.quality ~= b.quality then
		return a.quality > b.quality
	end
	return ByName(a, b)
end

--- Reads one bag again: the items of its slots, with their section.
local function ScanBag(view, bag)
	local list = view.entries[bag]
	if not list then
		list = { n = 0 }
		view.entries[bag] = list
	end
	local n = 0
	local live = not view.offline
	-- A reagent bank that was never bought has nothing to show: no section, no empty slots (the Buy button is on the window).
	if live and bag == REAGENT and IsReagentBankUnlocked and not IsReagentBankUnlocked() then
		for i = 1, list.n do
			list[i] = nil
		end
		list.n = 0
		return
	end
	for slot = 1, GetContainerNumSlots(bag) do
		local texture, count, locked, quality, _, lootable, link, filtered, _, itemID = GetContainerItemInfo(bag, slot)
		itemID = itemID or (texture and GetContainerItemID(bag, slot))
		if texture and itemID then
			n = n + 1
			local entry = list[n]
			if not entry then
				entry = {}
				list[n] = entry
			end
			quality = quality or -1
			local isQuestItem, questID
			if GetContainerItemQuestInfo then
				isQuestItem, questID = GetContainerItemQuestInfo(bag, slot)
			end
			local isQuest = (isQuestItem or (questID and questID ~= 0)) and true or false
			entry.bag, entry.slot, entry.itemID, entry.link, entry.count = bag, slot, itemID, link, count or 1
				entry.empty = false
			entry.texture, entry.quality, entry.locked, entry.filtered, entry.quest = texture, quality, locked, filtered, isQuest
			entry.category = ns.CategoryOf(bag, slot, itemID, quality, isQuest, not live, lootable, link)
			entry.lname = (link and link:match('%[(.-)%]') or ''):lower()
		elseif live and ns.db.showEmpty then
			-- An empty slot is a button too (an item can be dropped into it), in its place.
			n = n + 1
			local entry = list[n]
			if not entry then
				entry = {}
				list[n] = entry
			end
			entry.bag, entry.slot, entry.itemID, entry.link, entry.count = bag, slot, 0, nil, 0
			entry.texture, entry.quality, entry.locked, entry.filtered, entry.quest = nil, -2, false, false, false
			entry.empty, entry.lname = true, ''
			entry.category = bag == REAGENT and 'reagent' or 'inventory'
		end
	end
	for i = n + 1, list.n do
		list[i] = nil -- (the entries of the slots that emptied are dropped; the next scans make new ones)
	end
	list.n = n
end

local function Wipe(t)
	for i = #t, 1, -1 do
		t[i] = nil
	end
end

--- Brings a view up to date: reads the bags that changed, and makes the sections. Returns true if anything was read.
function ns.Refresh(view)
	local changed = false
	local scanned = view.scanned
	if not scanned then
		scanned = {}
		view.scanned = scanned
	end
	for bag in pairs(scanned) do
		scanned[bag] = nil
	end
	for _, bag in ipairs(view.bags) do
		if view.dirty[bag] or not view.entries[bag] then
			view.dirty[bag] = nil
			;(view.offline and ns.ScanOffline or ScanBag)(view, bag)
			scanned[bag] = true
			changed = true
		end
	end
	if not changed and not view.regroup then
		return false
	end
	view.regroup = nil
	local sections = view.sections
	local filled = view.filled
	if not filled then
		filled = {}
		view.filled = filled
	end
	for _, category in ipairs(ns.SECTIONS) do
		local key = category.key
		sections[key] = sections[key] or {}
		Wipe(sections[key])
		filled[key] = 0
	end
	for key in pairs(sections) do
		if not ns.liveKeys[key] then
			sections[key] = nil -- (a section that was removed, or the section of a set that is gone)
		end
	end
	for _, bag in ipairs(view.bags) do
		local list = view.entries[bag]
		for i = 1, list.n do
			local entry = list[i]
			if not sections[entry.category] then
				entry.category = 'inventory'
			end
			local section = sections[entry.category]
			section[#section + 1] = entry
			if not entry.empty then
				filled[entry.category] = filled[entry.category] + 1
			end
		end
	end
	for _, category in ipairs(ns.SECTIONS) do
		local section = sections[category.key]
		if #section > 1 then
			local mode = ns.SectionSort(category.key)
			if mode == 'name' then
				table.sort(section, ByName)
			elseif mode ~= 'none' then
				for _, entry in ipairs(section) do
					entry.level = not entry.empty and ns.ItemLevel(entry.link, entry.itemID) or 0
				end
				table.sort(section, ByLevel)
			end -- ('none': the order of the slots, as they were read)
		end
	end
	return true
end

-- Events ------------------------------------------------------------------------------------------

local updater = CreateFrame('Frame') -- (shown when something changed: one update on the next frame, then it hides itself)
updater:Hide()
ns.updater = updater -- (for the simulator)

local function Update()
	for _, view in pairs(ns.views) do
		if view.window and view.window:IsShown() then
			ns.UpdateView(view) -- (Frame.lua: reads, lays out, paints)
		end
	end
end

updater:SetScript('OnUpdate', function(self)
	self:Hide()
	Update()
end)

--- Marks a bag (or, with nil, all of them) as changed, in the views that have it.
function ns.MarkDirty(bag)
	for _, view in pairs(ns.views) do
		if bag == nil then
			for _, id in ipairs(view.bags) do
				view.dirty[id] = true
			end
		else
			for _, id in ipairs(view.bags) do
				if id == bag then
					view.dirty[bag] = true
				end
			end
		end
	end
	updater:Show()
end

--- The order of the sections or what is in them changed (an assignment, a section switched off): sort again.
function ns.Regroup()
	ns.MarkDirty() -- (the category is decided when a bag is read)
end

local events = CreateFrame('Frame')
for _, event in ipairs({ 'BAG_UPDATE', 'PLAYERBANKSLOTS_CHANGED', 'PLAYERBANKBAGSLOTS_CHANGED', 'PLAYERREAGENTBANKSLOTS_CHANGED',
	'REAGENTBANK_PURCHASED', 'INVENTORY_SEARCH_UPDATE', 'GET_ITEM_INFO_RECEIVED', 'QUEST_ACCEPTED', 'QUEST_REMOVED',
	'ITEM_LOCK_CHANGED', 'BAG_UPDATE_COOLDOWN', 'EQUIPMENT_SETS_CHANGED', 'TRANSMOG_COLLECTION_UPDATED' }) do
	events:RegisterEvent(event)
end
events:SetScript('OnEvent', function(_, event, a, b)
	if event == 'BAG_UPDATE' then
		ns.ForgetScan(a) -- (what the tooltips said about the items of that bag)
		ns.MarkDirty(a)
	elseif event == 'PLAYERBANKSLOTS_CHANGED' then
		ns.ForgetScan(BANK)
		ns.MarkDirty(BANK)
	elseif event == 'PLAYERBANKBAGSLOTS_CHANGED' then
		for bag = NUM_BAGS + 1, NUM_BAGS + NUM_BANK do
			ns.MarkDirty(bag)
		end
	elseif event == 'PLAYERREAGENTBANKSLOTS_CHANGED' or event == 'REAGENTBANK_PURCHASED' then
		ns.MarkDirty(REAGENT)
	elseif event == 'TRANSMOG_COLLECTION_UPDATED' then
		ns.ForgetScan()
		ns.MarkDirty()
	elseif event == 'EQUIPMENT_SETS_CHANGED' then
		ns.BuildSections() -- (a set was made, renamed, deleted or changed: its section, and what is in it)
		ns.MarkDirty()
	elseif event == 'ITEM_LOCK_CHANGED' then
		ns.MarkDirty(a) -- (a: the bag; the lock is read with the item)
	elseif event == 'BAG_UPDATE_COOLDOWN' then
		if ns.PaintCooldowns then
			ns.PaintCooldowns()
		end
	elseif event == 'GET_ITEM_INFO_RECEIVED' then
		if ns.waitingForInfo then
			ns.waitingForInfo = nil
			ns.MarkDirty()
		end
	else
		ns.MarkDirty() -- search, quests: what is shown or where it goes may have changed
	end
end)

--- The bags and the bank are read when their window opens.
function ns.Open(view)
	ns.BuildSections()
	view.regroup = true
	for _, bag in ipairs(view.bags) do
		view.dirty[bag] = true
	end
end
