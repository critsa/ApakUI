--[[ Export and import of a profile: its settings as a text you can copy and paste (the Profiles page).

The text is "!APAK1!" .. base64(checksum .. data) .. "!". The data is the profile written out by Write() and read back
by Read(), a small reader of our own: a pasted text can only ever become tables, words, numbers and yes / no. It is never
run as code. Importing always makes a NEW profile, so the settings you have are never written over. --]]

local _, ns = ...
local Core = ApakUI

local Share = {}
ns.Share = Share

local PREFIX = '!APAK1!'
local MAX_TEXT = 2000000 -- characters: far above any real profile
local MAX_DEPTH = 20

-- Writing and reading ---------------------------------------------------------------------------------------------------
-- T / F: yes / no.  N12.5; : a number.  S5:hello : words, with their length.  { key value key value } : a table.

local function Write(value, out)
	local kind = type(value)
	if kind == 'boolean' then
		out[#out + 1] = value and 'T' or 'F'
	elseif kind == 'number' then
		out[#out + 1] = 'N' .. string.format('%.17g', value) .. ';'
	elseif kind == 'string' then
		out[#out + 1] = 'S' .. #value .. ':' .. value
	elseif kind == 'table' then
		local keys = {}
		for key in pairs(value) do
			if type(key) == 'string' or type(key) == 'number' then
				keys[#keys + 1] = key
			end
		end
		table.sort(keys, function(a, b)
			if type(a) == type(b) then
				return a < b
			end
			return type(a) == 'number'
		end)
		out[#out + 1] = '{'
		for _, key in ipairs(keys) do
			local item = value[key]
			local t = type(item)
			if t == 'boolean' or t == 'number' or t == 'string' or t == 'table' then
				Write(key, out)
				Write(item, out)
			end
		end
		out[#out + 1] = '}'
	end
end

-- Returns the value at `at` and where the next one starts; nil for anything that is not well formed.
local function Read(text, at, depth)
	local mark = text:sub(at, at)
	if mark == 'T' or mark == 'F' then
		return mark == 'T', at + 1
	elseif mark == 'N' then
		local stop = text:find(';', at + 1, true)
		local number = stop and tonumber(text:sub(at + 1, stop - 1))
		if not number or number ~= number or number > 1e15 or number < -1e15 then
			return nil
		end
		return number, stop + 1
	elseif mark == 'S' then
		local length = text:match('^(%d+):', at + 1)
		local from = length and at + #length + 2
		length = tonumber(length)
		if not length or from + length - 1 > #text then
			return nil
		end
		return text:sub(from, from + length - 1), from + length
	elseif mark == '{' and depth < MAX_DEPTH then
		local result = {}
		at = at + 1
		while text:sub(at, at) ~= '}' do
			local key, value
			key, at = Read(text, at, depth + 1)
			if type(key) ~= 'string' and type(key) ~= 'number' then
				return nil
			end
			value, at = Read(text, at, depth + 1)
			if value == nil then
				return nil
			end
			result[key] = value
		end
		return result, at + 1
	end
	return nil
end

local DIGITS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local VALUE = {}
for i = 1, 64 do
	VALUE[DIGITS:sub(i, i)] = i - 1
end

local function ToBase64(data)
	local out = {}
	for i = 1, #data, 3 do
		local a, b, c = data:byte(i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		for j = 1, 4 do
			if (j == 3 and not b) or (j == 4 and not c) then
				out[#out + 1] = '='
			else
				local digit = math.floor(n / 64 ^ (4 - j)) % 64 + 1
				out[#out + 1] = DIGITS:sub(digit, digit)
			end
		end
	end
	return table.concat(out)
end

local function FromBase64(text)
	if #text % 4 ~= 0 or not text:match('^[A-Za-z0-9+/]*=?=?$') then
		return nil
	end
	local out = {}
	for i = 1, #text, 4 do
		local n, bytes = 0, 3
		for j = 0, 3 do
			local value = VALUE[text:sub(i + j, i + j)]
			if not value then
				bytes = bytes - 1
			end
			n = n * 64 + (value or 0)
		end
		local a, b, c = math.floor(n / 65536), math.floor(n / 256) % 256, n % 256
		if bytes == 3 then
			out[#out + 1] = string.char(a, b, c)
		elseif bytes == 2 then
			out[#out + 1] = string.char(a, b)
		else
			out[#out + 1] = string.char(a)
		end
	end
	return table.concat(out)
end

-- (Adler-32: tells a damaged text from a whole one)
local function Checksum(data)
	local a, b = 1, 0
	for i = 1, #data do
		a = (a + data:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return string.format('%04x%04x', b, a)
end

--- A table as a text to share (in lines of 100, so an edit box can wrap it).
function Share.Encode(data)
	local out = {}
	Write(data, out)
	local body = table.concat(out)
	local packed = ToBase64(Checksum(body) .. body)
	local lines = { PREFIX }
	for i = 1, #packed, 100 do
		lines[#lines + 1] = packed:sub(i, i + 99)
	end
	return table.concat(lines, '\n') .. '!'
end

--- The table in a shared text, or nil and what is wrong with it.
function Share.Decode(text)
	text = tostring(text or '')
	if #text > MAX_TEXT then
		return nil, 'This text is far too long.'
	end
	text = text:gsub('%s+', '')
	if text:sub(1, #PREFIX) ~= PREFIX then
		return nil, 'This is not an ApakUI profile text (it starts with ' .. PREFIX .. ').'
	end
	if #text <= #PREFIX or text:sub(-1) ~= '!' then
		return nil, 'The text is cut off: copy all of it, up to the last !'
	end
	local plain = FromBase64(text:sub(#PREFIX + 1, -2))
	local body = plain and plain:sub(9)
	if not body or plain:sub(1, 8) ~= Checksum(body) then
		return nil, 'The text is damaged: copy it again.'
	end
	local data, stop = Read(body, 1, 0)
	if type(data) ~= 'table' or stop ~= #body + 1 then
		return nil, 'The text is damaged: copy it again.'
	end
	return data
end

-- What a profile is made of -----------------------------------------------------------------------------------------

-- The parts of a profile: each module's settings.
local PARTS = { OneBag = true }
for _, module in ipairs(Core.modules) do
	PARTS[module.key] = true
end

-- The parts of a profile by the names the rest of the window uses.
local PART_NAMES = { OneBag = 'OneBag' }
for _, module in ipairs(Core.modules) do
	PART_NAMES[module.key] = module.title or module.key
end

local function Names(parts)
	local names = {}
	for index, key in ipairs(parts) do
		names[index] = PART_NAMES[key] or key
	end
	return table.concat(names, ', ')
end

-- A value whose kind is not the one you have in the same place is left out (the default takes its place): a module
-- never finds a word where it counts with a number.
local function Fit(value, yours)
	if yours ~= nil and type(value) ~= type(yours) then
		return nil
	end
	if type(value) ~= 'table' then
		return value
	end
	local result = {}
	for key, item in pairs(value) do
		local mine
		if yours then
			mine = yours[key]
		end
		result[key] = Fit(item, mine)
	end
	return result
end

-- A profile name: no colour codes, no blanks around it.
local function Name(text)
	local name = tostring(text or ''):gsub('|', ''):match('^%s*(.-)%s*$')
	return name:sub(1, 40)
end

--- The current profile as a text.
function Share.Export()
	return Share.Encode({ name = Core:GetProfileName(), profile = Core.profile })
end

--- What is in a pasted text: { name, profile, parts }, or nil and what is wrong.
function Share.Parse(text)
	local raw, problem = Share.Decode(text)
	if not raw then
		return nil, problem
	end
	local found = { name = type(raw.name) == 'string' and Name(raw.name) or '', profile = {}, parts = {} }
	if type(raw.profile) == 'table' then
		for key, value in pairs(raw.profile) do
			if PARTS[key] and type(value) == 'table' then
				found.profile[key] = Fit(value, Core.profile[key])
				found.parts[#found.parts + 1] = key
			end
		end
	end
	if #found.parts == 0 then
		return nil, 'There are no settings in this text.'
	end
	table.sort(found.parts)
	return found
end

--- A profile name that is free, close to the wanted one.
function Share.FreeName(wanted)
	wanted = Name(wanted)
	if wanted == '' then
		wanted = 'Imported'
	end
	local name, n = wanted, 1
	while Core.db.profiles[name] do
		n = n + 1
		name = wanted .. ' ' .. n
	end
	return name
end

--- Makes the new profile and switches to it. Returns true, or false and what is wrong.
function Share.Import(found, name)
	name = Name(name)
	if name == '' then
		return false, 'Type a name for the new profile.'
	end
	if not Core:ImportProfile(name, found.profile) then
		return false, 'A profile named "' .. name .. '" already exists: choose another name.'
	end
	return true
end

-- The window ----------------------------------------------------------------------------------------------------------

local function Text(parent, font, x, y)
	local text = parent:CreateFontString(nil, 'ARTWORK', font)
	text:SetPoint('TOPLEFT', x, y)
	text:SetJustifyH('LEFT')
	return text
end

local function Push(parent, label, width, onClick)
	local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
	button:SetSize(width, 24)
	button:SetText(label)
	button:SetScript('OnClick', onClick)
	return button
end

local box
local function Box()
	if box then
		return box
	end
	box = CreateFrame('Frame', 'ApakUI_Share', _G.ApakUI_Options or UIParent)
	box:Hide()
	box:SetFrameStrata('FULLSCREEN_DIALOG')
	box:EnableMouse(true)
	box:SetSize(520, 380)
	box:SetPoint('CENTER', UIParent, 'CENTER')
	box:SetBackdrop({
		bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
		edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]],
		edgeSize = 32, insets = { left = 11, right = 11, top = 11, bottom = 11 },
	})
	box:SetBackdropColor(0.05, 0.05, 0.07, 1)
	box.title = Text(box, 'GameFontNormalLarge', 20, -20)
	box.hint = Text(box, 'GameFontDisableSmall', 20, -42)
	local close = CreateFrame('Button', nil, box, 'UIPanelCloseButton')
	close:SetPoint('TOPRIGHT', -4, -4)

	local area = CreateFrame('Frame', nil, box)
	area:SetPoint('TOPLEFT', 20, -60)
	area:SetSize(480, 190)
	area:SetBackdrop({
		bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
		edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
		edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	area:SetBackdropColor(0, 0, 0, 0.6)
	area:SetBackdropBorderColor(0.65, 0.65, 0.7)
	local scroll = CreateFrame('ScrollFrame', 'ApakUI_ShareScroll', area, 'UIPanelScrollFrameTemplate')
	scroll:SetPoint('TOPLEFT', 8, -8)
	scroll:SetSize(440, 174)
	local edit = CreateFrame('EditBox', nil, scroll)
	edit:SetMultiLine(true)
	edit:SetMaxLetters(0)
	edit:SetAutoFocus(false)
	edit:SetFontObject(ChatFontSmall or GameFontHighlightSmall)
	edit:SetSize(440, 174)
	scroll:SetScrollChild(edit)
	-- (a click anywhere in the area goes into the box)
	area:EnableMouse(true)
	area:SetScript('OnMouseDown', function()
		edit:SetFocus()
	end)
	edit:SetScript('OnEscapePressed', function()
		box:Hide()
	end)
	box.edit = edit

	box.result = Text(box, 'GameFontHighlightSmall', 20, -258)
	box.result:SetWidth(480)
	box.nameLabel = Text(box, 'GameFontNormalSmall', 20, -306)
	box.nameLabel:SetText('Name of the new profile')
	local name = CreateFrame('EditBox', nil, box, 'InputBoxTemplate')
	name:SetPoint('TOPLEFT', 26, -324)
	name:SetSize(220, 20)
	name:SetAutoFocus(false)
	name:SetMaxLetters(40)
	name:SetScript('OnEnterPressed', name.ClearFocus)
	name:SetScript('OnEscapePressed', name.ClearFocus)
	box.name = name

	box.add = Push(box, 'Import profile', 160, function()
		if not box.found then
			return
		end
		local wanted = box.name:GetText()
		local done, problem = Share.Import(box.found, wanted)
		if not done then
			box.result:SetText('|cffff4040' .. problem .. '|r')
			return
		end
		box.found = nil
		box.add:Hide()
		box.name:Hide()
		box.nameLabel:Hide()
		box.reload:Show()
		box.result:SetText('|cff33ff99Imported.|r You are now using the new profile. Reload the interface so everything follows it.')
	end)
	box.add:SetPoint('BOTTOMRIGHT', -20, 22)
	box.reload = Push(box, 'Reload interface', 160, function()
		if box.reload:IsShown() and ReloadUI then
			ReloadUI()
		end
	end)
	box.reload:SetPoint('BOTTOMRIGHT', -20, 22)

	-- (a long paste changes the text many times: it is read once, on the next frame)
	local function Check()
		box:SetScript('OnUpdate', nil)
		local text = edit:GetText()
		local found, problem
		if text:match('%S') then
			found, problem = Share.Parse(text)
		end
		box.found = found
		if found then
			box.result:SetText('Settings for: |cff33ff99' .. Names(found.parts) .. '|r')
			box.name:SetText(Share.FreeName(found.name))
		else
			box.result:SetText(problem and ('|cffff4040' .. problem .. '|r') or '')
		end
		box.add:SetEnabled(found ~= nil)
	end
	edit:SetScript('OnTextChanged', function(self)
		if box.text then
			-- (an export: the text stays as it is, selected)
			if self:GetText() ~= box.text then
				self:SetText(box.text)
				self:HighlightText()
			end
		elseif not box.reload:IsShown() then
			box:SetScript('OnUpdate', Check)
		end
	end)
	box:SetScript('OnHide', function()
		box:SetScript('OnUpdate', nil)
		box.found, box.text = nil, nil
		edit:SetText('')
		edit:ClearFocus()
		box.name:ClearFocus()
	end)
	ns.shareBox = box
	return box
end

local function Open(title, hint, text)
	local share = Box()
	share:Hide()
	share.text = text
	share.title:SetText(title)
	share.hint:SetText(hint)
	share.result:SetText('')
	share.name:SetText('')
	share.name:SetShown(not text)
	share.nameLabel:SetShown(not text)
	share.add:SetShown(not text)
	share.add:SetEnabled(false)
	share.reload:Hide()
	share:Show()
	share.edit:SetText(text or '')
	share.edit:SetFocus()
	if text then
		share.edit:HighlightText()
		share.result:SetText(#text .. ' characters.')
	end
end

function Share.OpenExport()
	Open('Export: ' .. Core:GetProfileName(), 'Press Ctrl+C to copy, then paste it wherever you like.', Share.Export())
end

function Share.OpenImport()
	Open('Import a profile', 'Click in the box and press Ctrl+V. A new profile is made and you switch to it; the ones you have stay as they are.')
end
