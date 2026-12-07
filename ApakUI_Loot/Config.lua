--[[ Settings of the Loot Frames module.

Two things are placed: the loot ROLL windows (the game's GroupLootContainer: up to four windows, one above the other)
and the ALERTS (the pop-ups for achievements, loot won, a dungeon done...: the game's AlertFrame, which they stack
above). Each has its own place: the bottom centre of the stack on a point of the screen (nine points) and an offset
in screen px, and its own scale. The numbers are the same whatever the scale. --]]

local _, ns = ...

ns.Defaults = {
	roll = {
		point = 'BOTTOM', x = 0, y = 200, -- above the three rows of action bars
		scale = 1, opacity = 1,
		spacing = 100,                    -- px from one roll window to the next (the game's own: 100; a window is 67 high)
	},
	alerts = {
		point = 'BOTTOM', x = 0, y = 200,
		scale = 1,
	},
	-- The game stacks the alerts above the roll windows while those show. Off: the alerts stay where they are.
	alertsOnRolls = true,
}
