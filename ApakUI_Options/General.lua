--[[ The General page: settings for all frames, and which modules are on.
Fonts, bar textures and every colour are on the Media page (Media.lua).
--]]

local _, ns = ...
local Core = ApakUI
local UF, Refresh, Apply = ns.UF, ns.Refresh, ns.Apply
local Label, Check, Dropdown, Slider = ns.Label, ns.Check, ns.Dropdown, ns.Slider
local ColorSwatch = ns.ColorSwatch
local Heading, Section = ns.Heading, ns.Section

-- (account-wide: it belongs to no module)
local function SpellIDCheck(parent, y)
	Check(parent, 'Show Spell / Item ID  |cff999999(in the tooltip of spells, auras and items)|r', 16, y, function()
		return Core.db.showSpellID
	end, function(value)
		Core.db.showSpellID = value and true or false
		Core:ApplySpellID()
	end)
end

local function ModuleChecks(parent, y)
	for _, module in ipairs(Core.modules) do
		Check(parent, 'Enable ' .. module.title, 16, y, function()
			return Core:IsModuleEnabled(module.key)
		end, function(value)
			Core:SetModuleEnabled(module.key, value)
		end, true)
		y = y - 26
	end
end

local function GeneralTab(parent)
	local ns = UF()
	local db = ns.db
	Section(parent, 'Unit frames', 16, -8, 560)
	Check(parent, "Learn other players' specs in the background", 16, -30, function()
		return db.inspect
	end, function(value)
		db.inspect = value
	end)
	Section(parent, 'Tooltips', 16, -70, 560)
	Check(parent, 'Hide tooltips in combat', 16, -92, function()
		return db.hideTooltipsInCombat
	end, function(value)
		db.hideTooltipsInCombat = value
	end)
	SpellIDCheck(parent, -118)
	-- (the border colour for all frames and the gap under the frames are on Unit Frames; Unlock is at the window's top)
	Section(parent, 'Modules', 16, -158, 560)
	ModuleChecks(parent, -180)
end

local function GeneralPage(parent)
	Heading(parent, 'General')
	if not (UF() and UF().db) then
		Label(parent, 'The Unit Frames module is disabled or failed to load.', 16, -50, 'GameFontHighlight')
		Section(parent, 'Tooltips', 16, -80, 560)
		SpellIDCheck(parent, -102)
		Section(parent, 'Modules', 16, -142, 560)
		ModuleChecks(parent, -164)
		return
	end
	local content = CreateFrame('Frame', nil, parent)
	content:SetPoint('TOPLEFT', 0, -40)
	content:SetPoint('BOTTOMRIGHT')
	GeneralTab(content)
end

ns.Options:AddPage('general', 'General', GeneralPage)
