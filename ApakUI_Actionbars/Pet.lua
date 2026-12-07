--[[ Samples of the pet bar and the exit-vehicle button, shown while the unit frames are unlocked (the game shows
  them only with a pet / inside a vehicle). They stand where the real ones go (the bars' Position settings), so
  they can be set up without a pet. Nothing here is secure: it is only pictures on frames of our own. --]]

local _, ns = ...
local Core = ApakUI

local previews = {}
local wanted = false

local function NewPreview(text)
	local preview = CreateFrame('Frame', nil, UIParent)
	preview:SetFrameStrata('HIGH')
	preview:Hide()
	preview.label = preview:CreateFontString(nil, 'OVERLAY')
	preview.label:SetFont(STANDARD_TEXT_FONT, 14, 'OUTLINE')
	preview.label:SetPoint('BOTTOM', preview, 'TOP', 0, 4)
	preview.label:SetText(text)
	return preview
end

local function Place(preview, key)
	local left, top, width, height = ns.OuterRect(key)
	if not left then
		return false
	end
	preview:ClearAllPoints()
	preview:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left, top)
	preview:SetSize(width, height)
	return true
end

-- The pet bar: the panel and ten empty buttons.
local function UpdatePet()
	local preview = previews.pet
	if not preview then
		preview = NewPreview('Pet bar')
		preview.panel = ns.Panel(preview)
		preview.panel:SetAllPoints(preview)
		preview.panel:SetLevel(preview:GetFrameLevel())
		preview.slots = {}
		for index = 1, 10 do
			local slot = CreateFrame('Frame', nil, preview)
			slot:SetFrameLevel(preview:GetFrameLevel() + 3)
			slot.art, slot.border = slot:CreateTexture(nil, 'BACKGROUND'), ns.Shapes.Border(slot, 'ARTWORK', 0)
			slot.mask = ns.Shapes.Mask(slot, 'ARTWORK', 0)
			preview.slots[index] = slot
		end
		previews.pet = preview
	end
	local show = wanted and ns.db.petBar ~= false and _G.PetActionButton1 ~= nil
	if show then
		show = Place(preview, 'pet')
	end
	preview:SetShown(show)
	if not show then
		return
	end
	local db = ns.Get
	local size = _G.PetActionButton1:GetWidth()
	local gap = db('pet', 'buttonGap') or 6
	local margin = ns.Margin('pet')
	local vertical = ns.Vertical('pet')
	local empty = db('pet', 'empty')
	preview.panel:SetCorner(db('pet', 'frameCornerStyle'), db('pet', 'frameCornerSize') or 3)
	preview.panel:SetBorderColor(db('pet', 'frameColor'))
	preview.panel:SetBackAlpha((db('pet', 'backdropAlpha') or 100) / 100)
	local style = db('pet', 'cornerStyle') == 'bevel' and 'bevel' or 'radius'
	local own = db('pet', 'borderColor')
	local line = own and own.r and { own.r, own.g, own.b } or ns.RoundColor.ring
	preview.panel:SetShown(db('pet', 'background') and true or false)
	for index, slot in ipairs(preview.slots) do
		slot:SetSize(size, size)
		slot:ClearAllPoints()
		local step = (index - 1) * (size + gap)
		if vertical then
			slot:SetPoint('TOPLEFT', preview, 'TOPLEFT', margin, -(margin + step))
		else
			slot:SetPoint('TOPLEFT', preview, 'TOPLEFT', margin + step, -margin)
		end
		slot.border:Set(slot, style, db('pet', 'cornerSize') or 3, size / 36) -- (the outline, as on the buttons)
		slot.border:SetColor(line)
		if empty == 'wings' or empty == 'alliance' or empty == 'horde' then
			local scale = size / 36
			local n = ns.Shapes.Whole(db('pet', 'cornerSize') or 3)
			local inner = style == 'bevel' and (n * scale - 0.586 * ns.Shapes.THICK * scale + 0.4 * scale) or (n * scale - ns.Shapes.THICK * scale)
			ns.Shapes.Plate(slot.art, empty, slot, ns.Shapes.THICK * scale)
			slot.mask:Set(slot.art, style, math.max(0, inner), ns.RoundColor.dark) -- (the same cut corners as the buttons)
			slot.art:Show()
			slot.mask:Show()
		else
			slot.art:Hide()
			slot.mask:Hide()
		end
	end
end

-- The exit-vehicle button: the game's picture, where the button goes.
local function UpdateVehicle()
	local preview = previews.vehicle
	if not preview then
		preview = NewPreview('Exit vehicle')
		preview.icon = preview:CreateTexture(nil, 'ARTWORK')
		preview.icon:SetAllPoints()
		preview.icon:SetTexture([[Interface\Vehicles\UI-Vehicles-Button-Exit-Up]])
		preview.icon:SetTexCoord(0.140625, 0.859375, 0.140625, 0.859375)
		previews.vehicle = preview
	end
	local show = wanted and _G.MainMenuBarVehicleLeaveButton ~= nil
	if show then
		show = Place(preview, 'vehicle')
	end
	preview:SetShown(show)
end

--- Puts the samples where the settings say (and shows or hides them).
function ns.ApplyPetExtras()
	if not wanted and not previews.pet and not previews.vehicle then
		return
	end
	UpdatePet()
	UpdateVehicle()
end

function ns.SetPetPreview(show)
	wanted = show and true or false
	ns.ApplyPetExtras()
end

local UF = Core.UnitFrames
if UF and UF.SetLocked then
	hooksecurefunc(UF, 'SetLocked', function()
		-- (the unlock window can switch the "bars" part off: then the samples stay away)
		ns.SetPetPreview(UF.db and not UF.db.locked and UF.GroupConfig('bars'))
	end)
	if UF.db and not UF.db.locked then
		ns.SetPetPreview(UF.GroupConfig('bars'))
	end
end
