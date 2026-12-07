--[[ The animated eye of the group finder button: a sheet of 63 eye positions (8 x 8 frames,
Media/EyeSheet.tga, made by the owner with Claude, "EyeAnim") played in an 8 second loop:
centre 1 s, to the left 1 s, hold 1 s, to the right 1 s, hold 1 s, back to the centre 1 s, rest 2 s.
Only the eyeball is on the sheet: the border goes on top. It only runs while its frame is shown
(the game shows the group finder button only while you wait in a queue). --]]

local _, ns = ...

local COLS, FRAME_COUNT = 8, 63
local MID = (FRAME_COUNT - 1) / 2 -- 31: looking straight ahead
local INSET = 0.5 / 512            -- half a texel: a neighbour frame can't bleed in

-- { seconds, from, to } with the eye's place: 0 centre, +1 left, -1 right (from == to: hold).
local TIMELINE = {
	{ 1, 0, 0 }, { 1, 0, 1 }, { 1, 1, 1 }, { 1, 1, -1 }, { 1, -1, -1 }, { 1, -1, 0 }, { 2, 0, 0 },
}
local LOOP = 0
for _, step in ipairs(TIMELINE) do
	LOOP = LOOP + step[1]
end

local function Ease(t)
	return t * t * (3 - 2 * t)
end

local function PositionAt(t)
	for _, step in ipairs(TIMELINE) do
		local seconds, from, to = step[1], step[2], step[3]
		if t < seconds then
			return from == to and from or from + (to - from) * Ease(t / seconds)
		end
		t = t - seconds
	end
	return 0
end

local function Show(eye, index)
	if index == eye.index then
		return
	end
	eye.index = index
	local col, row = index % COLS, math.floor(index / COLS)
	local cell = 1 / COLS
	eye.texture:SetTexCoord(col * cell + INSET, (col + 1) * cell - INSET, row * cell + INSET, (row + 1) * cell - INSET)
end

local function OnUpdate(driver, elapsed)
	local eye = driver.eye
	local t = (eye.clock + elapsed) % LOOP
	eye.clock = t
	local index = math.floor((PositionAt(t) + 1) * MID + 0.5)
	Show(eye, math.max(0, math.min(FRAME_COUNT - 1, index)))
end

--- Makes an eye on `button`: `texture` is where it is drawn (the caller anchors and layers it),
--- the driver frame is the child that runs the loop while the button is shown.
function ns.CreateEye(button, layer, sublevel)
	local eye = { clock = 0 }
	eye.texture = button:CreateTexture(nil, layer or 'BACKGROUND', nil, sublevel or 5)
	eye.texture:SetTexture(ns.Media.Eye)
	local driver = CreateFrame('Frame', nil, button)
	driver.eye = eye
	driver:SetScript('OnUpdate', OnUpdate)
	eye.driver = driver
	Show(eye, MID)
	return eye
end
