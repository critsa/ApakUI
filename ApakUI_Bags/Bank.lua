--[[ The bank window: the bank, its bags and the reagent bank, as sections like the bags.

At the bank the buttons are the game's own. Away from it the window can still show what the bank held the last time (it
is kept per character, while you are at the bank): those are plain buttons with the item's picture and tooltip, and
nothing can be moved. Only what changed is written down again: a bag that was read again replaces its saved copy. --]]

local _, ns = ...

local views = ns.views
local bank = views.bank
local store = ns.store
local QUESTION = [[Interface\Icons\INV_Misc_QuestionMark]]
local BANK_BAG_FIRST = (NUM_BAG_SLOTS or 4) + 1
local PAD = ns.CHROME.pad

local function CharKey()
	return UnitName('player') .. ' - ' .. GetRealmName()
end
ns.CharKey = CharKey

--- The name of the character a window shows (key: "Name - Realm").
function ns.OfflineName(view)
	local key = view and view.char
	return key and key:match('^(.-) %- ') or UnitName('player')
end

-- What a view saved for a character: bags in `store.bags`, the bank in `store.bank`, by "Name - Realm".
local function Saved(view, key)
	local all = view.name == 'bags' and store.bags or store.bank
	key = key or view.char or CharKey()
	local saved = all[key]
	if not saved then
		saved = {}
		all[key] = saved
	end
	return saved
end

--- The title of a window: the character it shows (a click on it lists the other characters).
function ns.RefreshTitle(view)
	local title = view.window.title
	if view.name == 'bags' then
		title:SetText(ns.OfflineName(view))
	elseif view.offline then
		title:SetText(ns.OfflineName(view) .. "'s bank")
	else
		title:SetText('Bank')
	end
end

-- Reading the saved bank ---------------------------------------------------------------------------------------------

--- Fills a bag's entries from the saved copy (the same entry tables as a live read; see Data.lua).
function ns.ScanOffline(view, bag)
	local list = view.entries[bag]
	if not list then
		list = { n = 0 }
		view.entries[bag] = list
	end
	local data = Saved(view)[bag]
	local n = 0
	if data then
		for slot, packed in pairs(data) do
			local count, link = packed:match('^(%d+)|(.+)$')
			local itemID = link and (tonumber(link:match('item:(%d+)')) or (link:find('Hkeystone:', 1, true) and 138019)) -- (a Mythic Keystone's link has no `item:` number)
			if itemID then
				n = n + 1
				local entry = list[n]
				if not entry then
					entry = {}
					list[n] = entry
				end
				local name, _, quality, _, _, _, _, _, _, texture = GetItemInfo(link:find('Hkeystone:', 1, true) and itemID or link)
				if not name then
					ns.waitingForInfo = true -- (shown again when the game has the item's data)
					quality, texture = 1, QUESTION
				end
				entry.bag, entry.slot, entry.itemID, entry.link, entry.count = bag, slot, itemID, link, tonumber(count)
				entry.texture, entry.quality, entry.locked, entry.filtered, entry.quest = texture, quality, false, false, false
				entry.category = ns.CategoryOf(bag, slot, itemID, quality, false, true)
				entry.lname = (link:match('%[(.-)%]') or ''):lower()
			end
		end
	end
	for i = n + 1, list.n do
		list[i] = nil
	end
	list.n = n
end

--- Writes down the bags of a window that were read (live): one text per item, "count|link". The character too (the list).
function ns.SaveBank(view)
	local saved = Saved(view, CharKey())
	local info = store.chars[CharKey()]
	if not info then
		info = {}
		store.chars[CharKey()] = info
	end
	info.class = select(2, UnitClass('player'))
	info.money = GetMoney()
	info.guild = GetGuildInfo('player') or info.guild
	if view.name == 'bags' then
		ns.SaveEquipped() -- (what is worn counts as in the bags)
	end
	ns.CountsChanged()
	for bag in pairs(view.scanned) do
		local list = view.entries[bag]
		local data = {}
		for i = 1, list.n do
			local entry = list[i]
			if entry.link then
				data[entry.slot] = entry.count .. '|' .. entry.link
			end
		end
		saved[bag] = data
	end
end

-- Live or from afar ------------------------------------------------------------------------------------------------

--- Switches a window between the real thing and a saved one (everything of the other kind is let go).
-- `force`: even when the mode is the same (another character's saved bags).
local function SetMode(view, offline, force)
	offline = offline and true or false
	if (view.offline and true or false) == offline and not force then
		return
	end
	for _, button in ipairs(view.shown or {}) do
		button:Hide()
		button.entry, button.inList = nil, nil
	end
	view.shown, view.entries, view.placed, view.layoutKey = {}, {}, {}, nil
	view.offline = offline
	ns.RefreshTitle(view)
	if view.window.bagRow then
		view.window.bagRow:SetShown(not offline)
	end
	view.relayout = true
	ns.MarkDirty()
end

--- Shows the saved bags (or bank) of another character in a window, read only; nil: this character again.
function ns.SetViewChar(view, key)
	if key == ns.CharKey() then
		key = nil
	end
	if view.char == key then
		return
	end
	view.char = key
	SetMode(view, key ~= nil or (view == bank and not ns.atBank), true)
end

local window = ns.NewWindow(bank, 'ApakUIBagsBank', 'Bank')
bank.window = window
window.arrange:Hide() -- (the bank follows the sections of the bags: there is nothing to arrange here)
bank.offline = true
ns.PlaceWindow(bank)

-- The row of the bank's own bags, and the buttons for what the bank can buy. The bag buttons are the game's (they are
-- only moved into this window); we ask the game's own prompts for the purchases.
local row = CreateFrame('Frame', nil, window)
row:SetSize(7 * 26, 24)
row:SetPoint('BOTTOMRIGHT', -PAD, 8)
window.bagRow = row
for i = 1, NUM_BANKBAGSLOTS or 7 do
	local slot = _G['BankFrameBag' .. i]
	if slot then
		slot:SetParent(row)
		slot:ClearAllPoints()
		slot:SetPoint('LEFT', row, 'LEFT', (i - 1) * 26, 0)
		slot:SetScale(0.7)
	end
end
-- (The game's own bank bag buttons stay in this hidden row: the Bank Bags window of BagTools.lua shows the slots, and
-- buying a slot is done there by clicking a slot that is not bought yet.)
row:Hide()
window.bagRow = nil
window.reagents = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
window.reagents:SetSize(110, 20)
window.reagents:SetPoint('LEFT', window.free, 'RIGHT', 10, 0)
window.reagents:SetScript('OnClick', function()
	if IsReagentBankUnlocked and not IsReagentBankUnlocked() then
		StaticPopup_Show('CONFIRM_BUY_REAGENTBANK_TAB')
	else
		DepositReagentBank()
	end
end)

-- The order of the reagent bank's items: the same pop-up as the Sort button of a section (Layout.lua). The reagent bank
-- is only in this window, which is not arranged, so its button is down here. (Only the order shown: nothing is moved.)
window.reagentSort = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
window.reagentSort:SetSize(110, 20)
window.reagentSort:SetText('Sort reagents >')
window.reagentSort:SetScript('OnClick', function(self)
	ns.OpenSortMenu(self, 'reagent')
end)

--- What the buttons of the window say now.
local function Buttons()
	local live = not bank.offline
	local list = bank.sections.reagent
	window.reagentSort:SetShown(list ~= nil and #list > 0)
	window.reagentSort:ClearAllPoints()
	if live then
		window.reagentSort:SetPoint('LEFT', window.reagents, 'RIGHT', 4, 0)
	else
		window.reagentSort:SetPoint('LEFT', window.free, 'RIGHT', 10, 0) -- (no Deposit button from afar)
	end
	window.reagents:SetShown(live)
	if live then
		local unlocked = IsReagentBankUnlocked and IsReagentBankUnlocked()
		window.reagents:SetText(unlocked and 'Deposit reagents' or 'Buy reagent bank')
	end
end

-- Opening, closing ---------------------------------------------------------------------------------------------------

hooksecurefunc(ns, 'UpdateView', function(view)
	if view == bank then
		Buttons()
	end
	if not view.offline and view.scanned and next(view.scanned) then
		ns.SaveBank(view) -- (the bags too: what the character list shows)
	end
end)

--- The bank interaction started: the window shows the real bank.
function ns.BankOpened()
	ns.atBank = true
	ns.bankWanted = true
	bank.char = nil
	SetMode(bank, false)
	ns.MarkDirty()
end

--- It ended: a window that is still open goes on showing the saved bank.
function ns.BankClosed()
	ns.atBank = false
	if ns.bankWanted and not ns.unlocked then
		ns.bankWanted = false
	end
	SetMode(bank, true)
end

--- The Bank button of the bags window: look at the saved bank (or close it).
function ns.ToggleBank()
	if window:IsShown() then
		ns.CloseWindow(bank)
	else
		ns.bankWanted = true
		if not ns.atBank then
			SetMode(bank, true)
		end
		ns.Sync()
	end
end
