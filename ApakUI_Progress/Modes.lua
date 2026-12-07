--[[ What a progress bar can show: experience, reputation, honor, artifact power.

Each mode has `active()` (is there something to show now: used by the bar that switches by itself) and `read(out)`,
which fills the one table the bar gives it: value, max, bonus (a number: rested experience, honor bonus, artifact
points to spend), bonusFill (does the bonus also fill the bar: not the artifact points), note (a text in brackets:
the standing), label, color and bonusColor ({ r, g, b, a }).
Nothing is made new in a read: the same table is reused every time. --]]

local _, ns = ...

local Modes = {}
ns.Modes = Modes

local FRIEND_COLOR = 5      -- the colour of a friendship bar (the game's list of standing colours)
local MAX_RANK_POINTS = 200 -- more artifact ranks than this in one read is a bug, not a player

local function Colors()
	return ns.db.colors
end

-- Experience ----------------------------------------------------------------------
Modes.xp = {
	active = function()
		return false -- the one a bar falls back to
	end,
	read = function(out)
		out.label, out.note, out.bonusFill, out.empty = _G.XP, nil, true, false
		out.value, out.max, out.bonus = UnitXP('player'), UnitXPMax('player'), GetXPExhaustion() or 0
		out.color, out.bonusColor = Colors().xp, Colors().xpBonus
	end,
}

-- Reputation (the watched faction) ----------------------------------------------------
Modes.reputation = {
	active = function()
		return GetWatchedFactionInfo() ~= nil
	end,
	read = function(out)
		out.bonus, out.bonusColor, out.note, out.bonusFill, out.empty = 0, nil, nil, false, false
		local name, reaction, min, max, value, factionID = GetWatchedFactionInfo()
		local colors = _G.FACTION_BAR_COLORS
		if not name then
			out.label, out.value, out.max, out.color, out.empty = _G.REPUTATION, 0, 1, colors[1], true
			return
		end
		local reputation = _G.C_Reputation
		if reputation and reputation.IsFactionParagon and reputation.IsFactionParagon(factionID) then
			local current, threshold = reputation.GetFactionParagonInfo(factionID)
			min, max, value, reaction = 0, threshold, current, #colors
			out.note = _G.REPUTATION_PARAGON or 'Paragon'
		else
			local friend, friendRep, _, _, _, _, friendLevel, friendThreshold, nextThreshold = GetFriendshipReputation(factionID)
			if friend then
				if nextThreshold then
					min, max, value = friendThreshold, nextThreshold, friendRep
				else
					min, max, value = 0, 1, 1 -- the top rank: a full bar
				end
				reaction, out.note = FRIEND_COLOR, friendLevel
			else
				out.note = _G['FACTION_STANDING_LABEL' .. reaction]
			end
		end
		max = math.max(max - min, 1)
		out.label, out.max, out.value = name, max, (value - min) % max -- (a paragon bar starts again after each reward)
		out.color = colors[reaction] or colors[1]
	end,
}

-- Honor ------------------------------------------------------------------------------
Modes.honor = {
	active = function()
		return (IsWatchingHonorAsXP and IsWatchingHonorAsXP()) or InActiveBattlefield()
	end,
	read = function(out)
		out.label, out.note, out.bonusFill, out.empty = _G.HONOR, nil, true, false
		out.value, out.max, out.bonus = UnitHonor('player') or 0, UnitHonorMax('player') or 1, GetHonorExhaustion() or 0
		out.color, out.bonusColor = Colors().honor, Colors().honorBonus
	end,
}

-- Artifact power: the bar shows the progress to the next point; the points that can be spent are the "bonus" ----------
Modes.artifact = {
	active = function()
		return HasArtifactEquipped()
	end,
	read = function(out)
		out.label, out.note, out.bonusColor, out.color, out.bonusFill = _G.ARTIFACT_POWER, nil, nil, Colors().artifact, false
		out.empty = not HasArtifactEquipped() -- (nothing equipped: the name only)
		if out.empty then
			out.value, out.max, out.bonus = 0, 1, 0
			return
		end
		local _, _, _, _, xp, spent, _, _, _, _, _, _, tier = C_ArtifactUI.GetEquippedArtifactInfo()
		local cost = C_ArtifactUI.GetCostForPointAtRank
		local available, next = 0, cost(spent, tier) or 0
		while next > 0 and xp >= next and available < MAX_RANK_POINTS do
			xp = xp - next
			available = available + 1
			next = cost(spent + available, tier) or 0
		end
		out.value, out.max, out.bonus = xp, next, available
	end,
}
