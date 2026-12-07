--[[ The ApakUI minimap button: a small button: left click opens the settings window (/apaui), right click unlocks the frames (or locks them again). Its picture is the
owner's logo, a rounded square (Media/ApakUI.tga). It sits on the map's ring (an angle you can set); the icon grabber
collects it with the other minimap buttons when that is on. Not protected, so it works in combat too. --]]

local _, ns = ...
local Core = ApakUI

local ICON = [[Interface\AddOns\ApakUI_Minimap\Media\ApakUI]]
local button

local function Place()
	if not (button and button:GetParent() == Minimap) then
		return -- the grabber has it
	end
	local angle = math.rad(ns.db.buttonAngle or 215)
	local radius = (ns.db.size or 160) / 2 + 4
	button:ClearAllPoints()
	button:SetPoint('CENTER', Minimap, 'CENTER', math.cos(angle) * radius, math.sin(angle) * radius)
end

local function Build()
	if button then
		return button
	end
	button = CreateFrame('Button', 'ApakUI_MinimapButton', Minimap)
	button:SetSize(31, 31)
	button:SetFrameLevel(Minimap:GetFrameLevel() + 6)
	button.icon = button:CreateTexture(nil, 'ARTWORK')
	button.icon:SetTexture(ICON)
	button.icon:SetSize(22, 22)
	button.icon:SetPoint('CENTER')
	button.light = button:CreateTexture(nil, 'HIGHLIGHT')
	button.light:SetTexture([[Interface\Minimap\UI-Minimap-ZoomButton-Highlight]])
	button.light:SetBlendMode('ADD')
	button.light:SetAllPoints()
	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	button:SetScript('OnClick', function(_, mouse)
		if mouse == 'RightButton' then
			-- right click: unlock the unit frames (or lock them again if they are unlocked)
			local UF = Core.UnitFrames
			if UF and UF.SetLocked and UF.db then
				UF.SetLocked(not UF.db.locked)
			end
		else
			Core:ToggleOptions()
		end
	end)
	button:SetScript('OnEnter', function(self)
		GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
		GameTooltip:AddLine('ApakUI')
		GameTooltip:AddLine('Left click: open the settings (/apaui)', 1, 1, 1)
		GameTooltip:AddLine('Right click: unlock / lock the frames', 1, 1, 1)
		GameTooltip:Show()
	end)
	button:SetScript('OnLeave', function()
		GameTooltip:Hide()
	end)
	return button
end

--- Shows or hides the button and puts it on the ring (when the grabber has not taken it).
function ns.ApplyButton()
	local shown = ns.db.apakButton ~= false
	if not shown then
		if button then
			button:Hide()
		end
		return
	end
	Build():Show()
	Place()
end

ns.ApplyButton()
