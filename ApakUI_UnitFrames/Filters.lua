--[[ Aura Filters (/apaui > Units > Aura Filters), asked first by every buff and
debuff filter of every frame:
  blacklist: never show these spells (wins over a whitelist)
  whitelist: a frame that has a whitelist (with spells in it) shows ONLY those spells. They are still subject to the frame's
             own caster filter ("My buffs", "Only my debuffs"): a whitelisted blessing from another paladin is hidden when
             only mine are wanted. A frame without a whitelist shows what its own filter says.
  "ignore buffs / debuffs without duration": hide permanent ones (a whitelisted spell is not hidden by it)
Each list says which frames it is for. The lists are folded into one quick
lookup per frame whenever they change, so checking an aura costs two table
reads.
--]]

local _, ns = ...
local Core = ApakUI

local compiled = {} -- [frame key] = { white = { [spellID] = true }, black = { ... }, hasWhite = true when a whitelist has spells }

local function Fold(lists, kind)
	for _, list in pairs(lists) do
		for key, on in pairs(list.frames or {}) do
			if on then
				compiled[key] = compiled[key] or { white = {}, black = {} }
				for spellID in pairs(list.spells or {}) do
					compiled[key][kind][spellID] = true
					if kind == 'white' then
						compiled[key].hasWhite = true
					end
				end
			end
		end
	end
end

--- Reads the lists again and redraws every frame's auras (works in combat:
-- auras are not secure).
function ns.UpdateAuraFilters()
	wipe(compiled)
	local filters = ns.db.auraFilters
	Fold(filters.whitelists, 'white')
	Fold(filters.blacklists, 'black')
	for _, frame in pairs(ns.Frames) do
		for _, element in ipairs({ frame.Buffs or false, frame.Debuffs or false }) do
			if element and element.ForceUpdate and frame.unit and UnitExists(frame.unit) then
				element:ForceUpdate()
			end
		end
	end
end

--- false = hide, true = on a whitelist of the frame (the frame's own caster filter still applies), nil = the lists say nothing:
-- the frame's own filter decides. (A frame with a whitelist hides everything that is not on it.)
-- The second result of a hide says why: 'black' (a blacklist), 'only' (not on the frame's whitelist), 'duration'.
function ns.AuraVerdict(frame, spellID, duration, isDebuff)
	local lists = compiled[frame.apakKey]
	if lists and spellID then
		if lists.black[spellID] then
			return false, 'black'
		end
		if lists.white[spellID] then
			return true
		end
		if lists.hasWhite then
			return false, 'only'
		end
	elseif lists and lists.hasWhite then
		return false, 'only'
	end
	local filters = ns.db.auraFilters
	if (duration or 0) == 0 and (isDebuff and filters.noDurationDebuffs or not isDebuff and filters.noDurationBuffs) then
		return false, 'duration'
	end
	return nil
end

ns.UpdateAuraFilters()
-- Another profile has its own lists (runs after the frames re-read their settings).
Core:OnProfileChanged(ns.UpdateAuraFilters)
