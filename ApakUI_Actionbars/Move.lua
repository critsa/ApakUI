--[[ Dragging a sample with the mouse while the unit frames are unlocked (the extra action button, the encounter
  bar). Dropping it turns "Place it myself" on and saves where it stands, in the same settings the sliders use:
  <prefix>Move, <prefix>Point, <prefix>X, <prefix>Y. --]]

local _, ns = ...

-- Where `point` of a box of this size is, counted from the box's own bottom left corner.
local function Anchor(point, width, height)
	local x = (point:find('LEFT') and 0) or (point:find('RIGHT') and width) or width / 2
	local y = (point:find('BOTTOM') and 0) or (point:find('TOP') and height) or height / 2
	return x, y
end

--- The offsets (x, y) that put `frame`'s `point` where it stands now, measured from the same point of the
-- screen, in the frame's own units (what SetPoint wants). nil when the frame has no place yet.
function ns.OffsetOf(frame, point)
	local ui = UIParent
	local ratio = frame:GetEffectiveScale() / ui:GetEffectiveScale()
	local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
	if not (left and right and bottom and top) then
		return
	end
	left, right, bottom, top = left * ratio, right * ratio, bottom * ratio, top * ratio
	local fx, fy = Anchor(point, right - left, top - bottom)
	local ux, uy = Anchor(point, ui:GetWidth(), ui:GetHeight())
	return (left + fx - ux) / ratio, (bottom + fy - uy) / ratio
end

--- Makes `preview` draggable; on drop saves the place under `prefix` and runs `apply`.
function ns.MakeDraggable(preview, prefix, apply)
	preview:SetMovable(true)
	preview:EnableMouse(true)
	preview:RegisterForDrag('LeftButton')
	preview:SetClampedToScreen(true)
	preview:SetScript('OnDragStart', function(self)
		self:StartMoving()
	end)
	preview:SetScript('OnDragStop', function(self)
		self:StopMovingOrSizing()
		local db = ns.db
		local point = db[prefix .. 'Point'] or 'BOTTOM'
		local x, y = ns.OffsetOf(self, point)
		if x then
			db[prefix .. 'Move'] = true
			db[prefix .. 'Point'] = point
			db[prefix .. 'X'], db[prefix .. 'Y'] = math.floor(x + 0.5), math.floor(y + 0.5)
			db[prefix .. 'Set'] = true
		end
		apply() -- (also puts the sample back on the real thing)
	end)
end

-- The micro menu and the bags -------------------------------------------------------------------------------
-- While the unit frames are unlocked a coloured box shows over each of them. Drag it and the menu / the bags go
-- with it: the place is saved as the same X and Y the sliders of "Bags & Micromenu" use (from the bottom right corner of the
-- screen), and the box follows the real thing (ns.ApplyMenu places it).
local MICRO_BUTTONS = {
	'CharacterMicroButton', 'SpellbookMicroButton', 'TalentMicroButton', 'AchievementMicroButton',
	'QuestLogMicroButton', 'GuildMicroButton', 'LFDMicroButton', 'CollectionsMicroButton',
	'EJMicroButton', 'StoreMicroButton', 'MainMenuMicroButton',
}
local BAG_BUTTONS = {
	'MainMenuBarBackpackButton', 'CharacterBag0Slot', 'CharacterBag1Slot', 'CharacterBag2Slot', 'CharacterBag3Slot',
}

local handles = {} -- key -> the box
ns.MenuHandles = handles -- (for the simulator)
local wantedHandles = false

--- The box round the buttons that are on screen now, in UIParent's units (left, bottom, width, height), or nil.
local function BoundsOf(names)
	local ui = UIParent:GetEffectiveScale()
	local left, bottom, right, top
	for _, name in ipairs(names) do
		local frame = _G[name]
		if frame and frame:IsShown() and frame:GetLeft() then
			local ratio = frame:GetEffectiveScale() / ui
			local l, b, r, t = frame:GetLeft() * ratio, frame:GetBottom() * ratio, frame:GetRight() * ratio, frame:GetTop() * ratio
			left, bottom = math.min(left or l, l), math.min(bottom or b, b)
			right, top = math.max(right or r, r), math.max(top or t, t)
		end
	end
	if left then
		return left, bottom, right - left, top - bottom
	end
end

local function Handle(key, title, names, xKey, yKey)
	if handles[key] then
		return handles[key]
	end
	local box = CreateFrame('Frame', nil, UIParent)
	box:SetFrameStrata('HIGH')
	box:SetBackdrop({
		bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
		edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
		edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	box:SetBackdropColor(0.15, 0.55, 0.9, 0.35)
	box:SetBackdropBorderColor(0.3, 0.75, 1, 1)
	box.label = box:CreateFontString(nil, 'OVERLAY')
	box.label:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
	box.label:SetPoint('BOTTOM', box, 'TOP', 0, 2)
	box.label:SetText(title .. '  (drag to move)')
	box.names = names
	box:SetMovable(true)
	box:EnableMouse(true)
	box:RegisterForDrag('LeftButton')
	box:SetClampedToScreen(true)
	box:SetScript('OnDragStart', function(self)
		self:StartMoving()
	end)
	box:SetScript('OnDragStop', function(self)
		self:StopMovingOrSizing()
		-- The buttons hang from the screen's bottom right corner by this box's bottom right: that is the place.
		local x, y = ns.OffsetOf(self, 'BOTTOMRIGHT')
		if x then
			ns.db[xKey], ns.db[yKey] = math.floor(x + 0.5), math.floor(y + 0.5)
		end
		if ns.ApplyMenu then
			ns.ApplyMenu() -- (also puts the box back on the buttons)
		end
	end)
	box:Hide()
	handles[key] = box
	return box
end

--- Puts the boxes on the buttons (or hides them).
local function PlaceHandles()
	for _, spec in ipairs({
		{ 'micro', 'Micro menu', MICRO_BUTTONS, 'microX', 'microY' },
		{ 'bags', 'Bags', BAG_BUTTONS, 'bagsX', 'bagsY' },
	}) do
		local box = Handle(spec[1], spec[2], spec[3], spec[4], spec[5])
		local left, bottom, width, height
		if wantedHandles then
			left, bottom, width, height = BoundsOf(spec[3])
		end
		if left then
			box:ClearAllPoints()
			box:SetSize(width + 6, height + 6)
			box:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', left - 3, bottom - 3)
			box:Show()
		else
			box:Hide()
		end
	end
end

--- Shows or hides the boxes (the unit frames are unlocked, with their "bars" part ticked).
function ns.SetMenuPreview(show)
	wantedHandles = show and true or false
	PlaceHandles()
end

if ns.ApplyMenu then
	hooksecurefunc(ns, 'ApplyMenu', PlaceHandles)
end

local Core = ApakUI
local UF = Core and Core.UnitFrames
if UF and UF.SetLocked then
	hooksecurefunc(UF, 'SetLocked', function()
		ns.SetMenuPreview(UF.db and not UF.db.locked and UF.GroupConfig('bars'))
	end)
	if UF.db and not UF.db.locked then
		ns.SetMenuPreview(UF.GroupConfig('bars'))
	end
end
