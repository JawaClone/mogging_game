--!strict
local GymConfig = {
	-- Default Stats
	DEFAULT_STRENGTH = 0,
	DEFAULT_MAX_STAMINA = 100,

	-- Sprinting Settings
	DEFAULT_SPEED = 16,
	SPRINT_SPEED = 28,
	SPRINT_STAMINA_COST = 15, -- Stamina cost per second

	-- Stamina Regeneration Settings
	STAMINA_REGEN_RATE = 10, -- Stamina points regenerated per second
	REGEN_COOLDOWN = 1.5, -- Seconds to wait before regenerating after consuming stamina

	-- Weight Training (Dumbbell) Settings
	TRAIN_STAMINA_COST = 12, -- Stamina cost per weight-lift rep
	TRAIN_STRENGTH_GAIN = 5, -- Base strength gain per rep
	TRAIN_COOLDOWN = 0.8, -- Seconds cooldown between reps
	TRAIN_ANIMATION_ID = "rbxassetid://87543898605881", -- Paste your Roblox Animation ID here (e.g. "rbxassetid://123456789")
}

return GymConfig
