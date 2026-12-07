--[[ Paths and sizes of the Details skin. --]]

local _, ns = ...

ns.SKIN = 'ApakUI'
ns.BASE_SKIN = 'ElvUI Frame Style' -- (Details' own skin whose settings ours starts from: black, see-through, thin)

ns.Media = {
	Panel = [[Interface\AddOns\ApakUI_Details\Media\Panel]], -- the corners of the rounded frame (a copy of the Action Bars' one)
	Flat = [[Interface\Buttons\WHITE8X8]],                   -- the bars: a plain colour, like the unit frames' flat look
	FontName = 'Friz Quadrata TT',
	FontFile = [[Fonts\FRIZQT__.TTF]],
}

-- Media/Panel.tga (128 x 64): the outline's corner and the filled corner (the top left one; the others are it flipped).
ns.PanelArt = {
	ring = { 0.015625, 0.484375, 0.031250, 0.968750 },
	fill = { 0.515625, 0.984375, 0.031250, 0.968750 },
	thick = 0.25, -- the outline is this part of the corner thick
}

-- The window's frame: how far it reaches past the window (the top has room for the row of Details' buttons), the size of
-- the corners in px, and the colours (the same as the Action Bars' rounded frame).
ns.Frame = {
	pad = { left = 0, right = 0, top = 22, bottom = 0 }, -- (flush with the window at the sides and the bottom, so snapped windows touch)
	corner = 8,
	ring = { 0.42, 0.42, 0.47 },
	back = { 0.02, 0.02, 0.03 },
	backAlpha = 0.85,
}
