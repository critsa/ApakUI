--[[ The /apaui window: a list of pages on the left, the open page on the right.
Like SuF, the list has top-level pages (General...) and groups with their own
heading (Units ▸ Player, Pet...).
Each page file adds itself with Options:AddPage, so page files never call each
other. A page is only built the first time it is opened, and the whole window
only loads when /apaui is typed, so it costs nothing in play.
The window can be made taller or shorter from its corner; what does not fit scrolls. Its height, its place and the
folded groups of the list are kept for the whole account (ApakUIDB.optionsWindow, not part of a profile).
--]]

local _, ns = ...
local Core = ApakUI
local Options = {}
Core.Options = Options
ns.Options = Options

local PAGES = {} -- in the order they were added = the order of the list
local window, pages, navButtons = nil, {}, {}
local selected -- key of the open page
-- Pages with children (a `parent` key) can be folded: collapsed[key] = true hides the children.
-- They start folded; opening a child page unfolds its parent.
local collapsed = { actionbars = true }

-- The pages that belong to a module (their child pages go with them).
local MODULE_OF = {
	global = 'UnitFrames', actionbars = 'Actionbars', minimap = 'Minimap', progress = 'Progress',
	lootframes = 'Loot', bags = 'Bags',
}

-- Turned off and not loaded. (One just ticked off in General is still running: its pages stay until the reload.)
local function ModuleOff(key)
	if not (key and Core.db and not Core:IsModuleEnabled(key)) then
		return false
	end
	return not (Core[key] or (key == 'Bags' and Core.OneBag))
end

local WIDTH, MIN_HEIGHT, DEFAULT_HEIGHT = 906, 460, 720
local PAGE_WIDTH = 646 -- the room the pages are laid out for

-- The saved height, place and folded groups.
local function Saved()
	if not Core.db then
		return {}
	end
	Core.db.optionsWindow = Core.db.optionsWindow or {}
	return Core.db.optionsWindow
end

local function SaveFolded()
	local folded = {}
	for key, value in pairs(collapsed) do
		folded[key] = value
	end
	Saved().collapsed = folded
end

--- Adds a page to the list. `build(frame, page)` fills it in the first time it
-- opens. `group` (optional) puts it, indented, under a heading of that name; `parent` (a page's key) puts it,
-- indented, right under that page without a heading of its own (add it after its parent).
function Options:AddPage(key, title, build, group, parent)
	PAGES[#PAGES + 1] = { key = key, title = title, build = build, group = group, parent = parent }
end

-- The page of a module that is off: only the way to turn it on.
local function OffPage(frame, page)
	ns.Heading(frame, page.title)
	ns.Label(frame, 'This part of ApakUI is turned off, so it has no settings now.', 16, -50, 'GameFontHighlight')
	local button
	button = ns.Button(frame, 'Turn it on', 16, -80, function()
		Core:SetModuleEnabled(MODULE_OF[page.key], true)
		ns.NoteReload(page.key, false, true) -- (the Reload button of the window shows)
		button:SetText('On after a reload')
		button:SetEnabled(false)
	end)
	Options.enableButton = button
end

--- Opens a page (builds it first if it was never opened).
function Options:Select(key)
	selected = key
	for _, page in ipairs(PAGES) do
		if page.key == key and page.parent and collapsed[page.parent] then
			collapsed[page.parent] = false -- a child page opens: unfold its parent
			SaveFolded()
			Options:Relayout()
		end
	end
	for _, page in ipairs(PAGES) do
		local frame = pages[page.key]
		if page.key == key and not page.built then
			page.built = true
			if page.off then
				OffPage(frame, page)
			else
				page.build(frame, page)
			end
			ns.AutoRule(frame) -- (a divider between two columns, when it has them)
		end
		frame:SetShown(page.key == key)
		navButtons[page.key].highlight:SetShown(page.key == key)
	end
	Options:ScrollToTop()
	ns.Remeasure()
end

local ROW = 24
-- The look of the game's own option windows: a framed window with a title plate on top, the list of pages in
-- a box of its own on the left and the page in a box of its own on the right.
local listPanel, pageHost
local listScroll, listContent, pageScroll, pageContent

local function Panel(parent)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetBackdrop({
		bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
		edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
		edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0, 0, 0, 0.45)
	frame:SetBackdropBorderColor(0.65, 0.65, 0.7)
	return frame
end

local function NavButton(page, y, indent)
	local button = CreateFrame('Button', nil, listContent)
	button:SetSize(158 - indent, ROW - 2)
	button:SetPoint('TOPLEFT', 8 + indent, y)
	button:SetNormalFontObject('GameFontNormal')
	button:SetHighlightFontObject('GameFontHighlight')
	button:SetText(page.title)
	button:GetFontString():SetPoint('LEFT', 8, 0)
	button.highlight = button:CreateTexture(nil, 'BACKGROUND')
	button.highlight:SetAllPoints()
	button.highlight:SetColorTexture(0.2, 0.35, 0.6, 0.6)
	button:SetScript('OnClick', function()
		Options:Select(page.key)
	end)
	navButtons[page.key] = button
end

--- Puts the buttons of the list in order, leaving out the children of a folded page.
function Options:Relayout()
	local rows = 0
	for _, page in ipairs(PAGES) do
		if navButtons[page.key] and not page.hidden and not (page.parent and collapsed[page.parent]) then
			rows = rows + 1
		end
	end
	-- A scrollbar only when the list does not fit; the buttons make room for it.
	local need = rows * ROW + 4
	local scrolls = need > (window:GetHeight() or 0) - 76
	local width = scrolls and 140 or 164
	listScroll:ClearAllPoints()
	listScroll:SetPoint('TOPLEFT', 0, -6)
	listScroll:SetPoint('BOTTOMRIGHT', scrolls and -28 or -4, 6)
	listContent:SetSize(width + 4, need)
	local y = -2
	for _, page in ipairs(PAGES) do
		local button = navButtons[page.key]
		if button then
			local show = not page.hidden and not (page.parent and collapsed[page.parent])
			button:SetShown(show)
			if show then
				local indent = (page.group or page.parent) and 12 or 0
				button:ClearAllPoints()
				button:SetPoint('TOPLEFT', 6 + indent, y)
				button:SetWidth(width - 6 - indent)
				y = y - ROW
			end
			if page.toggle then
				page.toggle:SetText(collapsed[page.key] and '+' or '-')
			end
		end
	end
end

-- The space on the right where a page goes (empty until the page is built).
local function NewPageFrame()
	local frame = CreateFrame('Frame', nil, pageContent)
	frame:SetAllPoints()
	frame:Hide()
	return frame
end

-- How far down the page really goes. Plain frames are only boxes for other things (some are as tall as the page,
-- or taller than what they hold), so they are looked into; controls and texts are what counts.
local function Lowest(frame, lowest)
	if not (frame.GetChildren and frame.GetRegions) then
		return lowest
	end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:GetObjectType() == 'FontString' and region:IsShown() and (region:GetText() or '') ~= '' then
			local bottom = region:GetBottom()
			if bottom and bottom < lowest then
				lowest = bottom
			end
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsShown() then
			local kind = child:GetObjectType()
			if kind == 'Frame' then
				lowest = Lowest(child, lowest)
			else
				local bottom = child:GetBottom()
				-- A list with a scrollbar of its own stretches to the bottom of the page: it only asks for some room.
				if kind == 'ScrollFrame' and child:GetNumPoints() > 1 then
					bottom = child:GetTop() and child:GetTop() - 200
				end
				if bottom and bottom < lowest then
					lowest = bottom
				end
			end
		end
	end
	return lowest
end

local function Measure()
	local page = selected and pages[selected]
	if not (page and window:IsShown()) then
		return
	end
	local view = pageScroll:GetHeight() or 0
	local before = pageScroll:GetVerticalScroll() or 0
	pageContent:SetHeight(view) -- first as tall as what shows, so nothing stretched counts the old height
	local top = pageContent:GetTop()
	if not top then
		return
	end
	local need = math.max(view, top - Lowest(page, top) + 16)
	pageContent:SetHeight(need)
	pageScroll:UpdateScrollChildRect()
	pageScroll:SetVerticalScroll(math.max(0, math.min(before, need - view)))
end

-- Once, on the next frame, however many things changed (the layout is settled by then).
local waiting = false
ns.OnRemeasure = function()
	if waiting or not window then
		return
	end
	waiting = true
	C_Timer.After(0, function()
		waiting = false
		Measure()
	end)
end

function Options:ScrollToTop()
	if pageScroll then
		pageScroll:SetVerticalScroll(0)
	end
end

-- A scroll frame with the game's scrollbar, shown only when there is something to scroll.
-- (The template needs a name: its parts are found by it.)
local function Scroller(name, parent)
	local scroll = CreateFrame('ScrollFrame', name, parent, 'UIPanelScrollFrameTemplate')
	scroll.scrollBarHideable = 1
	local content = CreateFrame('Frame', nil, scroll)
	content:SetSize(10, 10)
	scroll:SetScrollChild(content)
	-- An open menu does not move with the page.
	scroll:HookScript('OnMouseWheel', function()
		CloseDropDownMenus()
	end)
	return scroll, content
end

-- On every page: Unlock / Lock (top right), and Reload (top left) when a change is waiting for one.
local function TopButtons(close)
	local UF = Core.UnitFrames
	if UF and UF.db and UF.SetLocked then
		local unlock = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
		unlock:SetSize(120, 22)
		unlock:SetPoint('RIGHT', close, 'LEFT', -2, 0)
		local function Text()
			unlock:SetText(UF.db.locked and 'Unlock frames' or 'Lock frames')
		end
		unlock:SetScript('OnClick', function()
			UF.SetLocked(not UF.db.locked)
			Text()
		end)
		unlock:SetScript('OnShow', Text)
		hooksecurefunc(UF, 'SetLocked', Text) -- (also locked from its own window, or when combat starts)
		Text()
		Options.unlockButton = unlock
	end
	local reload = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
	reload:SetSize(150, 22)
	reload:SetPoint('TOPLEFT', 18, -17)
	reload:SetScript('OnClick', function()
		ReloadUI()
	end)
	reload:Hide()
	Options.reloadButton = reload
	ns.OnReloadCount = function(count)
		reload:SetText('Reload UI (' .. count .. ')')
		reload:SetShown(count > 0)
	end
end

local function SaveWindow()
	local saved = Saved()
	saved.height, saved.left, saved.top = window:GetHeight(), window:GetLeft(), window:GetTop()
end

-- The saved size and place, and the corner that makes the window taller or shorter.
local function Sizing()
	local screen = math.max(MIN_HEIGHT, math.floor(UIParent:GetHeight() or DEFAULT_HEIGHT))
	local saved = Saved()
	local height = saved.height or math.min(DEFAULT_HEIGHT, math.floor(screen * 0.85))
	window:SetSize(WIDTH, math.max(MIN_HEIGHT, math.min(screen, height)))
	window:ClearAllPoints()
	if saved.left and saved.top then
		window:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', saved.left, saved.top)
	else
		window:SetPoint('CENTER')
	end
	window:SetClampedToScreen(true)
	window:SetResizable(true)
	window:SetMinResize(WIDTH, MIN_HEIGHT)
	window:SetMaxResize(WIDTH, screen)

	local grip = CreateFrame('Button', nil, window)
	grip:SetSize(16, 16)
	grip:SetPoint('BOTTOMRIGHT', -5, 5)
	grip:SetFrameLevel(window:GetFrameLevel() + 10)
	grip:SetNormalTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up]])
	grip:SetHighlightTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Highlight]])
	grip:SetPushedTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Down]])
	grip:SetScript('OnMouseDown', function()
		CloseDropDownMenus()
		window:StartSizing('BOTTOMRIGHT')
	end)
	grip:SetScript('OnMouseUp', function()
		window:StopMovingOrSizing()
		SaveWindow()
		Options:Relayout()
		ns.Remeasure()
	end)
end

local function Build()
	window = CreateFrame('Frame', 'ApakUI_Options', UIParent)
	window:SetFrameStrata('DIALOG')
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag('LeftButton')
	window:SetScript('OnDragStart', window.StartMoving)
	window:SetScript('OnDragStop', function()
		window:StopMovingOrSizing()
		SaveWindow()
	end)
	window:SetScript('OnShow', ns.Remeasure)
	for key, value in pairs(Saved().collapsed or {}) do
		collapsed[key] = value
	end
	Sizing()
	window:SetBackdrop({
		bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
		edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]],
		edgeSize = 32, insets = { left = 11, right = 11, top = 11, bottom = 11 },
	})
	window:SetBackdropColor(0.07, 0.07, 0.09, 0.97)
	tinsert(UISpecialFrames, 'ApakUI_Options')

	-- 1: the title plate on the top edge
	local header = window:CreateTexture(nil, 'ARTWORK')
	header:SetTexture([[Interface\DialogFrame\UI-DialogBox-Header]])
	header:SetSize(300, 64)
	header:SetPoint('TOP', 0, 12)
	local title = window:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
	title:SetPoint('TOP', header, 'TOP', 0, -14)
	title:SetText('ApakUI')

	local close = CreateFrame('Button', nil, window, 'UIPanelCloseButton')
	close:SetPoint('TOPRIGHT', -4, -4)

	TopButtons(close)

	-- 2: the list of pages, in a box of its own. 3: the page, in a box of its own.
	listPanel = Panel(window)
	listPanel:SetPoint('TOPLEFT', 18, -46)
	listPanel:SetPoint('BOTTOMLEFT', 18, 18)
	listPanel:SetWidth(176)
	pageHost = Panel(window)
	pageHost:SetPoint('TOPLEFT', listPanel, 'TOPRIGHT', 6, 0)
	pageHost:SetPoint('BOTTOMRIGHT', -18, 18)
	listScroll, listContent = Scroller('ApakUI_OptionsListScroll', listPanel)
	pageScroll, pageContent = Scroller('ApakUI_OptionsPageScroll', pageHost)
	pageScroll:SetPoint('TOPLEFT', 8, -8)
	pageScroll:SetPoint('BOTTOMRIGHT', -34, 8) -- (the scrollbar stands right of the page)
	pageContent:SetSize(PAGE_WIDTH, 10)

	local hasChildren, off = {}, {}
	for _, page in ipairs(PAGES) do
		page.off = ModuleOff(MODULE_OF[page.key])
		off[page.key] = page.off
		page.hidden = page.parent and off[page.parent] or false
		if page.parent and not page.hidden then
			hasChildren[page.parent] = true
		end
	end
	for _, page in ipairs(PAGES) do
		NavButton(page, 0, (page.group or page.parent) and 12 or 0)
		if page.off then
			navButtons[page.key]:SetNormalFontObject('GameFontDisable')
			navButtons[page.key]:SetText(page.title .. ' (off)')
		end
		pages[page.key] = NewPageFrame() -- empty until first opened
	end

	-- A page with children gets a +/- in front of its name: it shows or hides the pages under it.
	for _, page in ipairs(PAGES) do
		if hasChildren[page.key] then
			local button = navButtons[page.key]
			button:GetFontString():SetPoint('LEFT', 24, 0)
			local toggle = CreateFrame('Button', nil, button)
			toggle:SetSize(18, ROW - 2)
			toggle:SetPoint('LEFT', 4, 0)
			toggle:SetNormalFontObject('GameFontNormal')
			toggle:SetHighlightFontObject('GameFontHighlight')
			toggle:SetText(collapsed[page.key] and '+' or '-')
			toggle:SetScript('OnClick', function()
				collapsed[page.key] = not collapsed[page.key]
				SaveFolded()
				Options:Relayout()
			end)
			page.toggle = toggle
		end
	end
	Options:Relayout()
	Options:Select(PAGES[1].key)
end

-- Pages remember the settings they were built with. After a profile change
-- they are thrown away and built again (empty frames, only when opened).
ApakUI:OnProfileChanged(function()
	if not window then
		return
	end
	for _, page in ipairs(PAGES) do
		if page.built then
			pages[page.key]:Hide()
			pages[page.key] = NewPageFrame()
			page.built = false
		end
	end
	Options:Select(selected)
end)

function Options:Toggle()
	if not window then
		Build()
		window:Show()
	else
		window:SetShown(not window:IsShown())
	end
end
