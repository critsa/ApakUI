--[[ Defaults of OneBag: all the bags in one plain window (and the bank in another). What can be set (the Bags page of /apaui):
the size of a slot, the space between slots, the slots in a row, whether the bags are shown apart, the item level, selling the
grey items at a vendor, and the item totals of all the characters in the tooltips. --]]

local _, ns = ...

ns.Defaults = {
	size = 34,        -- a slot, px
	spacing = 1,      -- between slots, px
	columns = 14,     -- slots in a row
	bankColumns = 14, -- slots in a row in the bank window
	sortMode = 'default', -- the Sort button: the game's order ('default'), or reversed ('reverse')
	separate = false, -- each bag starts on a new row (with a small gap above it); off: one block of slots
	showIlvl = false, -- the item level of weapons and armour, in a corner of the slot
	autoSellJunk = true, -- sell the grey items when a vendor opens
	itemCounts = true,   -- item tooltips list the total of all the characters (bags, bank, guild bank, void storage)
	allRealms = false,   -- the gold and item tooltips: false = the characters of this realm, true = of every realm
	slotCornerStyle = 'radius', slotCornerSize = 3,   -- the corners of the slots: 'radius' (rounded) or 'bevel' (cut), px at a 36 px slot
	frameCornerStyle = 'radius', frameCornerSize = 3, -- the corners of the windows
	-- where the windows hang from the screen (a point of the window on the same point of the screen, then x / y)
	bags = { point = 'RIGHT', x = -129, y = -18 },
	bank = { point = 'CENTER', x = 114, y = 114 },
}

-- The corners of the slots and of the windows: plain lines and four corner pictures (Shapes.lua). The pictures are those of
-- ApakUI_Bags (its folder only has to be there; the module need not be loaded).
ns.Media = { Shapes = [[Interface\AddOns\ApakUI_Bags\Media\]] }
ns.FRAME_LINE = { 0.5, 0.5, 0.5 } -- the outline of a window (#808080, as the Action Bars)
