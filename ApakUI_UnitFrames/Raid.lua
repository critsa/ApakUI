--[[ Group cells (Frames 22, "Group frames"): party, and raids of 6 or more.

A cell is filled with the class colour (its missing health in the class's
secondary colour), with a role disc and the name top left, leader / looter
under them, buffs bottom left and debuffs bottom right. A debuff you can
dispel (or an encounter one) colours the cell by its type: gradient over the
top quarter, border and corner icon. Aggro = a red border.
Three measurements (RaidSize in Config.lua): party 160 x 72.7, raids of 6-30
120 x 72.7 and 31+ 100 x 52.7. The raid ones have their own settings (like
two small profiles): units.raid and units.raid40.
Raids: one column per group (8 headers, groupFilter), "Group N" above it. Frames
can't be resized in combat, so a layout switch during a fight waits until it
ends. All 40 frames are made at login, out of combat, so someone joining
mid-fight still gets a fully set-up frame.
--]]

local _, ns = ...

local oUF = ApakUI_oUF -- (the suite's own copy of the library: folder ApakUI_oUF)
local Kit, Art, Color, RS = ns.Kit, ns.Art, ns.Color, ns.RaidSize
local Text, StatusBar, Back, OnGeometry = Kit.Text, Kit.StatusBar, Kit.Back, Kit.OnGeometry

ns.RaidHeaders = {}
local layout = 'normal' -- the layout the frames have now: normal (1-30) or large (31+)

-- What the raid needs now: by its size, or the preview setting while unlocked.
local function WantedLayout()
	if ns.GroupConfig('raid') then
		return ns.RaidPreview() -- (the layout the unlock window chose)
	end
	return GetNumGroupMembers() > 30 and 'large' or 'normal'
end

--- The settings of a layout (default: the one the frames have now).
function ns.RaidDB(which)
	return (which or layout) == 'large' and ns.db.units.raid40 or ns.db.units.raid
end

-- Cells ---------------------------------------------------------------------------
-- (Raid cells and party cells are the same cell, with their own measurements.)

local function Kind(self)
	return self.cellKind == 'party' and RS.party or RS[layout]
end

--- How far the cell's visible edge is inside its frame (px). Unit Frames 03: the whole frame IS the bars, so none: at spacing 0
-- the cells touch. (Kept as a function: the header placement still asks for it.)
function ns.CellOverlap()
	return 0
end

-- Leader (or assist) and looter under the role disc: side by side (party) or in a
-- column (raid). Only the ones showing take a place, so there are no gaps.
local ICONS = { 'LeaderIndicator', 'AssistantIndicator', 'MasterLooterIndicator' }

local function PackIcons(self)
	local L = Kind(self)
	local s = self.db.height / L.ref
	local place, x = 0, nil
	for _, key in ipairs(ICONS) do
		local icon = self[key]
		if icon and icon:IsShown() then
			place = place + 1
			icon:ClearAllPoints()
			if L.icons.row then
				x = x or L.icons.x * s
				local w = icon.artW or 10 * s
				icon:SetPoint('CENTER', self, 'TOPLEFT', x + w / 2, -L.icons.y * s)
				x = x + w + L.icons.gap * s
			else
				icon:SetPoint('CENTER', self, 'TOPLEFT', L.icons.x * s, -L.icons.y[math.min(place, #L.icons.y)] * s)
			end
		end
	end
end

-- The role disc in front of the name: the role icon on a dark disc; with no role,
-- the player's class icon (cut to a circle).
-- Target highlight: a bright border on the cell of the unit you target (an option).
local function UpdateHighlight(self)
	local on = self.db and self.db.highlight and self.unit and not self.sample and UnitIsUnit(self.unit, 'target')
	if self.Highlight then
		self.Highlight:SetShown(on and true or false)
	end
end

-- Does this cell have a power strip? "No resources" takes it away from everyone, "Show only healers mana" keeps
-- it for the healers (the role of the unit, or of the unlock sample).
local function PowerWanted(self)
	local db = self.db
	if not db.noPower then
		return true
	end
	if not db.healerMana then
		return false
	end
	local role
	if self.sample then
		role = self.sample.role
	elseif self.unit and UnitExists(self.unit) then
		role = ns.UnitRole(self.unit)
	end
	return role == 'HEALER'
end

local ROLE_BADGE = { TANK = 'disc_tank', HEALER = 'disc_healer', DAMAGER = 'disc_dps' } -- (made once, not per update)

function ns.UpdateCell(self)
	-- A role that changed can give the strip or take it away: the cell is laid out again (which comes back here).
	if self.apakPower ~= nil and self.apakPower ~= PowerWanted(self) and ns.CellGeometry then
		ns.CellGeometry(self)
		return
	end
	UpdateHighlight(self)
	local disc = self.Disc
	if not disc then
		return
	end
	local role, class
	local unit = self.unit
	if self.sample then
		role, class = self.sample.role, self.sample.class
	elseif unit and UnitExists(unit) then
		role = ns.UnitRole(unit)
		class = select(2, UnitClass(unit))
	end
	local L = Kind(self)
	local s = self.db.height / L.ref
	local R = L.role
	-- The role: the new role badge (as on the Player frame) top left; with no role, the class icon.
	local badge = ROLE_BADGE[role]
	disc:ClearAllPoints()
	self.DiscIcon:ClearAllPoints()
	if badge then
		disc:Hide()
		Art.Fixed(self.DiscIcon, 'indicators', badge, R.scale * s)
		self.DiscIcon:SetPoint('CENTER', self, 'TOPLEFT', R.x * s, -R.y * s)
		self.DiscIcon:Show()
	elseif class then
		disc:SetSize(R.size * s, R.size * s)
		disc:SetPoint('CENTER', self, 'TOPLEFT', R.x * s, -R.y * s)
		ns.ApplyIcon(disc, 'class', class, '_c', ns.CellIconSet())
		disc:SetVertexColor(1, 1, 1, 1)
		disc:Show()
		self.DiscIcon:Hide()
	else
		disc:Hide()
		self.DiscIcon:Hide()
	end
	-- The name and the health text take the class colour. The text at the bottom left is only for a unit that is
	-- dead, a ghost or offline (the tag says which): then it shows, in a pale pink.
	local c = class and self.colors and self.colors.class and self.colors.class[class]
	if c and self.NameText then
		self.NameText:SetTextColor(c[1], c[2], c[3])
	end
	local dead = (ns.IsDead and ns.IsDead(self)) or (not self.sample and not ns.ConfigOn(self) and unit and UnitExists(unit) and not UnitIsConnected(unit)) or false
	local hp = self.HealthText
	if hp then
		hp:SetShown((self.db.healthText or dead) and true or false)
		if dead then
			hp:SetTextColor(1, 0.83, 0.9)
		elseif c then
			hp:SetTextColor(c[1], c[2], c[3])
		end
	end
end

-- Debuffs -----------------------------------------------------------------------------
-- "dispel": the ones you can dispel (the game's own RAID filter knows your class
-- and spec) plus encounter debuffs (the game marks those cast by a boss).
-- "all": every debuff. The types of the debuffs that pass colour the cell
-- (Magic > Curse > Disease > Poison > no type, the pink one).

local dispellable = {}
local PRIORITY = { 'Magic', 'Curse', 'Disease', 'Poison' }

local function CollectDispellable(element, unit)
	local frame = element:GetParent()
	wipe(frame.cellTypes)
	wipe(dispellable)
	if frame.db.raidDebuffs == 'all' then
		return
	end
	for index = 1, 40 do
		local name, _, _, _, _, _, _, _, _, _, spellID = UnitAura(unit, index, 'HARMFUL|RAID')
		if not name then
			break
		end
		dispellable[spellID] = true
	end
end

local function DebuffFilter(element, unit, button, name, rank, texture, count, debuffType, duration,
	expiration, caster, isStealable, nameplateShowSelf, spellID, canApply, isBossDebuff)
	if not name then
		return false
	end
	local frame = element:GetParent()
	local show
	-- Aura Filters first (whitelists, blacklists, "without duration").
	local verdict, why = ns.AuraVerdict(frame, spellID, duration, true)
	if verdict == false and why == 'only' and ns.db.auraFilters.keepCrucial ~= false and (isBossDebuff or dispellable[spellID]) then
		show = true -- (not on the whitelist, but a debuff I can dispel or an encounter one: never hidden; only a blacklist hides it)
	elseif verdict ~= nil then
		show = verdict
	elseif frame.db.raidDebuffs == 'all' then
		show = true
	else
		show = isBossDebuff or dispellable[spellID] or false
	end
	if show and debuffType and debuffType ~= '' then -- (no type: nothing to dispel, so no colour)
		frame.cellTypes[debuffType] = true
	end
	return show
end

-- The cell's look for the strongest debuff type (Unit Frames 03): the health bar ITSELF takes the type's colour
-- (ns.SetDebuffTint in Layout.lua). No border, no overlay, no icon. Back to the class colour when there is none.
local function UpdateType(self)
	local found
	for _, kind in ipairs(PRIORITY) do
		if self.cellTypes[kind] then
			found = kind
			break
		end
	end
	found = self.sampleType or found
	self.typeShown = found
	ns.SetDebuffTint(self, found)
end

--- Unlocked: a debuff type to see the look (each cell another one).
function ns.CellSample(self, on)
	if not self.cellKind then
		return
	end
	self.sampleType = on and PRIORITY[((self.partyIndex or 1) - 1) % #PRIORITY + 1] or nil
	UpdateType(self)
end

-- Size and places -------------------------------------------------------------------

-- Where a group of auras (buffs, debuffs) stands on a cell: the same settings as the other frames' "Where they go"
-- (placed on the cell or on the other group, side, which way the icons run and the lines stack, the gap), plus
-- two sides inside the cell: INSIDE_TOP and INSIDE_BOTTOM (the mockup's: buffs top right, debuffs bottom right),
-- where the lines stack away from the edge. Icons are placed from the corner the "icons run" setting names.
local INSIDE = { INSIDE_TOP = 'TOP', INSIDE_BOTTOM = 'BOTTOM' }
local OUTSIDE = { TOP = true, BOTTOM = true, LEFT = true, RIGHT = true }
local CELL_AURA_DEFAULTS = {
	buff = { anchor = 'frame', side = 'INSIDE_TOP', growX = 'LEFT', growY = 'DOWN' },
	debuff = { anchor = 'frame', side = 'INSIDE_BOTTOM', growX = 'LEFT', growY = 'UP' },
}

local function PlaceCellAura(self, which, count, size, spacing, F, fillBottom, s, other, otherUsed)
	local db, element = self.db, self[which]
	local prefix = which == 'Buffs' and 'buff' or 'debuff'
	local default = CELL_AURA_DEFAULTS[prefix]
	local perLine = (db[prefix .. 'PerLine'] or 0) > 0 and db[prefix .. 'PerLine'] or math.max(1, count)
	local rows = math.max(1, math.ceil(count / perLine))
	element.size, element.spacing, element.num = size, spacing, count
	element:SetSize(perLine * (size + spacing), rows * (size + spacing))

	local side = db[prefix .. 'Side'] or default.side
	local onOther = other and otherUsed and otherUsed.count > 0 and db[prefix .. 'Anchor'] == (prefix == 'buff' and 'debuffs' or 'buffs')
	local inside = (not onOther) and INSIDE[side] or nil
	if not inside and not OUTSIDE[side] then
		side = INSIDE[side] or 'TOP' -- (inside the cell has no meaning against the other group: its own side)
	end
	local gx = (db[prefix .. 'GrowX'] or default.growX) == 'RIGHT' and 'RIGHT' or 'LEFT'
	local gy = (db[prefix .. 'GrowY'] or default.growY) == 'UP' and 'UP' or 'DOWN'
	if inside then
		gy = inside == 'TOP' and 'DOWN' or 'UP' -- the lines stack away from the edge they sit on
	end
	local horizontal = gx == 'RIGHT' and 'LEFT' or 'RIGHT' -- the corner the icons start from
	local vertical = gy == 'UP' and 'BOTTOM' or 'TOP'
	element['growth-x'], element['growth-y'] = gx, gy
	element.initialAnchor = vertical .. horizontal
	local gap = (db[prefix .. 'Gap'] or 0) * s

	element:ClearAllPoints()
	if inside then
		-- (kept off the rings by an offset you can set: auraOffsetX / auraOffsetY, in mockup px)
		local ox, oy = (db.auraOffsetX or 2) * s, (db.auraOffsetY or 2) * s
		local x = horizontal == 'LEFT' and (F + ox) or -(F + ox)
		local y = inside == 'TOP' and -(F + oy) or (fillBottom + oy)
		element:SetPoint(vertical .. horizontal, self, vertical .. horizontal, x, y)
		return
	end
	-- Outside the cell, or on the other group: the box's own corner and the corner of what it is placed against.
	local point, relPoint, x, y
	if side == 'TOP' then
		point, relPoint, x, y = 'BOTTOM' .. horizontal, 'TOP' .. horizontal, 0, gap
	elseif side == 'BOTTOM' then
		point, relPoint, x, y = 'TOP' .. horizontal, 'BOTTOM' .. horizontal, 0, -gap
	elseif side == 'LEFT' then
		point, relPoint, x, y = vertical .. 'RIGHT', vertical .. 'LEFT', -gap, 0
	else
		point, relPoint, x, y = vertical .. 'LEFT', vertical .. 'RIGHT', gap, 0
	end
	local relative = self
	if onOther then
		-- On the other group: the space its icons leave unused in its box is closed up.
		relative = other
		local unusedW = math.max(0, other:GetWidth() - otherUsed.width)
		local unusedH = math.max(0, other:GetHeight() - otherUsed.height)
		if side == 'RIGHT' and other['growth-x'] == 'RIGHT' then
			x = x - unusedW
		elseif side == 'LEFT' and other['growth-x'] == 'LEFT' then
			x = x + unusedW
		elseif side == 'TOP' and other['growth-y'] == 'UP' then
			y = y - unusedH
		elseif side == 'BOTTOM' and other['growth-y'] == 'DOWN' then
			y = y + unusedH
		end
	end
	-- The group's own empty space: close it up on the side that touches the cell (or the other group).
	if count > 0 and ns.AuraUsed then
		local used, usedW, usedH = ns.AuraUsed(element)
		local freeW = math.max(0, element:GetWidth() - usedW)
		local freeH = math.max(0, element:GetHeight() - usedH)
		if used > 0 then
			if side == 'TOP' and gy == 'DOWN' then
				y = y - freeH
			elseif side == 'BOTTOM' and gy == 'UP' then
				y = y + freeH
			elseif side == 'LEFT' and gx == 'RIGHT' then
				x = x + freeW
			elseif side == 'RIGHT' and gx == 'LEFT' then
				x = x - freeW
			end
		end
	end
	element:SetPoint(point, relative, relPoint, x, y)
end

-- Both groups (the one placed on the other waits for it).
local function PlaceCellAuras(self, buffs, debuffs, F, fillBottom, s)
	local db = self.db
	local A = self.cellKind and (self.cellKind == 'party' and RS.party or RS[layout]).aura
	local spacing = A.spacing * s
	local bsize, dsize = db.buffSize * s, db.debuffSize * s
	local function Used(element)
		local count, width, height = ns.AuraUsed(element)
		return { count = element:IsShown() and count or 0, width = width, height = height }
	end
	local buffsOnDebuffs = db.buffAnchor == 'debuffs' and not (db.debuffAnchor == 'buffs')
	if buffsOnDebuffs then
		PlaceCellAura(self, 'Debuffs', debuffs, dsize, spacing, F, fillBottom, s)
		PlaceCellAura(self, 'Buffs', buffs, bsize, spacing, F, fillBottom, s, self.Debuffs, Used(self.Debuffs))
	else
		PlaceCellAura(self, 'Buffs', buffs, bsize, spacing, F, fillBottom, s)
		PlaceCellAura(self, 'Debuffs', debuffs, dsize, spacing, F, fillBottom, s,
			db.debuffAnchor == 'buffs' and self.Buffs or nil, db.debuffAnchor == 'buffs' and Used(self.Buffs) or nil)
	end
end

-- A hidden part must also stop working: oUF keeps updating a hidden element (every UNIT_POWER_FREQUENT / UNIT_AURA
-- of every cell). Only the element's Lua state changes, so this is safe in combat. oUF enables the elements only
-- after the style is built, so the first UpdateAllElements (hooked below) syncs once more.
local function SyncElements(self)
	if self.apakSyncing or not self.db then
		return
	end
	self.apakSyncing = true
	local db = self.db
	local wanted = {
		Power = self.apakPower and true or false,
		Buffs = (db.buffs and db.buffCount > 0) and true or false,
		Debuffs = (db.debuffs and db.debuffCount > 0) and true or false,
	}
	for name, on in pairs(wanted) do
		if self[name] then
			if on and not self:IsElementEnabled(name) then
				pcall(self.EnableElement, self, name)
			elseif not on and self:IsElementEnabled(name) then
				self:DisableElement(name)
			end
		end
	end
	self.apakSyncing = false
end

-- Holy Paladin, Rule of Law (talent): while its buff is on, healing spells reach further than the 40 yards the game's
-- UnitInRange knows, so a cell it calls "out of range" may still be healable. Only then (and only for a Paladin) the
-- range is asked of Flash of Light instead, which counts the talent in. The buff is looked for when the player's own
-- auras change, not on every range tick.
local RULE_OF_LAW, FLASH_OF_LIGHT = 214202, 19750
local ruleOfLaw, flashName = false, nil
if select(2, UnitClass('player')) == 'PALADIN' then
	local function Scan()
		ruleOfLaw = false
		for i = 1, 40 do
			local _, _, _, _, _, _, _, _, _, _, id = UnitAura('player', i, 'HELPFUL')
			if not id then
				break
			end
			if id == RULE_OF_LAW then
				ruleOfLaw = true
				break
			end
		end
	end
	local watcher = CreateFrame('Frame')
	watcher:RegisterUnitEvent('UNIT_AURA', 'player')
	watcher:RegisterEvent('PLAYER_ENTERING_WORLD')
	watcher:SetScript('OnEvent', Scan)
end

--- Called by oUF after it faded a cell: with Rule of Law on, a unit the game calls out of range gets full opacity again
-- if Flash of Light reaches it.
local function RangePost(_, frame, inRange, checked, connected)
	if ruleOfLaw and connected and checked and not inRange then
		flashName = flashName or GetSpellInfo(FLASH_OF_LIGHT)
		if flashName and IsSpellInRange(flashName, frame.unit) == 1 then
			frame:SetAlpha(frame.Range.insideAlpha)
		end
	end
end

-- The cell's rounded corners: mask textures cut the bars themselves (Art.Cut), so outside the curve nothing of the cell
-- is drawn. The health bar reaches the top corners, and the bottom ones only with no strip or one thinner than the curve.
local function CutCell(self, radius, power)
	local on = radius > 0.05
	local low = on and power < radius
	local health = { on, on, low, low }
	-- (the heal and shield bars only when the settings use them, and only on the right-hand corners, to keep the masks few:
	-- they start at the health's end and rarely reach the left edge)
	local prediction = (self.db.healPrediction or self.db.absorbs) and true or false
	for index = 1, 4 do
		Art.Cut(self.Health, index, health[index], self, 0, radius, self.Health:GetStatusBarTexture(), self.HealthBack)
		Art.Cut(self.Power, index, on and index > 2 and power > 0, self, 0, radius, self.Power:GetStatusBarTexture(), self.PowerBack)
		for _, bar in ipairs(self.prediction and self.prediction.all or {}) do
			Art.Cut(bar, index, prediction and index % 2 == 0 and health[index], self, 0, radius, bar:GetStatusBarTexture())
		end
	end
	self.apakRadius = radius
end

-- The glow under the mouse is cut the same way, the first time the mouse is on the cell.
local function CutHover(self, hover)
	local radius = self.apakRadius or 0
	for index = 1, 4 do
		Art.Cut(hover, index, radius > 0.05, self, 0, radius, hover.texture)
	end
end

local function Geometry(_, self)
	if self.cellKind == 'raid' then
		layout = WantedLayout()
		self.db = ns.RaidDB() -- everything else on the frame reads these settings
	end
	local db = self.db
	local L = Kind(self)
	local s = db.height / L.ref
	self.Range.outsideAlpha = db.rangeAlpha or 0.55
	UpdateHighlight(self)
	local width = db.width
	-- A frame made during combat already got its size from the header's
	-- secure snippet; resizing it now would be blocked.
	if not InCombatLockdown() then
		self:SetSize(width, db.height)
	end

	-- (Unit Frames 03) The whole cell is the health bar and the resource bar, touching, with no border and no room round
	-- them; its four corners are cut round (CutCell).
	local radius = math.min((db.cornerRadius or ns.Size.cornerRadius) * s, db.height / 2, width / 2)
	self.apakPower = PowerWanted(self)
	local power = self.apakPower and db.powerHeight * s or 0
	self.Power:SetShown(power > 0)
	self.Power:SetHeight(math.max(power, 1))
	self.Power:ClearAllPoints()
	self.Power:SetPoint('BOTTOMLEFT', self, 'BOTTOMLEFT', 0, 0)
	self.Power:SetPoint('BOTTOMRIGHT', self, 'BOTTOMRIGHT', 0, 0)
	local F = 0
	local fillBottom = power -- (from the cell's bottom edge up)
	if self.HoverGlow then
		self.HoverGlow:ClearAllPoints()
		self.HoverGlow:SetAllPoints(self)
	end
	if self.FitCellPortrait then
		self.FitCellPortrait(F) -- the portrait on the left of the cell: flush with the bars
	end
	self.Health:ClearAllPoints()
	self.Health:SetPoint('TOPLEFT', 0, 0)
	self.Health:SetPoint('BOTTOMRIGHT', 0, fillBottom)
	CutCell(self, radius, power)

	-- The name: big, in the middle of the fill, at its left. The health text under it, at the bottom left.
	-- Sizes follow General's font size (16 = the mockup's), or the frame's own.
	self.NameEntry[2] = L.name - 16
	self.HealthEntry[2] = L.name * 0.62 - 16
	-- Each text has its own size and outline once they are set on its tab (`textFont`); until then the cell's.
	-- (the health percent keeps the older `healthFontSize` of the profiles that had it)
	local nameFont, nameSize, nameFlags = Kit.FontOf(self, 'name')
	local healthFont, healthSize, healthFlags = Kit.FontOf(self, 'health')
	local ownHealth = db.textFont and db.textFont.health
	if db.healthFontSize and not (ownHealth and ownHealth.size) then
		healthSize = db.healthFontSize
	end
	self.NameEntry[1]:SetFont(nameFont, math.max(4, nameSize + self.NameEntry[2]), nameFlags)
	self.HealthEntry[1]:SetFont(healthFont, math.max(4, healthSize + self.HealthEntry[2]), healthFlags)
	-- Where the two texts stand (the name tab and the health tab of the cell's settings): a place of the health fill, the
	-- power strip or the whole cell, with an offset in mockup px (they grow with the cell).
	local places = db.textPos or ns.CellTextPos()
	local defaults = ns.CellTextPos()
	for _, item in ipairs({ { 'name', self.NameEntry[1] }, { 'health', self.HealthEntry[1] } }) do
		local cfg = places[item[1]] or defaults[item[1]]
		local container = self
		if cfg.anchor == 'power' and self.Power:IsShown() then
			container = self.Power
		elseif cfg.anchor ~= 'frame' then
			container = self.Health
		end
		ns.PlaceText(item[2], container, { point = cfg.point, x = (cfg.x or 0) * s, y = (cfg.y or 0) * s })
	end

	-- The leader / looter icons over the top edge, the role badge below them (UpdateCell).
	Art.Fixed(self.LeaderIndicator, 'indicators', 'leader', L.iconScale.leader * s)
	Art.Fixed(self.AssistantIndicator, 'indicators', 'assist', L.iconScale.assist * s)
	Art.Fixed(self.MasterLooterIndicator, 'indicators', 'looter', L.iconScale.looter * s)
	PackIcons(self)
	ns.UpdateCell(self)
	-- The 1 px borders: red for aggro on the very edge of the cell, the target's (cream) just inside it. Round the whole cell.
	self.BarAggro:SetRadius(radius)
	self.Highlight:SetRadius(math.max(0, radius - 1))

	-- The raid marker: its size and its place can be set (Widgets: Marker size).
	local mark = (db.markerScale or 1) * 12
	self.RaidTargetIndicator:SetSize(mark, mark)
	self.RaidTargetIndicator:ClearAllPoints()
	self.RaidTargetIndicator:SetPoint('CENTER', self, 'TOP', db.markerX or 0, -6 * s + (db.markerY or 0))
	self.ReadyCheckIndicator:SetSize(18 * s, 18 * s)
	self.ResurrectIndicator:SetSize(18 * s, 18 * s)
	UpdateType(self)

	-- Buffs and debuffs: where the settings put them (by default buffs in a row at the top right, debuffs at the bottom
	-- right, inside the cell on the edge of the fill, growing left). They always exist, so switching them on or off
	-- needs no reload.
	local buffs = db.buffs and db.buffCount or 0
	local debuffs = db.debuffs and db.debuffCount or 0
	PlaceCellAuras(self, buffs, debuffs, F, fillBottom, s)
	self.Buffs:SetShown(db.buffs and db.buffCount > 0)

	self.Debuffs:SetShown(db.debuffs and db.debuffCount > 0)
	SyncElements(self)
	ns.ReplaceAuras(self)
end

-- The style -------------------------------------------------------------------------

--- A group cell, filled with the class colour. kind: 'party' or 'raid'.
function ns.CellStyle(self, kind)
	self.cellKind = kind
	Kit.Layers(self)
	self.BarBox = self -- the whole cell is the bar (the unlocked label centres on it)
	self.PackIcons = PackIcons
	self.cellTypes = {}
	if kind == 'raid' then
		local header = self:GetParent()
		header.apakFrames = header.apakFrames or {}
		header.apakFrames[#header.apakFrames + 1] = self
	end

	local Health = StatusBar(self, self)
	Health.frequentUpdates = true
	Health.colorTapping = true
	Health.colorDisconnected = true
	Health.colorClass = true
	Health.colorReaction = true
	self.HealthBack = Back(self, Health, Color.missingHealth)
	self.HealthBack.color = nil -- coloured with the class's secondary colour
	self.Health = Health
	if kind == 'party' then
		ns.BuildCellPortrait(self) -- (on the left of the cell, when the settings ask for one)
	end

	local Power = StatusBar(self, self)
	Power:SetPoint('BOTTOMLEFT')
	Power:SetPoint('BOTTOMRIGHT')
	Power.frequentUpdates = true
	Power.colorPower = true
	Power.colorDisconnected = true
	self.PowerBack = Back(self, Power, Color.emptyPower)
	self.PowerBack.color = nil -- 20 % of the resource's colour (ns.PaintPowerBack)
	self.Power = Power
	local name = Text(self, self.TextFrame, 0, nil, 'name')
	self.NameEntry = self.Texts[#self.Texts]
	self:Tag(name, '[apak:shortname]')
	local hp = Text(self, self.TextFrame, -2, nil, 'health')
	self.HealthEntry = self.Texts[#self.Texts]
	hp:SetPoint('BOTTOMLEFT', Health, 'BOTTOMLEFT', 2, 1)
	self:Tag(hp, '[apak:raidhp]')
	self.NameText, self.HealthText, self.percentOnly = name, hp, true -- the unlocked samples write here too

	-- The role disc (role icon, or the class icon); see ns.UpdateCell.
	local top = self.TextFrame
	self.Disc = top:CreateTexture(nil, 'ARTWORK')
	self.DiscIcon = top:CreateTexture(nil, 'OVERLAY')

	-- Icons (art and size set by Geometry); oUF shows and hides them.
	for _, key in ipairs({ 'LeaderIndicator', 'AssistantIndicator', 'MasterLooterIndicator' }) do
		local icon = top:CreateTexture(nil, 'OVERLAY')
		icon:Hide()
		icon.PostUpdate = function()
			PackIcons(self)
		end
		self[key] = icon
	end

	-- The raid marker straddles the top edge; ready check and resurrect in the middle.
	self.RaidTargetIndicator = Kit.Standard(top, 12, 'CENTER', self, 'TOP', 0, 0)
	self.ReadyCheckIndicator = Kit.Standard(top, 18, 'CENTER', self, 'CENTER', 0, 0)
	self.ResurrectIndicator = Kit.Standard(top, 18, 'CENTER', self, 'CENTER', 0, 0)
	self.Range = { insideAlpha = 1, outsideAlpha = 0.55, PostUpdate = RangePost } -- (the opacity is a setting: Geometry)

	-- (A debuff I can dispel colours the health bar itself: ns.SetDebuffTint, see UpdateType.)

	-- Aggro (Unit Frames 03): only a 1 px red border on the cell's edge, no overlay. The target gets another 1 px border
	-- (the cream one) just inside it. Both are drawn over the bars, on the art frame.
	local aggro = Art.Border(self, self.ArtFrame, self, 'OVERLAY', 3, 'aggroLine', 3, 0)
	self.BarAggro = aggro
	-- oUF's threat element needs a texture; this one has no image, so only the
	-- red border above ever shows.
	local threat = self.ArtFrame:CreateTexture(nil, 'OVERLAY')
	threat:SetSize(1, 1)
	threat.PostUpdate = function(_, _, status)
		local on = ns.ConfigOn(self) or (status and status >= 2) or false
		aggro:SetShown(on)
	end
	self.ThreatIndicator = threat

	-- Auras don't take the mouse, so clicking anywhere on the cell targets.
	self.Highlight = Art.Border(self, self.ArtFrame, self, 'OVERLAY', 5, 'frameBorder', 2, -1)
	self.Highlight:SetColor(1, 0.94, 0.78, 0.6) -- (the target: a subtle cream border, 60 %)
	self:RegisterEvent('PLAYER_TARGET_CHANGED', UpdateHighlight, true)
	-- Under the mouse: a cream glow over the fill and the strip (added to what is under it, 5 %). The cell is a button: its own
	-- OnEnter / OnLeave (the tooltip) stay, ours are added.
	local hover = CreateFrame('Frame', nil, self)
	hover:SetFrameLevel(self:GetFrameLevel() + 8) -- (over the bars, under the texts and the rings)
	hover:Hide()
	hover.texture = hover:CreateTexture(nil, 'OVERLAY')
	hover.texture:SetAllPoints()
	hover.texture:SetColorTexture(1, 0.94, 0.78, 0.05)
	hover.texture:SetBlendMode('ADD')
	self.HoverGlow = hover
	self:HookScript('OnEnter', function()
		CutHover(self, hover)
		hover:Show()
	end)
	self:HookScript('OnLeave', function()
		hover:Hide()
	end)
	local debuffs = Kit.BuildAuras(self, 'Debuffs', Color.debuffBorder, 'BOTTOMRIGHT', 'LEFT', 'UP')
	debuffs.CustomFilter = DebuffFilter
	debuffs.PreUpdate = CollectDispellable
	debuffs.PostUpdate = function(element)
		UpdateType(element:GetParent())
	end
	debuffs.disableMouse = true
	local buffs = Kit.BuildAuras(self, 'Buffs', Color.buffBorder, 'TOPRIGHT', 'LEFT', 'DOWN')
	buffs.disableMouse = true
	-- The aura icons are drawn over everything else on the cell (the rings, the texts, the badges).
	debuffs:SetFrameLevel(self.TextFrame:GetFrameLevel() + 2)
	buffs:SetFrameLevel(self.TextFrame:GetFrameLevel() + 2)

	ns.CellGeometry = ns.CellGeometry or function(cell)
		Geometry(nil, cell)
	end
	OnGeometry(self, Geometry)
	-- (once oUF has enabled the elements, the first full update brings the hidden ones into line)
	local synced = false
	hooksecurefunc(self, 'UpdateAllElements', function(cell)
		if not synced then
			synced = true
			SyncElements(cell)
		end
	end)
	Kit.BuildPrediction(self)
end

function ns.RaidStyle(self)
	return ns.CellStyle(self, 'raid')
end

-- Groups --------------------------------------------------------------------------

local function Condition(db, group)
	if not db.groups[group] then
		return 'hide'
	end
	-- A raid of 6 or more is always for the raid cells. With the party's "Hide in any raid" ticked, a raid of 1 to 5
	-- uses them too (the party frames are the ones that hide then): the raid cells are the raid's 1-30 layout.
	local party = ns.db and ns.db.units and ns.db.units.party
	if party and party.hideInRaid then
		return '[group:raid] show; hide'
	end
	return '[@raid6,exists] show; hide'
end

-- A frame the header makes later gets its size from this secure snippet, which
-- may run in combat. (Normally all 40 are made at login.)
local function Snippet(db)
	return string.format('self:SetWidth(%.3f) self:SetHeight(%.3f)', db.width, db.height)
end

local SORT = {
	INDEX = { sortMethod = 'INDEX' },
	NAME = { sortMethod = 'NAME' },
	ROLE = { sortMethod = 'NAME', groupBy = 'ASSIGNEDROLE', groupingOrder = 'TANK,HEALER,DAMAGER,NONE' },
}

-- "Group N" titles: only over groups that have someone in them (all of them
-- while unlocked). Text, not secure, so this also works in combat.
local function UpdateTitles()
	local db = ns.RaidDB()
	local used = {}
	if IsInRaid() then
		for index = 1, GetNumGroupMembers() do
			local _, _, subgroup = GetRaidRosterInfo(index)
			if subgroup then
				used[subgroup] = true
			end
		end
	end
	local s = db.height / RS[layout].ref
	local source = db.mediaOverride and db or ns.db
	local font, c = ns.MediaPath('font', source.font), RS.titleColor
	for group, header in ipairs(ns.RaidHeaders) do
		local title = header.Title
		title:SetFont(font, RS.title * s, 'OUTLINE')
		title:SetTextColor(c[1], c[2], c[3])
		title:SetShown(db.titles and db.groups[group] and ((ns.GroupConfig('raid') and (layout ~= 'normal' or group <= 6)) or used[group]) or false)
	end
end

--- Gives the groups their settings and places. Out of combat only.
-- Unlocked (or `build`): five sample frames per group, showing your own data.
function ns.RaidSync(build)
	local anchor = ns.RaidAnchor
	if not anchor or InCombatLockdown() then
		return
	end
	local db = ns.RaidDB()
	local samples = build or ns.GroupConfig('raid')
	local s = db.height / RS[layout].ref
	local width = db.width
	local up, left = db.growth == 'UP', db.groupGrowth == 'LEFT'
	local titleRoom = db.titles and (RS.title * s + 2) or 0
	local column = 5 * db.height + 4 * (db.spacing - ns.CellOverlap(db, 'raid'))
	local rowStep = titleRoom + column + db.groupSpacing
	local perRow = db.groupsPerRow
	local sort = SORT[db.sort] or SORT.INDEX

	anchor:SetScale(db.scale)
	anchor:ClearAllPoints()
	anchor:SetPoint(unpack(db.point))

	local place = 0
	for group, header in ipairs(ns.RaidHeaders) do
		-- (the unlocked sample of the 6-30 layout has 6 groups, as such a raid does; a real raid may use any group)
		local shown = db.groups[group] and (not samples or layout ~= 'normal' or group <= 6)
		local gap = db.spacing - ns.CellOverlap(db, 'raid')
		-- Every attribute written below makes the secure header lay its cells out again (and re-register the visibility
		-- driver), about ten times per header and eight headers per sync: slider drags froze the game while unlocked. So the
		-- block runs only when something in it differs from the last time (a change of place only moves the holder, further down).
		local signature = table.concat({
			tostring(samples), tostring(shown), Snippet(db), tostring(sort.sortMethod), tostring(sort.groupBy),
			tostring(sort.groupingOrder), tostring(up), tostring(gap), #(header.apakFrames or {}),
			not samples and Condition(db, group) or '',
		}, '|')
		if header.apakSignature ~= signature then
			header.apakSignature = signature
			UnregisterAttributeDriver(header, 'state-visibility')
			if shown then
				header:Show() -- the header only lays its frames out while it is shown
			end
			header:SetAttribute('oUF-initialConfigFunction', Snippet(db))
			-- Outside a raid the game counts you as group 1, so for the samples the
			-- group filter goes: every header then makes and shows its 5 frames.
			header:SetAttribute('groupFilter', not samples and tostring(group) or nil)
			header:SetAttribute('showPlayer', samples)
			header:SetAttribute('showSolo', samples)
			header:SetAttribute('showParty', samples)
			-- (groupingOrder first: setting groupBy makes the header read it at once)
			header:SetAttribute('groupingOrder', sort.groupingOrder)
			header:SetAttribute('groupBy', sort.groupBy)
			header:SetAttribute('sortMethod', sort.sortMethod)
			-- The header adds its new anchors without removing the old ones, so a
			-- frame would stay pinned to both TOP and BOTTOM and stretch: clear them.
			for _, frame in ipairs(header.apakFrames or {}) do
				frame:ClearAllPoints()
			end
			header:SetAttribute('point', up and 'BOTTOM' or 'TOP')
			header:SetAttribute('yOffset', up and gap or -gap)
			header:SetAttribute('startingIndex', samples and -3 or 1)
			for _, frame in ipairs(header.apakFrames or {}) do
				if samples then
					UnregisterUnitWatch(frame)
					frame:SetAttribute('unit', 'player')
					frame:Show()
				else
					RegisterUnitWatch(frame)
				end
			end
		end

		-- Unticked groups take no place, so the others close up.
		header:ClearAllPoints()
		if shown then
			place = place + 1
			local col, row = (place - 1) % perRow, math.floor((place - 1) / perRow)
			local x = col * (width + db.groupSpacing)
			local corner = (up and 'BOTTOM' or 'TOP') .. (left and 'RIGHT' or 'LEFT')
			if up then
				header:SetPoint(corner, anchor, corner, left and -x or x, row * rowStep)
			else
				header:SetPoint(corner, anchor, corner, left and -x or x, -(row * rowStep + titleRoom))
			end
		else
			header:SetPoint('TOPLEFT', anchor, 'TOPLEFT')
			header:Hide()
		end
		if not samples and header.apakDriverSet ~= header.apakSignature then
			header.apakDriverSet = header.apakSignature
			RegisterAttributeDriver(header, 'state-visibility', Condition(db, group))
		elseif samples then
			header.apakDriverSet = nil
		end
	end

	-- The holder covers all the groups, so it can be anchored by any corner.
	local columns, rows = math.max(1, math.min(place, perRow)), math.max(1, math.ceil(place / perRow))
	anchor:SetSize(columns * (width + db.groupSpacing) - db.groupSpacing, rows * rowStep - db.groupSpacing)
	UpdateTitles()
end

--- Moves (and scales) the holder of the groups: all a change of place needs (RaidSync also re-lays out every header).
function ns.RaidPlace()
	local anchor = ns.RaidAnchor
	if not anchor or InCombatLockdown() then
		return
	end
	local db = ns.RaidDB()
	anchor:SetScale(db.scale)
	anchor:ClearAllPoints()
	anchor:SetPoint(unpack(db.point))
end

local function SaveRaid()
	local anchor = ns.RaidAnchor
	anchor:StopMovingOrSizing()
	local point, _, relPoint, x, y = anchor:GetPoint()
	ns.RaidDB().point = { point, 'UIParent', relPoint, x, y } -- the shown layout's place
end

-- Runs every raid frame's size/place step (layout switch).
local function ApplyGeometry()
	for _, frame in ipairs(ns.RaidFrames) do
		for _, func in ipairs(frame.Geometry) do
			func(frame.db, frame)
		end
	end
end

--- Unlocked: sample groups in the preview layout; dragging any frame moves them all.
function ns.RaidLock(locked)
	local anchor = ns.RaidAnchor
	if not anchor then
		return
	end
	local function StartMoving()
		anchor:StartMoving()
	end
	for _, frame in ipairs(ns.RaidFrames) do
		if locked then
			frame:RegisterForDrag()
		else
			frame:RegisterForDrag('LeftButton')
		end
		frame:SetScript('OnDragStart', not locked and StartMoving or nil)
		frame:SetScript('OnDragStop', not locked and SaveRaid or nil)
	end
	if WantedLayout() ~= layout then
		ApplyGeometry()
	end
	ns.RaidSync()
end

-- The game's own raid frames --------------------------------------------------------
-- While ApakUI's raid frames are on, the game's are hidden: the raid manager (the little tab on the left), the default
-- raid frames and the raid-style party frames. Protected frames can't be changed in combat, so this only runs out of
-- combat (login, after combat, and whenever the game tries to show them again). The setting is `hideBlizzard` in
-- units.raid (nil counts as on). Turning it off needs a /reload to bring the game's frames back.

local blizzardHidden = CreateFrame('Frame')
blizzardHidden:Hide()
local blizzardHooked

function ns.HideBlizzardRaid()
	if not ns.RaidAnchor or ns.db.units.raid.hideBlizzard == false or InCombatLockdown() then
		return
	end
	local manager = CompactRaidFrameManager
	if manager and manager:GetParent() ~= blizzardHidden then
		manager:UnregisterAllEvents()
		manager:SetParent(blizzardHidden)
	end
	if manager and CompactRaidFrameManager_GetSetting and CompactRaidFrameManager_SetSetting
		and CompactRaidFrameManager_GetSetting('IsShown') ~= '0' then
		CompactRaidFrameManager_SetSetting('IsShown', '0')
	end
	local container = CompactRaidFrameContainer
	if container and container:GetParent() ~= blizzardHidden then
		container:UnregisterAllEvents()
		container:SetParent(blizzardHidden)
	end
	local party = CompactPartyFrame
	if party and party:GetParent() ~= blizzardHidden then
		party:UnregisterAllEvents()
		party:SetParent(blizzardHidden)
	end
	if not blizzardHooked then
		blizzardHooked = true
		-- (hooks only watch: they never replace the game's functions)
		if CompactRaidFrameManager_UpdateShown then
			hooksecurefunc('CompactRaidFrameManager_UpdateShown', ns.HideBlizzardRaid)
		end
		if CompactPartyFrame_Generate then
			hooksecurefunc('CompactPartyFrame_Generate', ns.HideBlizzardRaid)
		end
		if manager then
			manager:HookScript('OnShow', ns.HideBlizzardRaid)
		end
	end
end

-- Spawning --------------------------------------------------------------------------

oUF:Factory(function(factory)
	if not ns.db.units.raid.enabled then
		return
	end
	factory:SetActiveStyle('ApakUI')
	local anchor = CreateFrame('Frame', 'ApakUI_Raid', UIParent)
	anchor:SetSize(1, 1)
	anchor:SetMovable(true)
	ns.RaidAnchor = anchor
	layout = WantedLayout()
	local db = ns.RaidDB()

	for group = 1, 8 do
		-- apakKey first: it tells the style which settings the frames use.
		local header = factory:SpawnHeader('ApakUI_RaidGroup' .. group, nil, 'custom ' .. Condition(db, group),
			'apakKey', 'raid', 'oUF-initialConfigFunction', Snippet(db),
			'showRaid', true, 'groupFilter', tostring(group), 'unitsPerColumn', 5, 'maxColumns', 1,
			'point', 'TOP', 'yOffset', -(db.spacing - ns.CellOverlap(db, 'raid')))
		-- The game refuses text before a font, so the font comes first
		-- (UpdateTitles then sets the one from the settings).
		local title = header:CreateFontString(nil, 'OVERLAY')
		title:SetFont(ns.Media.Font, RS.title, 'OUTLINE')
		title:SetPoint('BOTTOMLEFT', header, 'TOPLEFT', 1, 1)
		title:SetText(string.format(GROUP_NUMBER or 'Group %d', group))
		header.Title = title
		ns.RaidHeaders[group] = header
	end

	-- Make all 40 frames now, out of combat, then back to normal.
	if not InCombatLockdown() then
		ns.RaidSync(true)
		ns.RaidSync()
	end
	ns.HideBlizzardRaid()
end)

-- Titles follow who is in which group; the layout follows the raid size
-- (after combat, if it changes during a fight). Fonts follow General.
local watcher = CreateFrame('Frame')
watcher:RegisterEvent('GROUP_ROSTER_UPDATE')
watcher:RegisterEvent('PLAYER_REGEN_ENABLED')
watcher:SetScript('OnEvent', function()
	if not ns.RaidAnchor then
		return
	end
	UpdateTitles()
	ns.HideBlizzardRaid() -- (does nothing in combat or when already hidden)
	if WantedLayout() ~= layout and not InCombatLockdown() then
		ns.Apply()
	end
end)
hooksecurefunc(ns, 'ApplyMedia', function()
	if ns.RaidAnchor then
		UpdateTitles()
	end
end)
