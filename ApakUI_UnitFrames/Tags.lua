--[[ Text formats from the mockup (Frames 22, "default for us"):
  name line    "Lvl Name - #"   level only when not max (players), name, raid group
  health line  "Current | Percent"   (also: full, deficit, percent, hidden: `healthFormat`)
  power line   "Percent"
--]]

local _, ns = ...

local oUF = ApakUI_oUF -- (the suite's own copy of the library: folder ApakUI_oUF)
local Methods, Events = oUF.Tags.Methods, oUF.Tags.Events

oUF.Tags.SharedEvents.GROUP_ROSTER_UPDATE = true

local MANA = 0
ns.MANA = MANA

-- The game puts these on the main bar. The mockup wants mana there instead, with
-- the resource on the special bar underneath.
local MOVED_TO_SPECIAL = { INSANITY = true, MAELSTROM = true, LUNAR_POWER = true }

--- If the player's bars are swapped, returns the resource's power index and name.
function ns.SwappedPower()
	local index, token = UnitPowerType('player')
	if MOVED_TO_SPECIAL[token] and UnitPowerMax('player', MANA) > 0 and not UnitHasVehicleUI('player') then
		return index, token
	end
end

-- Specs whose resource gets the special bar in the mockup: Balance, Shadow,
-- Elemental, Enhancement.
local SPECIAL_SPECS = { [102] = true, [258] = true, [262] = true, [263] = true }

--- The special bar only appears for those specs, once a spec is really chosen.
-- Below that level the game may still report a spec, so the level is checked too.
function ns.SpecialPower()
	local index, token = ns.SwappedPower()
	if not index or UnitLevel('player') < (SHOW_SPEC_LEVEL or 10) then
		return
	end
	local spec = GetSpecialization()
	if spec and SPECIAL_SPECS[GetSpecializationInfo(spec)] then
		return index, token
	end
end

local function Percent(unit, index)
	local max = UnitPowerMax(unit, index)
	if max == 0 then
		return
	end
	return string.format('%d%%', math.floor(UnitPower(unit, index) / max * 100 + 0.5))
end

local Short -- (below)
--- The resource line. Formats: 'percent' "58%" (default), 'curpct' "12 K | 58%", 'full' "12 K / 20 K - 58%", 'cur' "12 K", 'hidden'.
function ns.PowerText(unit, index, mode)
	local max = UnitPowerMax(unit, index)
	if max == 0 then
		return
	end
	local cur = UnitPower(unit, index)
	local percent = math.floor(cur / max * 100 + 0.5)
	if mode == 'hidden' then
		return ''
	elseif mode == 'cur' then
		return Short(cur)
	elseif mode == 'curpct' then
		return string.format('%s | %d%%', Short(cur), percent)
	elseif mode == 'full' then
		return string.format('%s / %s - %d%%', Short(cur), Short(max), percent)
	end
	return percent .. '%'
end

function Short(value)
	local text, unit
	if value >= 1e9 then
		text, unit = string.format('%.1f', value / 1e9), ' B'
	elseif value >= 1e6 then
		text, unit = string.format('%.1f', value / 1e6), ' M'
	elseif value >= 1e3 then
		text, unit = string.format('%.1f', value / 1e3), ' K'
	else
		return tostring(value)
	end
	return (text:gsub('%.0$', '')) .. unit
end

--- The settings of the frame that shows `unit` (Player, Target, Boss 1-5...).
function ns.UnitDB(unit)
	local units = ns.db and ns.db.units
	return units and (units[unit] or units[(unit or ''):gsub('%d+$', '')]) or {}
end

-- First `limit` characters of a name (names can hold multi-byte letters).
local function Truncate(text, limit)
	if not limit or limit <= 0 then
		return text
	end
	local count, pos, size = 0, 1, #text
	while pos <= size do
		count = count + 1
		if count > limit then
			return text:sub(1, pos - 1)
		end
		local byte = text:byte(pos)
		pos = pos + ((byte >= 240 and 4) or (byte >= 224 and 3) or (byte >= 192 and 2) or 1)
	end
	return text
end

--- "110 Name - 2": the level is left out for players at the top level (nothing to tell),
-- the group number only in a raid. `limit` shortens the name (0 = whole).
function ns.NameLine(level, isPlayer, name, group, limit, status)
	local text = Truncate(name or '', limit)
	if status then
		text = text .. ' (' .. status .. ')'
	end
	if not (isPlayer and level >= (MAX_PLAYER_LEVEL or 110)) then
		text = (level > 0 and level or '??') .. ' ' .. text
	end
	if group then
		text = text .. ' - ' .. group
	end
	return text
end

Methods['apak:name'] = function(unit)
	local group
	if IsInRaid() and UnitInRaid(unit) then
		group = Methods.group(unit)
	end
	local status
	if UnitIsAFK(unit) then
		status = 'AFK'
	elseif UnitIsDND(unit) then
		status = 'DND'
	end
	return ns.NameLine(UnitLevel(unit), UnitIsPlayer(unit), UnitName(unit), group, ns.UnitDB(unit).nameLength, status)
end
Events['apak:name'] = 'UNIT_NAME_UPDATE UNIT_LEVEL PLAYER_LEVEL_UP GROUP_ROSTER_UPDATE PLAYER_FLAGS_CHANGED'

Methods['apak:shortname'] = function(unit)
	return UnitName(unit)
end
Events['apak:shortname'] = 'UNIT_NAME_UPDATE'

Methods['apak:hp'] = function(unit)
	if not UnitIsConnected(unit) then
		return PLAYER_OFFLINE
	elseif UnitIsGhost(unit) then
		return GetSpellInfo(8326)
	elseif UnitIsDead(unit) then
		return DEAD
	end
	local cur, max = UnitHealth(unit), UnitHealthMax(unit)
	if max == 0 then
		return
	end
	return ns.HealthText(cur, max, ns.UnitDB(unit).healthFormat)
end
Events['apak:hp'] = 'UNIT_HEALTH_FREQUENT UNIT_MAXHEALTH UNIT_CONNECTION'

--- The health line (also used by the unlocked samples). Formats: 'curpct' "2.3 M | 58%"
-- (default), 'full' "2.3 M / 4 M - 58%", 'deficit' "-1.7 M", 'percent' "58%", 'hidden'.
function ns.HealthText(cur, max, mode)
	local percent = math.floor(cur / max * 100 + 0.5)
	if mode == 'hidden' then
		return ''
	elseif mode == 'percent' then
		return percent .. '%'
	elseif mode == 'deficit' then
		return max > cur and ('-' .. Short(max - cur)) or ''
	elseif mode == 'full' then
		return string.format('%s / %s - %d%%', Short(cur), Short(max), percent)
	end
	return string.format('%s | %d%%', Short(cur), percent)
end

-- Raid cells: just the percentage (or the state), kept short for small cells.
Methods['apak:raidhp'] = function(unit)
	if not UnitIsConnected(unit) then
		return PLAYER_OFFLINE
	elseif UnitIsGhost(unit) then
		return GHOST or 'Ghost'
	elseif UnitIsDead(unit) then
		return DEAD
	end
	local cur, max = UnitHealth(unit), UnitHealthMax(unit)
	if max == 0 then
		return
	end
	return string.format('%d%%', math.floor(cur / max * 100 + 0.5))
end
-- (a rounded percent: the plain UNIT_HEALTH is enough and fires far less often than the FREQUENT one; the bar
-- itself stays on the frequent event, so it is as smooth as before)
Events['apak:raidhp'] = 'UNIT_HEALTH UNIT_MAXHEALTH UNIT_CONNECTION'

Methods['apak:pp'] = function(unit)
	local mode = ns.UnitDB(unit).powerFormat
	if unit == 'player' and ns.SwappedPower() then
		return ns.PowerText(unit, MANA, mode)
	end
	return ns.PowerText(unit, nil, mode)
end
Events['apak:pp'] = 'UNIT_POWER_FREQUENT UNIT_MAXPOWER UNIT_DISPLAYPOWER'

-- Special bar: the resource that was moved off the main bar.
Methods['apak:special'] = function(unit)
	local index = ns.SpecialPower()
	if index then
		return ns.PowerText(unit, index, ns.UnitDB(unit).specialFormat)
	end
end
Events['apak:special'] = 'UNIT_POWER_FREQUENT UNIT_MAXPOWER UNIT_DISPLAYPOWER'

-- Boss encounter bar.
Methods['apak:alt'] = function(unit)
	return Percent(unit, ALTERNATE_POWER_INDEX or 10)
end
Events['apak:alt'] = 'UNIT_POWER UNIT_MAXPOWER UNIT_POWER_BAR_SHOW'
