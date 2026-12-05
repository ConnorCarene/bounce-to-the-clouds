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

-- Developer tools. All off by default; they only ever run inside Studio.
Config.Dev = {
	-- Build the jump-measurement course (src/server/Dev/JumpLab) when a Studio playtest starts.
	JumpLab = false,
}

return Config
