-- Shared constants used by server and client.
local Config = {}

Config.GameName = "Bounce To The Clouds"

-- Jump assists (src/client/Movement/JumpAssist). Times are in seconds.
-- See docs/jump-measurements.md: the engine itself still accepts a jump for ~50 ms after the floor
-- is lost, so CoyoteTime is the total window measured from floor loss, not extra time on top.
Config.Movement = {
	-- A jump pressed this long after walking off an edge still fires.
	CoyoteTime = 0.12,
	-- A jump pressed this long before landing fires on landing.
	JumpBuffer = 0.15,
	-- Touch auto-jump (jumping when walking into an obstacle) is off: it fights obby precision.
	AutoJump = false,
}

-- World layout. The plan stacks the layers in one shared column above the hub, ~1,024 studs apart,
-- so a player never has two layers streamed in at once (design-plan.md §8).
-- Layer 1 (Meadow Hills) is the exception: it starts at ground level next to the hub, so a new
-- player can walk to it in the first minute (§3). Its climb tops out 18 studs up. Layer 2 and up sit
-- at (n - 1) * LayerSpacing and are reached with the Sky Spring.
Config.World = {
	LayerSpacing = 1024,
	Layers = {
		{ name = "Meadow Hills", baseY = 0 },
		{ name = "Kite Cliffs", baseY = 1024 },
	},
}

-- Developer tools. All off by default; they only ever run inside Studio.
Config.Dev = {
	-- Build the jump-measurement course (src/server/Dev/JumpLab) when a Studio playtest starts.
	JumpLab = false,
	-- Rebuild the graybox (src/server/Dev/GrayboxBuilder) when a Studio playtest starts. The graybox
	-- normally lives in the place (built once in Edit mode); this is only for quick layout iteration.
	Graybox = false,
}

return Config
