--[[ Profiles (as in SuF, without Ace libraries). A profile holds every Unit
Frames setting. Every character uses "Default" until it picks another one.
Switching, copying or resetting changes the frames at once (sizes after
combat); the pages of this window are then built again from the new settings.
--]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Button, ConfirmButton, Heading, Reload =
	ns.Label, ns.Check, ns.Dropdown, ns.Button, ns.ConfirmButton, ns.Heading, ns.Reload

-- Every profile as menu choices, minus the ones `skip` says no to.
local function Choices(skip)
	return function()
		local list = {}
		for _, name in ipairs(Core:ListProfiles()) do
			if not (skip and skip(name)) then
				list[#list + 1] = { name, name }
			end
		end
		return list
	end
end

local function IsCurrent(name)
	return name == Core:GetProfileName()
end

local function ProfilesPage(parent)
	Heading(parent, 'Profiles')
	Label(parent, 'Current profile:  |cffffffff' .. Core:GetProfileName() .. '|r', 16, -40, 'GameFontHighlight')
	Label(parent, '|cff999999Every character uses "' .. Core.DEFAULT_PROFILE
		.. '" until you choose another profile for it here.|r', 16, -58, 'GameFontHighlightSmall')

	-- Left: choose, this character's own, new, reset.
	Dropdown(parent, 'Use profile', 16, -84, Choices(), function()
		return Core:GetProfileName()
	end, function(name)
		if not IsCurrent(name) then
			Core:SetProfile(name)
		end
	end)

	local character = Core:CharacterKey()
	Check(parent, 'This character has its own profile', 16, -134, function()
		return IsCurrent(character)
	end, function(value)
		if value then
			-- Starts as a copy of what you have now, so nothing changes on screen.
			if not Core:NewProfile(character, Core:GetProfileName()) then
				Core:SetProfile(character)
			end
		else
			Core:SetProfile(Core.DEFAULT_PROFILE)
		end
	end)
	Label(parent, '|cff999999Named "' .. character .. '", starts as a copy of the current one.|r', 46, -158,
		'GameFontHighlightSmall')

	Label(parent, 'New profile  |cff999999(starts from the default settings)|r', 16, -184)
	local box = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
	box:SetPoint('TOPLEFT', 22, -202)
	box:SetSize(150, 20)
	box:SetAutoFocus(false)
	box:SetMaxLetters(40)
	local Notice = ns.Notice(parent, 20, -228)
	local function Create()
		local name = (box:GetText() or ''):gsub('|', ''):match('^%s*(.-)%s*$')
		box:ClearFocus()
		if name == '' then
			return
		end
		if not Core:NewProfile(name) then
			Notice('A profile named "' .. name .. '" already exists.')
			return
		end
		box:SetText('')
	end
	box:SetScript('OnEnterPressed', Create)
	box:SetScript('OnEscapePressed', box.ClearFocus)
	Button(parent, 'Create', 184, -200, Create):SetWidth(90)

	ConfirmButton(parent, 'Reset current profile', 16, -246, function()
		Core:ResetProfile()
	end)
	Label(parent, '|cff999999Puts every setting back to its default.|r', 20, -274, 'GameFontHighlightSmall')

	-- Right: copy from another profile, delete one.
	local x = 300
	local copyFrom, deleteName = '', ''
	Dropdown(parent, 'Copy from', x, -84, Choices(IsCurrent), function()
		return copyFrom
	end, function(name)
		copyFrom = name
	end)
	ConfirmButton(parent, 'Copy into current profile', x, -134, function()
		if copyFrom ~= '' then
			Core:CopyProfile(copyFrom)
		end
	end)

	Dropdown(parent, 'Delete profile', x, -184, Choices(function(name)
		return IsCurrent(name) or name == Core.DEFAULT_PROFILE
	end), function()
		return deleteName
	end, function(name)
		deleteName = name
	end)
	ConfirmButton(parent, 'Delete', x, -234, function()
		if deleteName ~= '' and Core:DeleteProfile(deleteName) then
			deleteName = ''
			Reload(parent)
		end
	end)
	Label(parent, '|cff999999The current profile and "' .. Core.DEFAULT_PROFILE .. '" can\'t be deleted.|r', x + 4, -262,
		'GameFontHighlightSmall')

	-- Export / import as a text (Share.lua).
	Button(parent, 'Export current profile', 16, -300, ns.Share.OpenExport)
	Label(parent, '|cff999999This profile as a text you can copy.|r', 20, -328, 'GameFontHighlightSmall')
	Button(parent, 'Import profile', x, -300, ns.Share.OpenImport)
	Label(parent, '|cff999999Paste a text: it becomes a new profile.|r', x + 4, -328, 'GameFontHighlightSmall')
end

ns.Options:AddPage('profiles', 'Profiles', ProfilesPage)
