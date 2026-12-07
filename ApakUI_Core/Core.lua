--[[ ApakUI Core
The only always-loaded part of the suite. It owns the saved settings and loads
each enabled module on demand, so a disabled module costs nothing at all.
A new component (e.g. ApakUI_Actionbars) only needs a line in MODULES.

Settings live in profiles (like SuF, but without Ace libraries):
  ApakUIDB = {
    enabled     = { UnitFrames = true },      -- modules, the same for every profile
    profiles    = { Default = { UnitFrames = {...} }, ... },
    profileKeys = { ["Name - Realm"] = "Default" }, -- which profile each character uses
  }
Every character uses "Default" until it picks another profile.
--]]

local ADDON = ...

local MODULES = {
	{ key = 'UnitFrames', addon = 'ApakUI_UnitFrames', title = 'Unit Frames' },
	{ key = 'Actionbars', addon = 'ApakUI_Actionbars', title = 'Action Bars' },
	{ key = 'Minimap', addon = 'ApakUI_Minimap', title = 'Minimap' },
	{ key = 'Progress', addon = 'ApakUI_Progress', title = 'Progression Bars' },
	{ key = 'Loot', addon = 'ApakUI_Loot', title = 'Loot Frames' },
	{ key = 'Bags', addon = 'ApakUI_Bags', title = 'Bags' },
}
local OPTIONS_ADDON = 'ApakUI_Options'
local DEFAULT_PROFILE = 'Default'

local Core = { modules = MODULES, DEFAULT_PROFILE = DEFAULT_PROFILE }
ApakUI = Core

local function Print(...)
	print('|cff69ccf0ApakUI:|r', ...)
end
Core.Print = Print

local function DeepCopy(source)
	local copy = {}
	for key, value in pairs(source) do
		copy[key] = type(value) == 'table' and DeepCopy(value) or value
	end
	return copy
end

-- Fills in anything missing from saved settings without touching what's there.
-- A LIST (a table with items 1, 2, 3...: the rows of the bags window, a point) is one value: it is never completed item by
-- item from the default, or the user's own list would get the default's items back at every login (the bags layout did).
local function Merge(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == 'table' then
			if type(target[key]) ~= 'table' then
				target[key] = DeepCopy(value)
			elseif value[1] == nil then
				Merge(target[key], value)
			end
		elseif target[key] == nil then
			target[key] = value
		end
	end
	return target
end

--- Puts the owner's own setup over a module's defaults (only the values that differ are listed in `owner`): tables are
-- merged key by key, anything else replaces. Used by each module's Config.lua; the simulator turns it off
-- (APAKUI_PLAIN_DEFAULTS) to test the base defaults.
function Core.Overlay(defaults, owner)
	if _G.APAKUI_PLAIN_DEFAULTS then
		return defaults
	end
	for key, value in pairs(owner) do
		if type(value) == 'table' then
			if type(defaults[key]) ~= 'table' then
				defaults[key] = {}
			end
			Core.Overlay(defaults[key], value)
		else
			defaults[key] = value
		end
	end
	return defaults
end

--- Returns a module's saved settings in the current profile, completed with its defaults.
function Core:GetModuleDB(key, defaults)
	self.profile[key] = self.profile[key] or {}
	return Merge(self.profile[key], defaults)
end

function Core:IsModuleEnabled(key)
	return self.db.enabled[key] ~= false
end

function Core:SetModuleEnabled(key, enabled)
	self.db.enabled[key] = enabled and true or false
end

-- Profiles ----------------------------------------------------------------------

local profileListeners = {}

--- `fn()` runs after the current profile changes (switch, copy or reset).
-- Modules use it to read their settings again.
function Core:OnProfileChanged(fn)
	profileListeners[#profileListeners + 1] = fn
end

local function ProfileChanged()
	for _, fn in ipairs(profileListeners) do
		-- One module's error must not stop the others (it still reaches BugSack).
		xpcall(fn, geterrorhandler())
	end
end

--- "Name - Realm": the key for this character in profileKeys.
function Core:CharacterKey()
	return (UnitName('player') or '?') .. ' - ' .. (GetRealmName() or '?')
end

function Core:GetProfileName()
	local name = self.db.profileKeys[self:CharacterKey()]
	if name and self.db.profiles[name] then
		return name
	end
	return DEFAULT_PROFILE
end

--- Every profile name, sorted.
function Core:ListProfiles()
	local list = {}
	for name in pairs(self.db.profiles) do
		list[#list + 1] = name
	end
	table.sort(list)
	return list
end

--- This character uses the profile `name` (made empty = defaults, if it doesn't exist).
function Core:SetProfile(name)
	local profiles = self.db.profiles
	profiles[name] = profiles[name] or {}
	self.db.profileKeys[self:CharacterKey()] = name ~= DEFAULT_PROFILE and name or nil
	self.profile = profiles[name]
	ProfileChanged()
end

--- Makes a new profile and switches to it. With `copyFrom`, it starts as a copy
-- of that profile; otherwise from the defaults. Returns false if the name is taken.
function Core:NewProfile(name, copyFrom)
	if self.db.profiles[name] then
		return false
	end
	local source = copyFrom and self.db.profiles[copyFrom]
	self.db.profiles[name] = source and DeepCopy(source) or {}
	self:SetProfile(name)
	return true
end

--- Makes a new profile from imported settings (Options > Profiles) and switches to it. Returns false if the name is
-- taken.
function Core:ImportProfile(name, settings)
	if self.db.profiles[name] then
		return false
	end
	self.db.profiles[name] = DeepCopy(settings)
	self:SetProfile(name)
	return true
end

--- Replaces the current profile's settings with a copy of another profile's.
function Core:CopyProfile(from)
	local source = self.db.profiles[from]
	if not source or source == self.profile then
		return false
	end
	wipe(self.profile)
	for key, value in pairs(DeepCopy(source)) do
		self.profile[key] = value
	end
	ProfileChanged()
	return true
end

--- Deletes a profile that is not in use by this character. Other characters
-- that used it go back to Default (which is why Default can't be deleted).
function Core:DeleteProfile(name)
	if name == DEFAULT_PROFILE or name == self:GetProfileName() or not self.db.profiles[name] then
		return false
	end
	self.db.profiles[name] = nil
	for character, profile in pairs(self.db.profileKeys) do
		if profile == name then
			self.db.profileKeys[character] = nil
		end
	end
	return true
end

--- Puts the current profile back to the defaults (the mockup's).
function Core:ResetProfile()
	wipe(self.profile)
	ProfileChanged()
end

-- Loading -----------------------------------------------------------------------

local function LoadModules()
	for _, module in ipairs(MODULES) do
		if Core:IsModuleEnabled(module.key) then
			-- One broken module must never stop the others from loading.
			-- (the Bags module has two forms, chosen on the Bags page: the rules-based one, or OneBag; only the chosen one is loaded)
			local addon = module.addon
			if module.key == 'Bags' and Core.db.bagMode == 'one' then
				addon = 'ApakUI_OneBag'
			end
			local ok, loaded, reason = pcall(LoadAddOn, addon)
			if not ok then
				Print(module.title, 'failed to load:', loaded)
			elseif not loaded then
				Print(module.title, 'could not load:', _G['ADDON_' .. tostring(reason)] or tostring(reason))
			end
		end
	end
end

--- Loads the options window the first time it is asked for, then toggles it.
function Core:ToggleOptions()
	if not self.Options then
		local loaded, reason = LoadAddOn(OPTIONS_ADDON)
		if not loaded then
			Print('Options could not load:', _G['ADDON_' .. tostring(reason)] or tostring(reason))
			return
		end
	end
	self.Options:Toggle()
end

-- Spell IDs in tooltips (General: "Show Spell ID") -----------------------------------------------------------
-- Every spell, aura (buff / debuff) and item that has a tooltip gets a "Spell ID" / "Item ID" line. The tooltips are only hooked once the
-- option is on (hooks cannot be taken off: after that the setting is looked at each time), so nothing runs while it is off.
local spellIDHooked

local function AddSpellID(tooltip, id)
	if not (Core.db and Core.db.showSpellID) or not id or tooltip.apakSpellID == id then
		return
	end
	tooltip.apakSpellID = id -- (one line per tooltip: it is cleared when the tooltip is)
	tooltip:AddLine('Spell ID: |cffffffff' .. id .. '|r', 0.41, 0.8, 0.94)
	tooltip:Show()
end

local function AddItemID(tooltip)
	if not (Core.db and Core.db.showSpellID) or tooltip.apakItemID then
		return
	end
	local _, link = tooltip:GetItem()
	local id = link and tonumber(link:match('item:(%d+)'))
	if id then
		tooltip.apakItemID = id
		tooltip:AddLine('Item ID: |cffffffff' .. id .. '|r', 0.41, 0.8, 0.94)
		tooltip:Show()
	end
end

function Core:ApplySpellID()
	if spellIDHooked or not (self.db and self.db.showSpellID) then
		return
	end
	spellIDHooked = true
	for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
		tooltip:HookScript('OnTooltipSetSpell', function(self)
			local _, _, id = self:GetSpell()
			AddSpellID(self, id)
		end)
		tooltip:HookScript('OnTooltipSetItem', AddItemID)
		tooltip:HookScript('OnTooltipCleared', function(self)
			self.apakSpellID, self.apakItemID = nil, nil
		end)
	end
	-- (an aura's spell is the 11th value of UnitAura / UnitBuff / UnitDebuff)
	hooksecurefunc(GameTooltip, 'SetUnitAura', function(self, unit, index, filter)
		AddSpellID(self, select(11, UnitAura(unit, index, filter)))
	end)
	hooksecurefunc(GameTooltip, 'SetUnitBuff', function(self, unit, index, filter)
		AddSpellID(self, select(11, UnitBuff(unit, index, filter)))
	end)
	hooksecurefunc(GameTooltip, 'SetUnitDebuff', function(self, unit, index, filter)
		AddSpellID(self, select(11, UnitDebuff(unit, index, filter)))
	end)
end

SLASH_APAKUI1 = '/apaui'
SlashCmdList.APAKUI = function()
	Core:ToggleOptions()
end

local loader = CreateFrame('Frame')
loader:RegisterEvent('ADDON_LOADED')
loader:SetScript('OnEvent', function(self, _, name)
	if name ~= ADDON then
		return
	end
	self:UnregisterEvent('ADDON_LOADED')

	local db = Merge(ApakUIDB or {}, { enabled = {}, profiles = {}, profileKeys = {} })
	-- Before profiles there was one set of settings: it becomes "Default".
	if type(db.profile) == 'table' then
		if not db.profiles[DEFAULT_PROFILE] then
			db.profiles[DEFAULT_PROFILE] = db.profile
		end
		db.profile = nil
	end
	db.profiles[DEFAULT_PROFILE] = db.profiles[DEFAULT_PROFILE] or {}
	ApakUIDB = db
	Core.db = db
	Core.profile = db.profiles[Core:GetProfileName()]
	Core:ApplySpellID()
	LoadModules()
end)

-- The game's own list (Game menu > Interface > AddOns) gets an "ApakUI" entry with a button that opens our
-- settings window (the game's windows are closed first, so ours is not behind them).
if _G.InterfaceOptions_AddCategory then
	local panel = CreateFrame('Frame', 'ApakUI_InterfacePanel')
	panel.name = 'ApakUI'
	local title = panel:CreateFontString(nil, 'ARTWORK', 'GameFontNormalLarge')
	title:SetPoint('TOPLEFT', 16, -16)
	title:SetText('ApakUI')
	local text = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	text:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -8)
	text:SetWidth(560)
	text:SetJustifyH('LEFT')
	text:SetText('The unit frames, action bars, minimap and auras of ApakUI have a settings window of their own. It can also be opened with /apaui.')
	local button = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
	button:SetSize(240, 26)
	button:SetPoint('TOPLEFT', text, 'BOTTOMLEFT', 0, -16)
	button:SetText('Open the ApakUI options')
	button:SetScript('OnClick', function()
		if _G.InterfaceOptionsFrame and _G.HideUIPanel then
			_G.HideUIPanel(_G.InterfaceOptionsFrame)
		end
		if _G.GameMenuFrame and _G.GameMenuFrame:IsShown() and _G.HideUIPanel then
			_G.HideUIPanel(_G.GameMenuFrame)
		end
		Core:ToggleOptions()
	end)
	_G.InterfaceOptions_AddCategory(panel)
end
