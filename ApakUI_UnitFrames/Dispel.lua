--[[ Dispellable debuffs on a main frame (Player): the health bar ITSELF takes the colour of the strongest debuff type you can
dispel (no border, no overlay: ns.SetDebuffTint), as on the group cells (Magic > Curse > Disease > Poison). Same rule as the cells' "dispel" mode: the game's own
HARMFUL|RAID filter knows which debuffs your class and spec can remove. Aura Filters' blacklists still apply.
Off by default on frames that do not ask for it (`dispelOverlay` in their settings): no event then. --]]

local _, ns = ...
local oUF = ApakUI_oUF -- (the suite's own copy of the library: folder ApakUI_oUF)

local PRIORITY = { 'Magic', 'Curse', 'Disease', 'Poison' }

local seen = {} -- (one table for every call: nothing for the garbage collector in a fight)

local function Update(self)
	if not self.ApakDispel then
		return
	end
	local unit = self.unit
	local found
	if unit and UnitExists(unit) then
		wipe(seen)
		for index = 1, 40 do
			local name, _, _, _, debuffType, duration, _, _, _, _, spellID = UnitAura(unit, index, 'HARMFUL|RAID')
			if not name then
				break
			end
			if debuffType and debuffType ~= '' and ns.AuraVerdict(self, spellID, duration, true) ~= false then
				seen[debuffType] = true
			end
		end
		for _, kind in ipairs(PRIORITY) do
			if seen[kind] then
				found = kind
				break
			end
		end
	end
	ns.SetDebuffTint(self, found) -- (nil = back to the normal colour)
end

local function Enable(self)
	if not self.ApakDispel then
		return
	end
	self:RegisterEvent('UNIT_AURA', Update)
	return true
end

local function Disable(self)
	self:UnregisterEvent('UNIT_AURA', Update)
	ns.SetDebuffTint(self, nil)
end

oUF:AddElement('ApakDispel', Update, Enable, Disable)

--- Switches a frame's overlay on or off by its `dispelOverlay` setting (nothing is built while it is off).
function ns.UseDispel(self, building)
	local wanted = self.db and self.db.dispelOverlay and self.Health and true or false
	local on = self:IsElementEnabled('ApakDispel')
	if wanted then
		self.ApakDispel = true
		if not on then
			pcall(self.EnableElement, self, 'ApakDispel')
		end
		if not building and self:IsShown() then
			Update(self) -- (while the frame is being built oUF's first full update does it)
		end
	else
		if on then
			self:DisableElement('ApakDispel')
		end
		self.ApakDispel = nil
		ns.SetDebuffTint(self, nil)
	end
end

function ns.RefreshDispel()
	for _, frame in pairs(ns.Frames) do
		ns.UseDispel(frame)
	end
end
