--[[ One page per frame (Player, Pet, Target...), under the "Units" heading of
the list, as in SuF. Each page has the tabs from UnitTabs.lua, plus a Party
tab for the party frames.
--]]

local _, ns = ...
local UF, Heading, Tabs = ns.UF, ns.Heading, ns.Tabs

-- Raid: raids of 1-30 and of 31+ have their own settings, like two small
-- profiles. Each gets its own set of tabs; "Settings for", beside the page's title, switches between them (it shows
-- on every tab), and is also the layout shown while unlocked.
local RAID_SETS = {
	{ 'normal', 'raid', 'raids of 1-30' },
	{ 'large', 'raid40', 'raids of 31+' },
}

local function RaidPage(parent)
	local units = UF().db.units
	local sets = {}
	local function Show(which)
		for key, frame in pairs(sets) do
			frame:SetShown(key == which)
		end
	end
	for _, set in ipairs(RAID_SETS) do
		local frame = CreateFrame('Frame', nil, parent)
		frame:SetAllPoints()
		frame:Hide()
		local scope = ns.Scope({ 'raid' }, true)
		scope.layout, scope.layoutName = set[1], set[3]
		Tabs(frame, ns.UnitTabs, scope, units[set[2]])
		sets[set[1]] = frame
	end
	local function Current()
		return units.raid.preview == 'large' and 'large' or 'normal'
	end
	local pick = ns.Dropdown(parent, '', 450, 2, { { 'normal', 'Raids of 1-30' }, { 'large', 'Raids of 31+' } }, Current,
		function(value)
			units.raid.preview = value
			Show(value)
			ns.Apply()
		end)
	UIDropDownMenu_SetWidth(pick, 130)
	local name = parent:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
	name:SetPoint('RIGHT', pick, 'LEFT', 14, 2)
	name:SetText('Settings for')
	pick.apakTitle = 'Settings for'
	ns.Tip(pick, 'Each raid size has its own settings on every tab. In a raid, the ones that fit its size are used (after combat). Unlocked, the ones picked here show.')
	ns.Tip(pick, 'A raid of up to 5 uses the party frames, unless Party has "Hide in any raid".')
	Show(Current())
end

-- The Enabled checkbox of a frame (it used to be a page of its own). Frames are made when you log in, so it needs
-- a /reload. A frame that needs another (the pet needs the player, the target of target the target) is greyed out
-- while that one is off, and turning the first off turns it off too.
local function EnabledCheck(parent, info, title)
	local units = UF().db.units
	local check = ns.Check(parent, 'Enabled', 0, 0, function()
		return units[info.key].enabled
	end, function(value)
		units[info.key].enabled = value
		if not value then
			for _, child in ipairs(UF().UnitInfo) do
				if child.parent == info.key then
					units[child.key].enabled = false
				end
			end
		end
	end, true)
	-- Right of the page title, so the long label never runs past the window's edge.
	check:ClearAllPoints()
	check:SetPoint('LEFT', title, 'RIGHT', 16, 0)
	if info.parent then
		check.label:SetText('Enabled  |cff999999(needs ' .. UF().UnitInfo[info.parent].label .. ')|r |cffffd200(needs /reload)|r')
	end
	local function Update()
		ns.SetCheckEnabled(check, not info.parent or units[info.parent].enabled)
		check:SetChecked(units[info.key].enabled)
	end
	check:HookScript('OnShow', Update)
	Update()
	return check
end

local function UnitPage(parent, page)
	local title = Heading(parent, page.title)
	local db = UF() and UF().db and UF().db.units[page.key]
	if not db then
		return
	end
	EnabledCheck(parent, UF().UnitInfo[page.key], title)
	if page.key == 'raid' then
		return RaidPage(parent)
	end

	local scope = ns.Scope({ page.key }, true)
	local tabs = ns.TabsFor(scope) -- (no empty tabs)
	if ns.GroupTab[page.key] then
		tabs[#tabs + 1] = ns.GroupTab[page.key]
	end
	Tabs(parent, tabs, scope, db)
end

-- The frames and their order come from the Unit Frames module (Config.lua).
-- Without that module there is nothing to set up, so no pages.
if UF() and UF().UnitInfo then
	-- Every frame is a child of the "Unit Frames" page (Global.lua, which changes many at once).
	-- (Extra Action Button and Encounter Bar are added under Action Bars, in EachBar.lua.)
	for _, key in ipairs({ 'player', 'pet', 'target', 'targettarget', 'focus', 'boss', 'party', 'raid' }) do
		local info = UF().UnitInfo[key]
		if info then
			ns.Options:AddPage(info.key, info.label, UnitPage, nil, 'global')
		end
	end
end
