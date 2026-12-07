--[[ Learns other players' specs in the background.
The server answers one small request per player, so this only ever runs for the
unit you look at, at most once every 2 seconds, and remembers answers by GUID.
The event is only registered while a request is out, so it costs nothing idle.
The Blizzard inspect window always has priority and is never disturbed.
--]]

local _, ns = ...

local Inspect = {}
ns.Inspect = Inspect

local THROTTLE = 2     -- seconds between requests
local TIMEOUT = 5      -- give up on an unanswered request
local REMEMBER = 300   -- seconds to trust a known spec
local MAX_TRIES = 15   -- out-of-range retries before waiting for the next target

local cache = {}
local active = {} -- GUIDs with a retry loop already running
local lastRequest = 0
local pendingGUID, pendingUnit, pendingAt

local watcher = CreateFrame('Frame')

local function InspectWindowOpen()
	return InspectFrame and InspectFrame:IsShown()
end

local function Finish()
	watcher:UnregisterEvent('INSPECT_READY')
	pendingGUID, pendingUnit, pendingAt = nil, nil, nil
end

watcher:SetScript('OnEvent', function(_, _, guid)
	if guid ~= pendingGUID then
		return -- someone else's request
	end
	local unit = pendingUnit
	Finish()

	if UnitGUID(unit) == guid then
		local spec = GetInspectSpecialization(unit)
		if spec and spec > 0 then
			cache[guid] = { spec = spec, at = GetTime() }
			if Inspect.OnResult then
				Inspect.OnResult(guid)
			end
		end
	end
	if not InspectWindowOpen() then
		ClearInspectPlayer()
	end
end)

--- Returns a known spec id for this GUID, or nil.
function Inspect.GetSpec(guid)
	local entry = guid and cache[guid]
	if entry and GetTime() - entry.at < REMEMBER then
		return entry.spec
	end
end

local function TryRequest(unit)
	if not (UnitExists(unit) and UnitIsPlayer(unit) and CanInspect(unit)) then
		return false
	end
	if not CheckInteractDistance(unit, 1) or InspectWindowOpen() then
		return false
	end
	local now = GetTime()
	if pendingGUID and now - pendingAt > TIMEOUT then
		Finish()
	end
	if pendingGUID or now - lastRequest < THROTTLE then
		return false
	end

	lastRequest = now
	pendingGUID, pendingUnit, pendingAt = UnitGUID(unit), unit, now
	watcher:RegisterEvent('INSPECT_READY')
	NotifyInspect(unit)
	return true
end

--- Asks for a unit's spec, retrying briefly if they are out of inspect range.
function Inspect.Request(unit)
	local guid = UnitGUID(unit)
	if not guid or guid == pendingGUID or active[guid] or Inspect.GetSpec(guid) or UnitIsUnit(unit, 'player') then
		return
	end
	active[guid] = true
	local tries = 0
	local function Attempt()
		tries = tries + 1
		if UnitGUID(unit) ~= guid or Inspect.GetSpec(guid) or TryRequest(unit) or tries >= MAX_TRIES then
			active[guid] = nil
			return
		end
		C_Timer.After(THROTTLE, Attempt)
	end
	Attempt()
end

-- Roles --------------------------------------------------------------------------------
-- The role a unit plays: the one the group gave it (dungeon finder, role check), and when there is none
-- (alone, or in an open world group) the one its spec has: the player's own spec, a class that only does
-- damage, or the spec the inspect above learned. Legion's spec ids.
local SPEC_ROLE = {
	[62] = 'DAMAGER', [63] = 'DAMAGER', [64] = 'DAMAGER',
	[65] = 'HEALER', [66] = 'TANK', [70] = 'DAMAGER',
	[71] = 'DAMAGER', [72] = 'DAMAGER', [73] = 'TANK',
	[102] = 'DAMAGER', [103] = 'DAMAGER', [104] = 'TANK', [105] = 'HEALER',
	[250] = 'TANK', [251] = 'DAMAGER', [252] = 'DAMAGER',
	[253] = 'DAMAGER', [254] = 'DAMAGER', [255] = 'DAMAGER',
	[256] = 'HEALER', [257] = 'HEALER', [258] = 'DAMAGER',
	[259] = 'DAMAGER', [260] = 'DAMAGER', [261] = 'DAMAGER',
	[262] = 'DAMAGER', [263] = 'DAMAGER', [264] = 'HEALER',
	[265] = 'DAMAGER', [266] = 'DAMAGER', [267] = 'DAMAGER',
	[268] = 'TANK', [269] = 'DAMAGER', [270] = 'HEALER',
	[577] = 'DAMAGER', [581] = 'TANK',
}
local DAMAGE_ONLY = { HUNTER = true, MAGE = true, ROGUE = true, WARLOCK = true }

--- 'TANK', 'HEALER', 'DAMAGER', or nil when it is not known (yet: a spec that is being looked up
-- comes back through Inspect.OnResult). Only players have one.
function ns.UnitRole(unit)
	if not unit or not UnitExists(unit) then
		return nil
	end
	local assigned = UnitGroupRolesAssigned(unit)
	if assigned and assigned ~= 'NONE' then
		return assigned
	end
	if not UnitIsPlayer(unit) then
		return nil
	end
	if UnitIsUnit(unit, 'player') then
		local index = GetSpecialization and GetSpecialization()
		local role = index and SPEC_ROLE[GetSpecializationInfo(index)]
		if role then
			return role
		end
		return DAMAGE_ONLY[select(2, UnitClass('player'))] and 'DAMAGER' or nil
	end
	if DAMAGE_ONLY[select(2, UnitClass(unit))] then
		return 'DAMAGER'
	end
	local spec = Inspect.GetSpec(UnitGUID(unit))
	if spec then
		return SPEC_ROLE[spec]
	end
	-- No lookup of its own: asking the server for a spec is slow and costs something, so a role is
	-- only used when it is already known (from the group, or from a spec the target / focus icon asked for).
	return nil
end
