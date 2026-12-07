--[[ What each character holds, kept in the account (the same place and format as ApakUI Bags uses: `ApakUIDB.bags`), so the
item totals of Counts.lua can see every character, whichever of the two bag modules it used.
  store.bags[key][bag][slot] = "count|link"   (the bags and what is worn: bag -2)
  store.bank[key][bag][slot] = "count|link"   (written while you are at the bank)
  store.chars[key] = { class, money, guild }
`key` is "Name - Realm". --]]

local _, ns = ...
local Core = ApakUI

local store = Core.db.bags
if not store then
	store = {}
	Core.db.bags = store
end
store.bags, store.bank, store.chars = store.bags or {}, store.bank or {}, store.chars or {}
store.sizes = store.sizes or {} -- store.sizes[key][bag] = how many slots the bag had (OneBag: to show a saved bag with its empty slots)
ns.store = store

function ns.CharKey()
	return UnitName('player') .. ' - ' .. GetRealmName()
end

--- The saved copy of a character's bags (`all` is store.bags or store.bank).
function ns.SavedOf(all)
	local key = ns.CharKey()
	local saved = all[key]
	if not saved then
		saved = {}
		all[key] = saved
	end
	return saved
end

--- Who this character is (class, gold, guild): the totals and the gold tooltip use it.
function ns.SaveInfo()
	local key = ns.CharKey()
	local info = store.chars[key]
	if not info then
		info = {}
		store.chars[key] = info
	end
	info.class = select(2, UnitClass('player'))
	info.money = GetMoney()
	info.guild = GetGuildInfo('player') or info.guild
end
