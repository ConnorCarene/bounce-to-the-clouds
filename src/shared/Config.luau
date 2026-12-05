-- Shared constants used by server and client.
local Config = {}

Config.GameName = "Bounce To The Clouds"

-- Developer tools. All off by default; they only ever run inside Studio.
Config.Dev = {
	-- Build the jump-measurement course (src/server/Dev/JumpLab) when a Studio playtest starts.
	JumpLab = false,
}

return Config
