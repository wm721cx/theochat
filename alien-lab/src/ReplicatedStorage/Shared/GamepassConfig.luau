--!nonstrict
-- ============================================================================
--  GAME PASS IDS — PUT YOUR REAL IDS HERE
-- ============================================================================
--  1. Publish the place, then in Creator Hub > your experience > Monetization >
--     Passes, create one pass per entry below.
--  2. Copy each pass's numeric ID into `Id` (replace the 0).
--  3. While an Id is 0, the shop shows that pass as "Not configured yet" and the
--     buy button is disabled — no fake purchase can happen.
--  Perks are deliberately non-pay-to-win: cosmetics, convenience, and one small
--  credit bonus.
-- ============================================================================

local GamepassConfig = {}

GamepassConfig.Order = { "VIP", "LabDecor", "ExtraLabSlots", "Emotes", "AlienSkins" }

GamepassConfig.Passes = {
	VIP = {
		Id = 0, -- << replace with your VIP pass id
		DisplayName = "VIP",
		Icon = "👑",
		Description = "Gold VIP nameplate, a gold sparkle trail, and +10% credits from all rewards.",
	},
	LabDecor = {
		Id = 0, -- << replace with your Lab Decor Pack pass id
		DisplayName = "Lab Decor Pack",
		Icon = "🪴",
		Description = "4 exclusive decorations for your lab: Neon sign, Alien Aquarium, Gold Alien Statue, Disco Floor.",
	},
	ExtraLabSlots = {
		Id = 0, -- << replace with your Extra Lab Slots pass id
		DisplayName = "Extra Lab Slots",
		Icon = "💾",
		Description = "Save up to 3 different lab layouts and switch between them any time.",
	},
	Emotes = {
		Id = 0, -- << replace with your Emote Pack pass id
		DisplayName = "Emote Pack",
		Icon = "💃",
		Description = "Unlocks the emote wheel: Wave, Salute, Spin and Flex.",
	},
	AlienSkins = {
		Id = 0, -- << replace with your Alien Skins pass id
		DisplayName = "Alien Skins",
		Icon = "✨",
		Description = "Cosmetic Chrome and Galaxy skins for every alien form you've unlocked.",
	},
}

GamepassConfig.VipCreditBonus = 0.10

return GamepassConfig
