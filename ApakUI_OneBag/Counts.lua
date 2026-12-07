-- (A copy of ApakUI_Bags/Counts.lua: the two bag modules are never loaded together, so the code is not twice in memory. Keep them the same.)
--[[ The totals of an item across the characters (of this realm, or of all realms: `db.allRealms`), in item tooltips:

	Total: 150
	Name 30 (bank)
	Name 35 (1 worn, 19 inv, 15 bank)
	Guild name (guild bank): 30

Where the numbers come from: what this character wears and has in its bags is looked at slot by slot, its bank is asked of
the game (GetItemCount); the others are counted from what they wore and saved when their bags / bank were open (`store.bags`, `store.bank`: see Bank.lua), their void storage and the
guild bank tabs they visited (saved here, when those windows load their items). The guild bank is a guild's, not a character's:
it has ONE line of its own, and is NOT added to a character's number nor to the total. A count is built only when a tooltip asks for it
after something changed. --]]

local _, ns = ...
local store = ns.store
store.void, store.guilds = store.void or {}, store.guilds or {}

local index, dirty = nil, true

--- Whether a character ("Name - Realm") counts in the tooltips: every one, or only those of this realm.
local function Counted(key)
	if ns.db and ns.db.allRealms then
		return true
	end
	return key:match('^.- %- (.+)$') == ns.CharKey():match('^.- %- (.+)$')
end

local function ItemOf(link)
	return link and tonumber(link:match('item:(%d+)'))
end

--- Something that the counts are built from changed (a saved bag, a void or guild bank read).
function ns.CountsChanged()
	dirty = true
end

--- What is worn: saved with the bags (bag -2), the way the others are ("count|link" by slot).
function ns.SaveEquipped()
	local data = {}
	for slot = 1, 19 do
		local link = GetInventoryItemLink('player', slot)
		if link then
			data[slot] = '1|' .. link
		end
	end
	local key = ns.CharKey()
	store.bags[key] = store.bags[key] or {}
	store.bags[key][-2] = data
end

local function Info()
	local key = ns.CharKey()
	local info = store.chars[key]
	if not info then
		info = {}
		store.chars[key] = info
	end
	info.class = select(2, UnitClass('player'))
	info.guild = GetGuildInfo('player') or info.guild
	return info
end

local function SaveVoid()
	if not GetVoidItemInfo then
		return
	end
	local items = {}
	for tab = 1, VOID_STORAGE_PAGES or 2 do
		for slot = 1, VOID_STORAGE_MAX or 80 do
			local itemID = GetVoidItemInfo(tab, slot)
			if itemID then
				items[itemID] = (items[itemID] or 0) + 1
			end
		end
	end
	store.void[ns.CharKey()] = items
	Info()
	dirty = true
end

local function SaveGuild()
	local name = GetGuildInfo('player')
	local tab = GetCurrentGuildBankTab and GetCurrentGuildBankTab()
	if not (name and tab and GetGuildBankItemLink) then
		return
	end
	local items = {}
	for slot = 1, MAX_GUILDBANK_SLOTS_PER_TAB or 98 do
		local itemID = ItemOf(GetGuildBankItemLink(tab, slot))
		if itemID then
			local _, count = GetGuildBankItemInfo(tab, slot)
			items[itemID] = (items[itemID] or 0) + (count or 1)
		end
	end
	local guild = store.guilds[name]
	if not guild then
		guild = { tabs = {} }
		store.guilds[name] = guild
	end
	guild.tabs[tab] = items
	Info()
	dirty = true
end

local events = CreateFrame('Frame')
for _, event in ipairs({ 'VOID_STORAGE_CONTENTS_UPDATE', 'VOID_TRANSFER_DONE', 'GUILDBANKBAGSLOTS_CHANGED', 'PLAYER_LOGOUT', 'PLAYER_MONEY', 'PLAYER_ENTERING_WORLD' }) do
	events:RegisterEvent(event)
end
events:SetScript('OnEvent', function(_, event)
	if event == 'GUILDBANKBAGSLOTS_CHANGED' then
		SaveGuild()
	elseif event == 'PLAYER_LOGOUT' then
		ns.SaveEquipped()
		local money = GetMoney()
		local info = Info()
		if money and money > 0 then -- (the game can report 0 while logging out: that must never overwrite the real value)
			info.money = money
		end
	elseif event == 'PLAYER_MONEY' or event == 'PLAYER_ENTERING_WORLD' then
		ns.SaveMoney() -- (the gold of every character is kept up to date, whatever window is open: the gold tooltip adds them up)
	else
		SaveVoid()
	end
end)

-- The count -----------------------------------------------------------------------------------------------------------

--- Builds, for every item that is anywhere, where the other characters (and the guilds) hold it.
local function Build()
	index = {}
	local function Entry(itemID)
		local entry = index[itemID]
		if not entry then
			entry = { chars = {}, guilds = {} }
			index[itemID] = entry
		end
		return entry
	end
	local function Add(itemID, key, kind, n)
		local chars = Entry(itemID).chars
		chars[key] = chars[key] or {}
		chars[key][kind] = (chars[key][kind] or 0) + n
	end
	local function Packed(key, bags, test, kind)
		for bag, slots in pairs(bags) do
			if test(bag) then
				for _, packed in pairs(slots) do
					local count, link = packed:match('^(%d+)|(.+)$')
					local itemID = ItemOf(link)
					if itemID then
						Add(itemID, key, kind, tonumber(count))
					end
				end
			end
		end
	end
	for key, bags in pairs(store.bags) do
		Packed(key, bags, function(bag)
			return bag >= 0 and bag <= 4
		end, 'inv')
		Packed(key, bags, function(bag)
			return bag == -2 -- (what is worn: see ns.SaveEquipped)
		end, 'worn')
	end
	for key, bags in pairs(store.bank) do
		Packed(key, bags, function()
			return true
		end, 'bank')
	end
	for key, items in pairs(store.void) do
		for itemID, n in pairs(items) do
			Add(itemID, key, 'void', n)
		end
	end
	for name, guild in pairs(store.guilds) do
		for _, items in pairs(guild.tabs or {}) do
			for itemID, n in pairs(items) do
				local guilds = Entry(itemID).guilds
				guilds[name] = (guilds[name] or 0) + n
			end
		end
	end
	dirty = false
end

local PARTS = { { 'worn', 'worn' }, { 'inv', 'inv' }, { 'bank', 'bank' }, { 'void', 'void' } }

--- This character as it is now: how many of the item it wears and how many are in its bags.
local function Here(itemID)
	local worn, inv = 0, 0
	for slot = 1, 19 do
		if ItemOf(GetInventoryItemLink('player', slot)) == itemID then
			worn = worn + 1
		end
	end
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, GetContainerNumSlots(bag) do
			if GetContainerItemID(bag, slot) == itemID then
				local _, count = GetContainerItemInfo(bag, slot)
				inv = inv + (count or 1)
			end
		end
	end
	return worn, inv
end

--- "Name 65 (20 inv, 15 bank)" (the name in its class colour); the second result: how many places.
local function Text(name, realm, counts, myRealm, color)
	local total, parts = 0, {}
	for _, part in ipairs(PARTS) do
		local n = counts[part[1]]
		if n and n > 0 then
			total = total + n
			parts[#parts + 1] = { n, part[2] }
		end
	end
	local detail
	if #parts == 1 then
		detail = parts[1][2]
	else
		local list = {}
		for i, part in ipairs(parts) do
			list[i] = part[1] .. ' ' .. part[2]
		end
		detail = table.concat(list, ', ')
	end
	local who = name
	if color then
		who = string.format('|cff%02x%02x%02x', math.floor(color.r * 255 + 0.5), math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5)) .. name .. '|r'
	end
	if realm ~= myRealm then
		who = who .. '|cffe0e0e0-' .. realm .. '|r'
	end
	return who .. ' |cffffffff' .. total .. '|r |cffe0e0e0(' .. (detail or '') .. ')|r', #parts -- (light grey: easy to read on the tooltip)
end

local function Show(tooltip, known)
	if tooltip.apakCounted or not (ns.db and ns.db.itemCounts) then
		return
	end
	local link = known
	if not link then
		link = select(2, tooltip:GetItem())
	end
	local itemID = ItemOf(link)
	if not itemID then
		return
	end
	if dirty or not index then
		Build()
	end
	local entry = index[itemID] or { chars = {}, guilds = {} }
	local me = ns.CharKey()
	local _, myRealm = me:match('^(.-) %- (.+)$')
	-- Who holds it: this character (as the game says now), the others as they saved it.
	local who = {}
	local worn, inv = Here(itemID)
	local bank = math.max(0, (GetItemCount(itemID, true) or 0) - (GetItemCount(itemID) or 0)) -- (the difference is the bank alone)
	who[me] = { worn = worn, inv = inv, bank = bank, void = entry.chars[me] and entry.chars[me].void }
	for key, counts in pairs(entry.chars) do
		if key ~= me and Counted(key) then
			who[key] = counts
		end
	end
	local total = 0
	local rows, many = {}, false
	for key, counts in pairs(who) do
		local sum = (counts.worn or 0) + (counts.inv or 0) + (counts.bank or 0) + (counts.void or 0)
		total = total + sum
		local name, realm = key:match('^(.-) %- (.+)$')
		local info = store.chars[key]
		local color = info and info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
		local text, parts = Text(name, realm, counts, myRealm, color)
		if parts > 0 then
			rows[#rows + 1] = { key = key, text = text, sum = sum }
			many = many or parts > 1
		end
	end
	-- The guild banks: ONE line per guild (not one per member), for the guilds of the characters that count.
	local guilds, listed = {}, {}
	local function Guild(name)
		local n = name and not listed[name] and entry.guilds[name]
		if n and n > 0 then
			listed[name] = true
			guilds[#guilds + 1] = { name = name, n = n }
		end
	end
	Guild(GetGuildInfo('player'))
	for key, info in pairs(store.chars) do
		if key ~= me and Counted(key) then
			Guild(info.guild)
		end
	end
	if #guilds == 0 and (#rows == 0 or (#rows == 1 and rows[1].key == me and not many)) then
		return -- (only here, in one place: nothing to add)
	end
	table.sort(rows, function(a, b)
		if (a.key == me) ~= (b.key == me) then
			return a.key == me
		end
		return a.sum > b.sum
	end)
	table.sort(guilds, function(a, b)
		return a.n > b.n
	end)
	tooltip:AddLine(' ')
	tooltip:AddLine('|cffffd100Total:|r |cffffffff' .. total .. '|r')
	for _, row in ipairs(rows) do
		tooltip:AddLine(row.text)
	end
	for _, guild in ipairs(guilds) do
		tooltip:AddLine('|cff40ff40' .. guild.name .. '|r |cffe0e0e0(guild bank):|r |cffffffff' .. guild.n .. '|r')
	end
	tooltip.apakCounted = true
	tooltip:Show() -- (it grows to fit the lines)
end

ns.ShowCounts = Show -- (for the simulator)

-- The crafting window and the quest rewards fill the tooltip in their own way, where the tooltip itself may not know the item
-- link: the game is asked for it, after the tooltip is filled. (`apakCounted` keeps the lines from being added twice.)
local SOURCES = {
	SetRecipeReagentItem = function(recipeID, index)
		return C_TradeSkillUI and C_TradeSkillUI.GetRecipeReagentItemLink(recipeID, index)
	end,
	SetRecipeResultItem = function(recipeID)
		return C_TradeSkillUI and C_TradeSkillUI.GetRecipeItemLink(recipeID)
	end,
	SetQuestItem = function(kind, index)
		return GetQuestItemLink and GetQuestItemLink(kind, index)
	end,
	SetQuestLogItem = function(kind, index)
		return GetQuestLogItemLink and GetQuestLogItemLink(kind, index)
	end,
}
for method, source in pairs(SOURCES) do
	if hooksecurefunc and GameTooltip and GameTooltip[method] then
		hooksecurefunc(GameTooltip, method, function(tooltip, ...)
			local link = source(...)
			if link then
				Show(tooltip, link)
			end
		end)
	end
end

for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
	if tooltip and tooltip.HookScript then
		tooltip:HookScript('OnTooltipSetItem', Show)
		tooltip:HookScript('OnTooltipCleared', function(self)
			self.apakCounted = nil
		end)
	end
end

-- The gold of all the characters ------------------------------------------------------------------------------------

--- The money of this character is kept up to date (any time it changes, whatever window is open).
function ns.SaveMoney()
	local key = ns.CharKey()
	store.chars[key] = store.chars[key] or {}
	store.chars[key].money = GetMoney()
	store.chars[key].class = store.chars[key].class or select(2, UnitClass("player"))
end

local function Coins(money)
	money = math.floor(money or 0)
	return string.format('|cffffffff%d|r|cffffd700g|r |cffffffff%d|r|cffc7c7cfs|r |cffffffff%d|r|cffeda55fc|r',
		math.floor(money / 10000), math.floor(money / 100) % 100, money % 100)
end

--- The lines of the gold tooltip: this realm with its total and its characters; with `db.allRealms`, every realm (this
-- one first) and then the total of all.
function ns.MoneyLines()
	local me = ns.CharKey()
	ns.SaveMoney()
	local _, myRealm = me:match('^(.-) %- (.+)$')
	local byRealm, realms, all = {}, {}, 0
	for key, info in pairs(store.chars) do
		local name, realm = key:match('^(.-) %- (.+)$')
		if name and info.money and Counted(key) then
			if not byRealm[realm] then
				byRealm[realm] = { total = 0, list = {} }
				realms[#realms + 1] = realm
			end
			local entry = byRealm[realm]
			entry.total = entry.total + info.money
			entry.list[#entry.list + 1] = { name = name, money = info.money, class = info.class }
			all = all + info.money
		end
	end
	table.sort(realms, function(a, b)
		if (a == myRealm) ~= (b == myRealm) then
			return a == myRealm
		end
		return a < b
	end)
	local lines = {}
	for _, realm in ipairs(realms) do
		local entry = byRealm[realm]
		lines[#lines + 1] = '|cffffd100' .. realm .. ':|r ' .. Coins(entry.total)
		table.sort(entry.list, function(a, b)
			return a.money > b.money
		end)
		for _, character in ipairs(entry.list) do
			local color = character.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[character.class]
			local name = character.name
			if color then
				name = string.format('|cff%02x%02x%02x', math.floor(color.r * 255 + 0.5), math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5)) .. name .. '|r'
			end
			lines[#lines + 1] = name .. ' ' .. Coins(character.money)
		end
	end
	if ns.db and ns.db.allRealms then
		lines[#lines + 1] = '|cffffd100Total ALL:|r ' .. Coins(all)
	end
	return lines
end

--- The tooltip on the gold of the window.
function ns.ShowMoneyTooltip(owner)
	GameTooltip:SetOwner(owner, 'ANCHOR_TOPRIGHT')
	local lines = ns.MoneyLines()
	GameTooltip:SetText(lines[1])
	for i = 2, #lines do
		GameTooltip:AddLine(lines[i])
	end
	GameTooltip:Show()
end
