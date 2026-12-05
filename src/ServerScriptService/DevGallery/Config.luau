-- Studio-only development gallery configuration.
-- Flip ArenaOnly to false to restore every original design lab.
local ArenaOnly = true
return {
	Enabled = true,
	ArenaOnly = ArenaOnly,
	Origin = Vector3.new(6000, 120, 6000),
	Labs = {
		Tree = not ArenaOnly,
		Terrain = not ArenaOnly,
		Forest = not ArenaOnly,
		Weapons = true,
		Archive = not ArenaOnly,
	},
	Archive = {
		TreeStudies = false,
	},
}
