
local DF = _G ["DetailsFramework"]
if (not DF or not DetailsFrameworkCanLoad) then
	return
end

DF_COOLDOWN_OFFENSIVE = 1
DF_COOLDOWN_PERSONAL = 2
DF_COOLDOWN_EXTERNAL = 3
DF_COOLDOWN_RAID = 4
DF_COOLDOWN_UTILITY = 5

DF.CooldownsBySpec = {
	-- 1 attack cooldown
	-- 2 personal defensive cooldown
	-- 3 targetted defensive cooldown
	-- 4 raid defensive cooldown
	-- 5 personal utility cooldown

	--MAGE
		--arcane
		[62]	= {
			[12042] = 1, --Arcane Power
			[12043] = 1, --Presence of Mind
			[55342] = 1, --Mirror Image
			[45438] = 2, --Ice Block
			[12051] = 5, --Evocation
			[93275] = 2, --Chrono Shield (HoT)
			[210008] = 1, --Bronze Apotheosis (HoT)
		},
		--fire
		[63] = {
			[11129] = 1, --Combustion
			[55342] = 1, --Mirror Image
			[45438] = 2, --Ice Block
			[66] = 5, --Invisibility
			[180164] = 4, --Fire Rune Ritual (HoT)
		},
		--frost
		[64] = {
			[12472] = 1, --Icy Veins
			[55342] = 1, --Mirror Image
			[45438] = 2, --Ice Block
			[44572] = 5, --Deep Freeze
			[97712] = 5, --Deep Freeze (HoT)
			[66] = 5, --Invisibility
			[11958] = 5, --Cold Snap
		},

	--PRIEST
		--discipline
		[256] = {
			[34433] = 1, --Shadowfiend
			[155013] = 1, --Shadowfiend (HoT)
			[10060] = 3, --Power Infusion
			[33206] = 3, --Pain Suppression
			[64843] = 4, --Divine Hymn (cast)
			[64844] = 4, --Divine Hymn (effect)
			[64901] = 4, --Hymn of Hope
			[47536] = 5, --Rapture
			[47537] = 5, --Rapture (Rank 3)
			[19236] = 5, --Desperate Prayer (Rank 1)
			[48173] = 5, --Desperate Prayer
			[14751] = 5, --Inner Focus
			[6346] = 5, --Fear Ward
			[8122] = 5, --Psychic Scream (Rank 1)
			[10890] = 5, --Psychic Scream
		},
		--holy
		[257] = {
			[47788] = 3, --Guardian Spirit
			[64843] = 4, --Divine Hymn (cast)
			[64844] = 4, --Divine Hymn (effect)
			[64901] = 4, --Hymn of Hope
			[96710] = 4, --Phoenix Rebirth (HoT)
			[93273] = 3, --Temporal Mending (HoT)
			[19236] = 5, --Desperate Prayer (Rank 1)
			[48173] = 5, --Desperate Prayer
			[6346] = 5, --Fear Ward
			[8122] = 5, --Psychic Scream (Rank 1)
			[10890] = 5, --Psychic Scream
		},
		--shadow priest
		[258] = {
			[34433] = 1, --Shadowfiend
			[155013] = 1, --Shadowfiend (HoT)
			[64843] = 4, --Divine Hymn (cast)
			[64844] = 4, --Divine Hymn (effect)
			[64901] = 4, --Hymn of Hope
			[47585] = 2, --Dispersion
			[180161] = 2, --Empowered Shadow Shield (HoT)
			[15487] = 5, --Silence
			[64044] = 5, --Psychic Horror
			[8122] = 5, --Psychic Scream (Rank 1)
			[10890] = 5, --Psychic Scream
		},

	--ROGUE
		--assassination
		[259] = {
			[14177] = 1, --Cold Blood
			[1856] = 2, --Vanish (Rank 1)
			[26889] = 2, --Vanish
			[5277] = 2, --Evasion (Rank 1)
			[26669] = 2, --Evasion
			[31224] = 2, --Cloak of Shadows
			[14185] = 5, --Preparation
			[57934] = 5, --Tricks of the Trade
			[2094] = 5, --Blind
		},
		--outlaw
		[260] = {
			[13750] = 1, --Adrenaline Rush
			[51690] = 1, --Killing Spree (talent)
			[210007] = 1, --Killing Spree (HoT)
			[31224] = 2, --Cloak of Shadows
			[1856] = 2, --Vanish (Rank 1)
			[26889] = 2, --Vanish
			[5277] = 2, --Evasion (Rank 1)
			[26669] = 2, --Evasion
			[57934] = 5, --Tricks of the Trade
			[2094] = 5, --Blind
		},
		--subtlety
		[261] = {
			[31224] = 2, --Cloak of Shadows
			[1856] = 2, --Vanish (Rank 1)
			[26889] = 2, --Vanish
			[5277] = 2, --Evasion (Rank 1)
			[26669] = 2, --Evasion
			[14185] = 5, --Preparation
			[57934] = 5, --Tricks of the Trade
			[2094] = 5, --Blind
			[51713] = 1, --Shadow Dance
		},

	--WARLOCK
		--affliction
		[265] = {
			[47891] = 2, --Shadow Ward
			[47986] = 2, --Sacrifice (Voidwalker)
			[29858] = 5, --Soulshatter
			[17928] = 5, --Howl of Terror
			[47847] = 5, --Shadowfury
			[47860] = 5, --Death Coil
		},
		--demo
		[266] = {
			[47241] = 1, --Metamorphosis
			[450098] = 1, --Sacrificial Bargain (HoT)
			[460515] = 1, --Sacrificial Bargain (HoT)
			[47891] = 2, --Shadow Ward
			[47986] = 2, --Sacrifice (Voidwalker)
			[29858] = 5, --Soulshatter
			[17928] = 5, --Howl of Terror
			[47847] = 5, --Shadowfury
			[47860] = 5, --Death Coil
		},
		--destro
		[267] = {
			[1122] = 1, --Summon Infernal
			[450073] = 1, --Cataclysm (HoT)
			[47891] = 2, --Shadow Ward
			[93037] = 2, --Abyssal Vessel (HoT)
			[29858] = 5, --Soulshatter
			[17928] = 5, --Howl of Terror
			[47860] = 5, --Death Coil
			[47847] = 5, --Shadowfury
		},

	--WARRIOR
		--Arms
		[71] = {
			[46924] = 1, -- Bladestorm(talent)
			[12328] = 1, --Sweeping Strikes
			[20230] = 2, --Retaliation
			[23920] = 2, --Spell Reflection
			[64382] = 5, --Shattering Throw
			[18499] = 5, --Berserker Rage
			[5246] = 5, --Intimidating Shout
		},
		--Fury
		[72] = {
			[1719] = 1, --Recklessness
			[12292] = 1, --Death Wish
			[55694] = 2, --Enraged Regeneration
			[180162] = 1, --Goblin Engine Rampage (HoT)
			[18499] = 5, --Berserker Rage
			[5246] = 5, --Intimidating Shout
		},
		--Protection
		[73] = {
			[12975] = 2, --Last Stand
			[871] = 2, --Shield Wall
			[2565] = 2, --Shield Block
			[23920] = 2, --Spell Reflection
			[55694] = 2, --Enraged Regeneration
			[97806] = 2, --Ignore Pain (HoT)
			[451275] = 4, --Vanguard's Mantle (HoT)
			[46968] = 5, --Shockwave
			[97715] = 5, --Shockwave (HoT)
			[12809] = 5, --Concussion Blow
			[451278] = 5, --Groundbreaker Greaves (HoT)
			[676] = 5, --Disarm
			[5246] = 5, --Intimidating Shout
		},

	--PALADIN
		--holy
		[65] = {
			[31884] = 1, --Avenging Wrath

			[498] = 2, --Divine Protection
			[642] = 2, --Divine Shield

			[10278] = 3, --Hand of Protection
			[48788] = 3, --Lay on Hands
			[27154] = 3, --Lay on Hands (Rank 4)
			[6940] = 3, --Hand of Sacrifice
			[1038] = 3, --Hand of Salvation
			[93241] = 3, --Hand of Guidance (HoT)
			[31821] = 4, --Aura Mastery

			[1044] = 5, --Hand of Freedom
			[460239] = 5, --Hand of Freedom (HoT)
			[31842] = 5, --Divine Illumination
			[20216] = 5, --Divine Favor
			[54428] = 5, --Divine Plea
			[10308] = 5, --Hammer of Justice
			[460222] = 5, --Hammer of Justice (HoT)
		},

		--protection
		[66] = {
			[31884] = 1, --Avenging Wrath

			[31850] = 2, --Ardent Defender
			[450074] = 2, --Guardian of Ancient Kings (HoT)
			[10278] = 3, --Hand of Protection
			[6940] = 3, --Hand of Sacrifice
			[1038] = 3, --Hand of Salvation
			[48788] = 3, --Lay on Hands
			[27154] = 3, --Lay on Hands (Rank 4)
			[64205] = 4, --Divine Sacrifice
			[642] = 2, --Divine Shield
			[498] = 2, --Divine Protection
			[1044] = 5, --Hand of Freedom
			[460239] = 5, --Hand of Freedom (HoT)
			[10308] = 5, --Hammer of Justice
			[460222] = 5, --Hammer of Justice (HoT)
		},

		--retribution
		[70] = {
			[31884] = 1, --Avenging Wrath

			[642] = 2, --Divine Shield
			[498] = 2, --Divine Protection

			[10278] = 3, --Hand of Protection
			[48788] = 3, --Lay on Hands
			[27154] = 3, --Lay on Hands (Rank 4)
			[6940] = 3, --Hand of Sacrifice
			[1038] = 3, --Hand of Salvation
			[1044] = 5, --Hand of Freedom
			[460239] = 5, --Hand of Freedom (HoT)
			[10308] = 5, --Hammer of Justice
			[460222] = 5, --Hammer of Justice (HoT)
		},

	--DEATH KNIGHT
		--unholy
		[252] = {
			[42650] = 1, --Army of the Dead
			[49206] = 1, --Summon Gargoyle (talent)
			[155025] = 1, --Summon Gargoyle (HoT)
			[46584] = 1, --Raise Dead

			[48792] = 2, --Icebound Fortitude
			[48707] = 2, --Anti-Magic Shell
			[49222] = 2, --Bone Shield
			[48743] = 2, --Death Pact (talent)
			[51052] = 4, --Anti-Magic Zone (talent)
			[47476] = 5, --Strangulate (Rank 1)
			[49916] = 5, --Strangulate (Rank 5)
		},
		--frost
		[251] = {
			[47568] = 1, --Empower Rune Weapon
			[49796] = 1, --Deathchill

			[48792] = 2, --Icebound Fortitude
			[48707] = 2, --Anti-Magic Shell
			[51271] = 2, --Unbreakable Armor
			[49039] = 2, --Lichborne
			[48743] = 2, --Death Pact (talent)
			[49203] = 5, --Hungering Cold
		},
		--blood
		[250] = {
			[49028] = 1, --Dancing Rune Weapon
			[49016] = 1, --Hysteria

			[55233] = 2, --Vampiric Blood
			[48792] = 2, --Icebound Fortitude
			[48707] = 2, --Anti-Magic Shell
			[48982] = 2, --Rune Tap
			[48743] = 2, --Death Pact (talent)
			[49039] = 2, --Lichborne
		},

	--DRUID
		--balance
		[102] = {
			[33831] = 1, --Force of Nature
			[48505] = 1, --Starfall
			[22812] = 2, --Barkskin
			[48447] = 4, --Tranquility
			[26983] = 4, --Tranquility (Rank 5)
			[29166] = 3, --Innervate
			[48477] = 3, --Rebirth
			[16689] = 5, --Nature's Grasp (Rank 1)
			[53312] = 5, --Nature's Grasp
		},
		--feral
		[103] = {
			[22812] = 2, --Barkskin
			[61336] = 2, --Survival Instincts
			[22842] = 2, --Frenzied Regeneration
			[48447] = 4, --Tranquility
			[26983] = 4, --Tranquility (Rank 5)
			[29166] = 3, --Innervate
			[48477] = 3, --Rebirth
			[50334] = 1, --Berserk
			[5217] = 1, --Tiger's Fury (Rank 1)
			[50213] = 1, --Tiger's Fury
			[8983] = 5, --Bash
		},
		-- guardian
		[104] = {			
			[22812] = 2, --Barkskin
			[61336] = 2, --Survival Instincts
			[22842] = 2, --Frenzied Regeneration
			[48447] = 4, --Tranquility
			[26983] = 4, --Tranquility (Rank 5)
			[29166] = 3, --Innervate
			[48477] = 3, --Rebirth
			[50334] = 1, --Berserk
			[8983] = 5, --Bash
		},
		--restoration
		[105] = {
			[22812] = 2, --Barkskin
			[33891] = 2, --Tree of Life
			[29166] = 3, --Innervate

			[48447] = 4, --Tranquility
			[26983] = 4, --Tranquility (Rank 5)
			[48477] = 3, --Rebirth
			[17116] = 5, --Nature's Swiftness
			[18562] = 5, --Swiftmend
		},

	--HUNTER
		--beast mastery
		[253] = {
			[19574] = 1, --Bestial Wrath
			[3045] = 1, --Rapid Fire
			[19263] = 2, --Deterrence
			[5384] = 5, --Feign Death
			[19577] = 5, --Intimidation
		},
		--marksmanship
		[254] = {
			[3045] = 1, --Rapid Fire
			[450076] = 1, --Barrage (HoT)
			[181022] = 1, --Wailing Arrow (HoT)
			[19263] = 2, --Deterrence
			[23989] = 5, --Readiness
			[34477] = 5, --Misdirection
			[34490] = 5, --Silencing Shot
			[19503] = 5, --Scatter Shot
			[5384] = 5, --Feign Death
			[19577] = 5, --Intimidation
		},
		--survival
		[255] = {
			[3045] = 1, --Rapid Fire
			[19263] = 2, --Deterrence
			[34477] = 5, --Misdirection
			[451746] = 5, --Freezing Grenade (HoT)
			[5384] = 5, --Feign Death
			[19577] = 5, --Intimidation
		},

	--SHAMAN
		--elemental
		[262] = {
			[16166] = 1, -- Elemental Mastery
			[2894] = 1, -- Fire Elemental Totem
			[2062] = 2, -- Earth Elemental Totem
			[2825] = 4, -- Bloodlust
			[32182] = 4, -- Heroism
			[8177] = 5, -- Grounding Totem
		},
		--enhancement
		[263] = {
			[51533] = 1, --Feral Spirit
			[30823] = 2, --Shamanistic Rage
			[2825] = 4, -- Bloodlust
			[32182] = 4, -- Heroism
			[8177] = 5, -- Grounding Totem
		},
		--restoration
		[264] = {
			[16190] = 4, -- Mana Tide Totem
			[16188] = 5, -- Nature's Swiftness
			[2825] = 4, -- Bloodlust
			[32182] = 4, -- Heroism
			[8177] = 5, -- Grounding Totem
		},
}

-->  tells the duration, requirements and cooldown of a cooldown
DF.CooldownsInfo = {
	--> paladin
	[31884] = {cooldown = 180, duration = 20, talent = false, charges = 1, class = "PALADIN", type = 1}, --Avenging Wrath
	[498] = {cooldown = 90, duration = 8, talent = false, charges = 1, class = "PALADIN", type = 2}, --Divine Protection
	[642] = {cooldown = 300, duration = 12, talent = false, charges = 1, class = "PALADIN", type = 2}, --Divine Shield
	[64205] = {cooldown = 120, duration = 10, talent = 64205, charges = 1, class = "PALADIN", type = 4}, --Divine Sacrifice
	[10278] = {cooldown = 300, duration = 10, talent = false, charges = 1, class = "PALADIN", type = 3}, --Hand of Protection
	[48788] = {cooldown = 1200, duration = false, talent = false, charges = 1, class = "PALADIN", type = 3}, --Lay on Hands
	[27154] = {cooldown = 1200, duration = false, talent = false, charges = 1, class = "PALADIN", type = 3}, --Lay on Hands (Rank 4)
	[31821] = {cooldown = 120, duration = 10, talent = 31821, charges = 1, class = "PALADIN", type = 4}, --Aura Mastery
	[1044] = {cooldown = 25, duration = 6, talent = false, charges = 1, class = "PALADIN", type = 5}, --Hand of Freedom
	[460239] = {cooldown = 25, duration = 6, talent = false, charges = 1, class = "PALADIN", type = 5}, --Hand of Freedom (HoT)
	[31850] = {cooldown = 120, duration = 8, talent = 31850, charges = 1, class = "PALADIN", type = 2}, --Ardent Defender
	[450074] = {cooldown = 300, duration = 8, talent = false, charges = 1, class = "PALADIN", type = 2}, --Guardian of Ancient Kings (HoT)
	[6940] = {cooldown = 120, duration = 12, talent = false, charges = 1, class = "PALADIN", type = 3}, --Hand of Sacrifice
	[1038] = {cooldown = 120, duration = 10, talent = false, charges = 1, class = "PALADIN", type = 3}, --Hand of Salvation
	[93241] = {cooldown = 90, duration = 15, talent = false, charges = 1, class = "PALADIN", type = 3}, --Hand of Guidance (HoT)
	[31842] = {cooldown = 120, duration = 15, talent = 31842, charges = 1, class = "PALADIN", type = 5}, --Divine Illumination
	[20216] = {cooldown = 120, duration = false, talent = 20216, charges = 1, class = "PALADIN", type = 5}, --Divine Favor
	[54428] = {cooldown = 60, duration = 15, talent = false, charges = 1, class = "PALADIN", type = 5}, --Divine Plea
	[10308] = {cooldown = 30, duration = 6, talent = false, charges = 1, class = "PALADIN", type = 5}, --Hammer of Justice
	[460222] = {cooldown = 60, duration = 6, talent = false, charges = 1, class = "PALADIN", type = 5}, --Hammer of Justice (HoT)

	--> warrior
	[1719] = {cooldown = 180, duration = 12, talent = false, charges = 1, class = "WARRIOR", type = 1}, --Recklessness
	[12292] = {cooldown = 90, duration = 15, talent = 12292, charges = 1, class = "WARRIOR", type = 1}, --Death Wish
	[12328] = {cooldown = 60, duration = 15, talent = 12328, charges = 1, class = "WARRIOR", type = 1}, --Sweeping Strikes
	[46924] = {cooldown = 120, duration = 6, talent = 46924, charges = 1, class = "WARRIOR", type = 1}, --Bladestorm (talent)
	[12975] = {cooldown = 90, duration = 15, talent = false, charges = 1, class = "WARRIOR", type = 2}, --Last Stand
	[871] = {cooldown = 90, duration = 8, talent = false, charges = 1, class = "WARRIOR", type = 2}, --Shield Wall
	[2565] = {cooldown = 60, duration = 10, talent = false, charges = 1, class = "WARRIOR", type = 2}, --Shield Block
	[23920] = {cooldown = 20, duration = 5, talent = false, charges = 1, class = "WARRIOR", type = 2}, --Spell Reflection
	[20230] = {cooldown = 180, duration = 12, talent = false, charges = 1, class = "WARRIOR", type = 2}, --Retaliation
	[55694] = {cooldown = 120, duration = 10, talent = false, charges = 1, class = "WARRIOR", type = 2}, --Enraged Regeneration
	[97806] = {cooldown = 120, duration = 12, talent = false, charges = 1, class = "WARRIOR", type = 2}, --Ignore Pain (HoT)
	[451275] = {cooldown = 90, duration = 6, talent = false, charges = 1, class = "WARRIOR", type = 4}, --Vanguard's Mantle (HoT)
	[180162] = {cooldown = 120, duration = 10, talent = false, charges = 1, class = "WARRIOR", type = 1}, --Goblin Engine Rampage (HoT)
	[46968] = {cooldown = 15, duration = 3, talent = 46968, charges = 1, class = "WARRIOR", type = 5}, --Shockwave
	[97715] = {cooldown = 15, duration = 3, talent = false, charges = 1, class = "WARRIOR", type = 5}, --Shockwave (HoT)
	[12809] = {cooldown = 30, duration = 5, talent = 12809, charges = 1, class = "WARRIOR", type = 5}, --Concussion Blow
	[451278] = {cooldown = 30, duration = 2, talent = false, charges = 1, class = "WARRIOR", type = 5}, --Groundbreaker Greaves (HoT)
	[64382] = {cooldown = 30, duration = 10, talent = false, charges = 1, class = "WARRIOR", type = 5}, --Shattering Throw
	[18499] = {cooldown = 30, duration = 10, talent = false, charges = 1, class = "WARRIOR", type = 5}, --Berserker Rage
	[676] = {cooldown = 60, duration = 10, talent = false, charges = 1, class = "WARRIOR", type = 5}, --Disarm
	[5246] = {cooldown = 60, duration = 8, talent = false, charges = 1, class = "WARRIOR", type = 5}, --Intimidating Shout

	--> warlock
	[1122] = {cooldown = 180, duration = 60, talent = false, charges = 1, class = "WARLOCK", type = 1}, --Summon Infernal
	[47241] = {cooldown = 180, duration = 30, talent = false, charges = 1, class = "WARLOCK", type = 1}, --Metamorphosis
	[450073] = {cooldown = 30, duration = 15, talent = false, charges = 1, class = "WARLOCK", type = 1}, --Cataclysm (HoT)
	[450098] = {cooldown = 90, duration = 15, talent = false, charges = 1, class = "WARLOCK", type = 1}, --Sacrificial Bargain (HoT)
	[460515] = {cooldown = 90, duration = 15, talent = false, charges = 1, class = "WARLOCK", type = 1}, --Sacrificial Bargain (HoT)
	[47891] = {cooldown = 30, duration = 30, talent = false, charges = 1, class = "WARLOCK", type = 2}, --Shadow Ward
	[47986] = {cooldown = 60, duration = 30, talent = false, charges = 1, class = "WARLOCK", type = 2}, --Sacrifice (Voidwalker)
	[93037] = {cooldown = 30, duration = 10, talent = false, charges = 1, class = "WARLOCK", type = 2}, --Abyssal Vessel (HoT)
	[29858] = {cooldown = 15, duration = false, talent = false, charges = 1, class = "WARLOCK", type = 5}, --Soulshatter
	[17928] = {cooldown = 40, duration = 8, talent = false, charges = 1, class = "WARLOCK", type = 5}, --Howl of Terror
	[47860] = {cooldown = 40, duration = 3, talent = false, charges = 1, class = "WARLOCK", type = 5}, --Death Coil
	[47847] = {cooldown = 20, duration = 3, talent = false, charges = 1, class = "WARLOCK", type = 5}, --Shadowfury

	--> shaman
	[51533] = {cooldown = 120, duration = 45, talent = 51533, charges = 1, class = "SHAMAN", type = 1}, --Feral Spirit
	[2894] = {cooldown = 180, duration = 60, talent = false, charges = 1, class = "SHAMAN", type = 1}, --Fire Elemental Totem
	[2062] = {cooldown = 180, duration = 60, talent = false, charges = 1, class = "SHAMAN", type = 2}, --Earth Elemental Totem
	[30823] = {cooldown = 60, duration = 15, talent = 30823, charges = 1, class = "SHAMAN", type = 2}, --Shamanistic Rage
	[16190] = {cooldown = 120, duration = 10, talent = 16190, charges = 1, class = "SHAMAN", type = 4}, --Mana Tide Totem
	[16166] = {cooldown = 180, duration = 30, talent = 16166, charges = 1, class = "SHAMAN", type = 1}, --Elemental Mastery
	[16188] = {cooldown = 90, duration = 12, talent = 16188, charges = 1, class = "SHAMAN", type = 5}, --Nature's Swiftness
	[2825] = {cooldown = 300, duration = 40, talent = false, charges = 1, class = "SHAMAN", type = 4}, --Bloodlust
	[32182] = {cooldown = 300, duration = 40, talent = false, charges = 1, class = "SHAMAN", type = 4}, --Heroism
	[8177] = {cooldown = 15, duration = 45, talent = false, charges = 1, class = "SHAMAN", type = 5}, --Grounding Totem

	--> hunter
	[19574] = {cooldown = 120, duration = 10, talent = 19574, charges = 1, class = "HUNTER", type = 1}, --Bestial Wrath
	[3045] = {cooldown = 60, duration = 10, talent = false, charges = 1, class = "HUNTER", type = 1}, --Rapid Fire
	[450076] = {cooldown = 60, duration = 4.5, talent = false, charges = 1, class = "HUNTER", type = 1}, --Barrage (HoT)
	[181022] = {cooldown = 15, duration = false, talent = false, charges = 1, class = "HUNTER", type = 1}, --Wailing Arrow (HoT)
	[19263] = {cooldown = 60, duration = 12, talent = false, charges = 1, class = "HUNTER", type = 2}, --Deterrence
	[23989] = {cooldown = 180, duration = false, talent = 23989, charges = 1, class = "HUNTER", type = 5}, --Readiness
	[34477] = {cooldown = 30, duration = 30, talent = false, charges = 1, class = "HUNTER", type = 5}, --Misdirection
	[34490] = {cooldown = 20, duration = 3, talent = 34490, charges = 1, class = "HUNTER", type = 5}, --Silencing Shot
	[19503] = {cooldown = 30, duration = 4, talent = 19503, charges = 1, class = "HUNTER", type = 5}, --Scatter Shot
	[451746] = {cooldown = 30, duration = 20, talent = false, charges = 1, class = "HUNTER", type = 5}, --Freezing Grenade (HoT)
	[5384] = {cooldown = 30, duration = 360, talent = false, charges = 1, class = "HUNTER", type = 5}, --Feign Death
	[19577] = {cooldown = 60, duration = 15, talent = 19577, charges = 1, class = "HUNTER", type = 5}, --Intimidation

	--> druid
	[22812] = {cooldown = 60, duration = 8, talent = false, charges = 1, class = "DRUID", type = 2}, --Barkskin
	[29166] = {cooldown = 60, duration = 10, talent = false, charges = 1, class = "DRUID", type = 3}, --Innervate
	[48477] = {cooldown = 600, duration = false, talent = false, charges = 1, class = "DRUID", type = 3}, --Rebirth
	[50334] = {cooldown = 180, duration = 15, talent = 50334, charges = 1, class = "DRUID", type = 1}, --Berserk
	[5217] = {cooldown = 30, duration = 6, talent = false, charges = 1, class = "DRUID", type = 1}, --Tiger's Fury (Rank 1)
	[50213] = {cooldown = 30, duration = 6, talent = false, charges = 1, class = "DRUID", type = 1}, --Tiger's Fury
	[33831] = {cooldown = 120, duration = 45, talent = 33831, charges = 1, class = "DRUID", type = 1}, --Force of Nature
	[48505] = {cooldown = 90, duration = 10, talent = false, charges = 1, class = "DRUID", type = 1}, --Starfall
	[61336] = {cooldown = 180, duration = 20, talent = 61336, charges = 1, class = "DRUID", type = 2}, --Survival Instincts
	[22842] = {cooldown = 180, duration = 10, talent = false, charges = 1, class = "DRUID", type = 2}, --Frenzied Regeneration
	[33891] = {cooldown = 0, duration = false, talent = false, charges = 1, class = "DRUID", type = 2}, --Tree of Life
	[48447] = {cooldown = 60, duration = 8, talent = false, charges = 1, class = "DRUID", type = 4}, --Tranquility
	[26983] = {cooldown = 480, duration = 8, talent = false, charges = 1, class = "DRUID", type = 4}, --Tranquility (Rank 5)
	[17116] = {cooldown = 90, duration = 12, talent = 17116, charges = 1, class = "DRUID", type = 5}, --Nature's Swiftness
	[18562] = {cooldown = 15, duration = false, talent = 18562, charges = 1, class = "DRUID", type = 5}, --Swiftmend
	[16689] = {cooldown = 60, duration = 45, talent = false, charges = 1, class = "DRUID", type = 5}, --Nature's Grasp (Rank 1)
	[53312] = {cooldown = 60, duration = 45, talent = false, charges = 1, class = "DRUID", type = 5}, --Nature's Grasp
	[8983] = {cooldown = 60, duration = 4, talent = false, charges = 1, class = "DRUID", type = 5}, --Bash

	--> death knight
	[42650] = {cooldown = 600, duration = 40, talent = false, charges = 1, class = "DEATHKNIGHT", type = 1}, --Army of the Dead
	[49206] = {cooldown = 120, duration = 45, talent = 49206, charges = 1, class = "DEATHKNIGHT", type = 1}, --Summon Gargoyle (talent)
	[155025] = {cooldown = 180, duration = 30, talent = false, charges = 1, class = "DEATHKNIGHT", type = 1}, --Summon Gargoyle (HoT)
	[46584] = {cooldown = 120, duration = 60, talent = false, charges = 1, class = "DEATHKNIGHT", type = 1}, --Raise Dead
	[48743] = {cooldown = 120, duration = false, talent = 48743, charges = 1, class = "DEATHKNIGHT", type = 2}, --Death Pact (talent)
	[47568] = {cooldown = 300, duration = false, talent = false, charges = 1, class = "DEATHKNIGHT", type = 1}, --Empower Rune Weapon
	[49028] = {cooldown = 90, duration = 12, talent = 49028, charges = 1, class = "DEATHKNIGHT", type = 1}, --Dancing Rune Weapon
	[49016] = {cooldown = 90, duration = 15, talent = 49016, charges = 1, class = "DEATHKNIGHT", type = 1}, --Hysteria
	[49796] = {cooldown = 120, duration = 30, talent = 49796, charges = 1, class = "DEATHKNIGHT", type = 1}, --Deathchill
	[55233] = {cooldown = 60, duration = 10, talent = 55233, charges = 1, class = "DEATHKNIGHT", type = 2}, --Vampiric Blood
	[48792] = {cooldown = 120, duration = 12, talent = false, charges = 1, class = "DEATHKNIGHT", type = 2}, --Icebound Fortitude
	[48707] = {cooldown = 45, duration = 8, talent = false, charges = 1, class = "DEATHKNIGHT", type = 2}, --Anti-Magic Shell
	[49222] = {cooldown = 60, duration = 300, talent = 49222, charges = 1, class = "DEATHKNIGHT", type = 2}, --Bone Shield
	[51271] = {cooldown = 60, duration = 15, talent = 51271, charges = 1, class = "DEATHKNIGHT", type = 2}, --Unbreakable Armor
	[49039] = {cooldown = 60, duration = 10, talent = 49039, charges = 1, class = "DEATHKNIGHT", type = 2}, --Lichborne
	[48982] = {cooldown = 60, duration = false, talent = 48982, charges = 1, class = "DEATHKNIGHT", type = 2}, --Rune Tap
	[51052] = {cooldown = 120, duration = 10, talent = 51052, charges = 1, class = "DEATHKNIGHT", type = 4}, --Anti-Magic Zone
	[49203] = {cooldown = 60, duration = 10, talent = 49203, charges = 1, class = "DEATHKNIGHT", type = 5}, --Hungering Cold
	[47476] = {cooldown = 120, duration = 5, talent = false, charges = 1, class = "DEATHKNIGHT", type = 5}, --Strangulate (Rank 1)
	[49916] = {cooldown = 120, duration = 5, talent = false, charges = 1, class = "DEATHKNIGHT", type = 5}, --Strangulate

	--> mage
	[12042] = {cooldown = 90, duration = 12, talent = 12042, charges = 1, class = "MAGE", type = 1}, --Arcane Power
	[12043] = {cooldown = 120, duration = false, talent = 12043, charges = 1, class = "MAGE", type = 1}, --Presence of Mind
	[11129] = {cooldown = 90, duration = 12, talent = 11129, charges = 1, class = "MAGE", type = 1}, --Combustion
	[55342] = {cooldown = 180, duration = 30, talent = false, charges = 1, class = "MAGE", type = 1}, --Mirror Image
	[12051] = {cooldown = 120, duration = 4, talent = false, charges = 1, class = "MAGE", type = 5}, --Evocation
	[66] = {cooldown = 180, duration = 20, talent = false, charges = 1, class = "MAGE", type = 5}, --Invisibility
	[12472] = {cooldown = 120, duration = 15, talent = 12472, charges = 1, class = "MAGE", type = 1}, --Icy Veins
	[45438] = {cooldown = 120, duration = 10, talent = false, charges = 1, class = "MAGE", type = 2}, --Ice Block
	[93275] = {cooldown = 20, duration = 10, talent = false, charges = 1, class = "MAGE", type = 2}, --Chrono Shield (HoT)
	[210008] = {cooldown = 120, duration = false, talent = false, charges = 1, class = "MAGE", type = 1}, --Bronze Apotheosis (HoT)
	[180164] = {cooldown = 300, duration = 20, talent = false, charges = 1, class = "MAGE", type = 4}, --Fire Rune Ritual (HoT)
	[11958] = {cooldown = 480, duration = false, talent = 11958, charges = 1, class = "MAGE", type = 5}, --Cold Snap
	[44572] = {cooldown = 20, duration = 5, talent = 44572, charges = 1, class = "MAGE", type = 5}, --Deep Freeze
	[97712] = {cooldown = 20, duration = 5, talent = false, charges = 1, class = "MAGE", type = 5}, --Deep Freeze (HoT)

	--> priest
	[34433] = {cooldown = 180, duration = 20, talent = false, charges = 1, class = "PRIEST", type = 1}, --Shadowfiend
	[155013] = {cooldown = 300, duration = 15, talent = false, charges = 1, class = "PRIEST", type = 1}, --Shadowfiend (HoT)
	[10060] = {cooldown = 90, duration = 12, talent = 10060, charges = 1, class = "PRIEST", type = 3}, --Power Infusion
	[33206] = {cooldown = 180, duration = 8, talent = 33206, charges = 1, class = "PRIEST", type = 3}, --Pain Suppression
	[47536] = {cooldown = 12, duration = false, talent = 47536, charges = 1, class = "PRIEST", type = 5}, --Rapture (Rank 2)
	[47537] = {cooldown = 12, duration = false, talent = 47537, charges = 1, class = "PRIEST", type = 5}, --Rapture (Rank 3)
	[19236] = {cooldown = 120, duration = false, talent = 19236, charges = 1, class = "PRIEST", type = 5}, --Desperate Prayer (Rank 1)
	[48173] = {cooldown = 45, duration = false, talent = false, charges = 1, class = "PRIEST", type = 5}, --Desperate Prayer
	[47788] = {cooldown = 180, duration = 10, talent = false, charges = 1, class = "PRIEST", type = 3}, --Guardian Spirit
	[93273] = {cooldown = 20, duration = 21, talent = false, charges = 1, class = "PRIEST", type = 3}, --Temporal Mending (HoT)
	[64843] = {cooldown = 60, duration = 8, talent = false, charges = 1, class = "PRIEST", type = 4}, --Divine Hymn (cast)
	[64844] = {cooldown = 60, duration = 8, talent = false, charges = 1, class = "PRIEST", type = 4}, --Divine Hymn (effect)
	[64901] = {cooldown = 120, duration = 8, talent = false, charges = 1, class = "PRIEST", type = 4}, --Hymn of Hope
	[96710] = {cooldown = 120, duration = 10, talent = false, charges = 1, class = "PRIEST", type = 4}, --Phoenix Rebirth (HoT)
	[14751] = {cooldown = 180, duration = false, talent = 14751, charges = 1, class = "PRIEST", type = 5}, --Inner Focus
	[6346] = {cooldown = 60, duration = 180, talent = false, charges = 1, class = "PRIEST", type = 5}, --Fear Ward
	[8122] = {cooldown = 30, duration = 8, talent = false, charges = 1, class = "PRIEST", type = 5}, --Psychic Scream (Rank 1)
	[10890] = {cooldown = 30, duration = 8, talent = false, charges = 1, class = "PRIEST", type = 5}, --Psychic Scream
	[15487] = {cooldown = 45, duration = 5, talent = 15487, charges = 1, class = "PRIEST", type = 5}, --Silence
	[64044] = {cooldown = 120, duration = 3, talent = 64044, charges = 1, class = "PRIEST", type = 5}, --Psychic Horror
	[47585] = {cooldown = 120, duration = 6, talent = 47585, charges = 1, class = "PRIEST", type = 2}, --Dispersion
	[180161] = {cooldown = 120, duration = 10, talent = false, charges = 1, class = "PRIEST", type = 2}, --Empowered Shadow Shield (HoT)

	--> rogue
	[1856] = {cooldown = 180, duration = 10, talent = false, charges = 1, class = "ROGUE", type = 2}, --Vanish (Rank 1)
	[26889] = {cooldown = 120, duration = 10, talent = false, charges = 1, class = "ROGUE", type = 2}, --Vanish
	[5277] = {cooldown = 180, duration = 15, talent = false, charges = 1, class = "ROGUE", type = 2}, --Evasion (Rank 1)
	[26669] = {cooldown = 60, duration = 8, talent = false, charges = 1, class = "ROGUE", type = 2}, --Evasion
	[31224] = {cooldown = 90, duration = 5, talent = false, charges = 1, class = "ROGUE", type = 2}, --Cloak of Shadows
	[14185] = {cooldown = 480, duration = false, talent = 14185, charges = 1, class = "ROGUE", type = 5}, --Preparation
	[57934] = {cooldown = 30, duration = 30, talent = false, charges = 1, class = "ROGUE", type = 5}, --Tricks of the Trade
	[2094] = {cooldown = 180, duration = 10, talent = false, charges = 1, class = "ROGUE", type = 5}, --Blind
	[14177] = {cooldown = 60, duration = 10, talent = 14177, charges = 1, class = "ROGUE", type = 1}, --Cold Blood
	[13750] = {cooldown = 90, duration = 10, talent = 13750, charges = 1, class = "ROGUE", type = 1}, --Adrenaline Rush
	[51690] = {cooldown = 60, duration = 2, talent = 51690, charges = 1, class = "ROGUE", type = 1}, --Killing Spree (talent)
	[210007] = {cooldown = 120, duration = 2, talent = false, charges = 1, class = "ROGUE", type = 1}, --Killing Spree (HoT)
	[51713] = {cooldown = 60, duration = 10, talent = 51713, charges = 1, class = "ROGUE", type = 1}, --Shadow Dance (talent)
}

-- {cooldown = , duration = , talent = false, charges = 1}

DF.CrowdControlSpells = {
	-- Warrior / Brawn
	[5246] = "WARRIOR", --Intimidating Shout (Fear)
	[20511] = "WARRIOR", --Intimidating Shout (Cower)
	[155004] = "WARRIOR", --Intimidating Shout (HoT)
	[46968] = "WARRIOR", --Shockwave
	[97715] = "WARRIOR", --Shockwave (HoT)
	[12809] = "WARRIOR", --Concussion Blow
	[7922] = "WARRIOR", --Charge Stun
	[155001] = "WARRIOR", --Charge Stun (HoT)
	[20253] = "WARRIOR", --Intercept Stun
	[155003] = "WARRIOR", --Intercept Stun (HoT)
	[676] = "WARRIOR", --Disarm
	[451278] = "WARRIOR", --Groundbreaker Greaves (HoT)

	-- Warlock / Wisdom
	[5782] = "WARLOCK", --Fear (Rank 1)
	[6213] = "WARLOCK", --Fear (Rank 2)
	[6215] = "WARLOCK", --Fear (Rank 3)
	[5484] = "WARLOCK", --Howl of Terror (Rank 1)
	[17928] = "WARLOCK", --Howl of Terror
	[6789] = "WARLOCK", --Death Coil (Rank 1)
	[17925] = "WARLOCK", --Death Coil (Rank 2)
	[17926] = "WARLOCK", --Death Coil (Rank 3)
	[27223] = "WARLOCK", --Death Coil (Rank 4)
	[47859] = "WARLOCK", --Death Coil (Rank 5)
	[47860] = "WARLOCK", --Death Coil
	[30283] = "WARLOCK", --Shadowfury (Rank 1)
	[30413] = "WARLOCK", --Shadowfury (Rank 2)
	[30414] = "WARLOCK", --Shadowfury (Rank 3)
	[47846] = "WARLOCK", --Shadowfury (Rank 4)
	[47847] = "WARLOCK", --Shadowfury
	[710] = "WARLOCK", --Banish (Rank 1)
	[18647] = "WARLOCK", --Banish
	[6358] = "WARLOCK", --Seduction (Succubus)
	[155005] = "WARLOCK", --Inferno Effect (HoT)

	-- Mage / Wisdom
	[118] = "MAGE", --Polymorph (Rank 1)
	[12824] = "MAGE", --Polymorph (Rank 2)
	[12825] = "MAGE", --Polymorph (Rank 3)
	[12826] = "MAGE", --Polymorph (Rank 4)
	[61305] = "MAGE", --Polymorph (black cat)
	[28271] = "MAGE", --Polymorph Turtle
	[61721] = "MAGE", --Polymorph Rabbit
	[28272] = "MAGE", --Polymorph Pig
	[61025] = "MAGE", --Polymorph Serpent
	[61780] = "MAGE", --Polymorph Turkey
	[460188] = "MAGE", --Wild Polymorph (HoT)
	[122] = "MAGE", --Frost Nova (Rank 1)
	[865] = "MAGE", --Frost Nova (Rank 2)
	[6131] = "MAGE", --Frost Nova (Rank 3)
	[10230] = "MAGE", --Frost Nova (Rank 4)
	[27088] = "MAGE", --Frost Nova (Rank 5)
	[42917] = "MAGE", --Frost Nova
	[31661] = "MAGE", --Dragon's Breath (Rank 1)
	[33041] = "MAGE", --Dragon's Breath (Rank 2)
	[33042] = "MAGE", --Dragon's Breath (Rank 3)
	[33043] = "MAGE", --Dragon's Breath (Rank 4)
	[42949] = "MAGE", --Dragon's Breath (Rank 5)
	[42950] = "MAGE", --Dragon's Breath
	[44572] = "MAGE", --Deep Freeze
	[97712] = "MAGE", --Deep Freeze (HoT)
	[12355] = "MAGE", --Impact
	[12494] = "MAGE", --Frostbite
	[180230] = "MAGE", --Polar Affliction (HoT)

	-- Priest / Wisdom / Harmony
	[8122] = "PRIEST", --Psychic Scream (Rank 1)
	[8124] = "PRIEST", --Psychic Scream (Rank 2)
	[10888] = "PRIEST", --Psychic Scream (Rank 3)
	[10890] = "PRIEST", --Psychic Scream
	[9484] = "PRIEST", --Shackle Undead (Rank 1)
	[9485] = "PRIEST", --Shackle Undead (Rank 2)
	[10955] = "PRIEST", --Shackle Undead
	[15487] = "PRIEST", --Silence
	[64044] = "PRIEST", --Psychic Horror (Stun)
	[64058] = "PRIEST", --Psychic Horror (Disarm)
	[155026] = "PRIEST", --Psychic Horror (HoT)
	[180134] = "PRIEST", --Verdant Dreamer (HoT)

	-- Rogue / Cunning
	[2094] = "ROGUE", --Blind
	[1833] = "ROGUE", --Cheap Shot
	[408] = "ROGUE", --Kidney Shot (Rank 1)
	[8643] = "ROGUE", --Kidney Shot
	[2070] = "ROGUE", --Sap (Rank 2)
	[6770] = "ROGUE", --Sap (Rank 1)
	[11297] = "ROGUE", --Sap (Rank 3)
	[51724] = "ROGUE", --Sap (Rank 4)
	[90704] = "ROGUE", --Sap (HoT)
	[1776] = "ROGUE", --Gouge (Rank 1)
	[1777] = "ROGUE", --Gouge (Rank 2)
	[8629] = "ROGUE", --Gouge (Rank 3)
	[11285] = "ROGUE", --Gouge (Rank 4)
	[11286] = "ROGUE", --Gouge (Rank 5)
	[38764] = "ROGUE", --Gouge
	[51722] = "ROGUE", --Dismantle
	[90700] = "ROGUE", --Rocket Launch (HoT)
	[460782] = "ROGUE", --Spring Punch (HoT)

	-- Paladin / Brawn / Versatility
	[853] = "PALADIN", --Hammer of Justice (Rank 1)
	[5588] = "PALADIN", --Hammer of Justice (Rank 2)
	[5589] = "PALADIN", --Hammer of Justice (Rank 3)
	[10308] = "PALADIN", --Hammer of Justice
	[460222] = "PALADIN", --Hammer of Justice (HoT)
	[20066] = "PALADIN", --Repentance (talent)
	[10326] = "PALADIN", --Turn Evil
	[460220] = "PALADIN", --Turn Evil (HoT)
	[2812] = "PALADIN", --Holy Wrath (Rank 1)
	[10318] = "PALADIN", --Holy Wrath (Rank 2)
	[27139] = "PALADIN", --Holy Wrath (Rank 3)
	[48816] = "PALADIN", --Holy Wrath

	-- Death Knight / Brawn
	[47476] = "DEATHKNIGHT", --Strangulate (Rank 1)
	[49913] = "DEATHKNIGHT", --Strangulate (Rank 2)
	[49914] = "DEATHKNIGHT", --Strangulate (Rank 3)
	[49915] = "DEATHKNIGHT", --Strangulate (Rank 4)
	[49916] = "DEATHKNIGHT", --Strangulate (Rank 5)
	[51209] = "DEATHKNIGHT", --Hungering Cold (debuff)

	-- Druid / Harmony / Balance
	[339] = "DRUID", --Entangling Roots (Rank 1)
	[1062] = "DRUID", --Entangling Roots (Rank 2)
	[5195] = "DRUID", --Entangling Roots (Rank 3)
	[5196] = "DRUID", --Entangling Roots (Rank 4)
	[9852] = "DRUID", --Entangling Roots (Rank 5)
	[9853] = "DRUID", --Entangling Roots (Rank 6)
	[26989] = "DRUID", --Entangling Roots (Rank 7)
	[53308] = "DRUID", --Entangling Roots
	[2637] = "DRUID", --Hibernate (Rank 1)
	[18657] = "DRUID", --Hibernate (Rank 2)
	[18658] = "DRUID", --Hibernate
	[61384] = "DRUID", --Typhoon
	[5211] = "DRUID", --Bash (Rank 1)
	[6798] = "DRUID", --Bash (Rank 2)
	[8983] = "DRUID", --Bash
	[19675] = "DRUID", --Feral Charge Effect (Immobilize)
	[45334] = "DRUID", --Immobilized (Charge)
	[22570] = "DRUID", --Maim (Rank 1)
	[49802] = "DRUID", --Maim
	[50259] = "DRUID", --Dazed (from Wild Charge)
	[33786] = "DRUID", --Cyclone

	-- Hunter / Cunning
	[3355] = "HUNTER", --Freezing Trap Effect (Rank 1)
	[14308] = "HUNTER", --Freezing Trap Effect (Rank 2)
	[14309] = "HUNTER", --Freezing Trap Effect (Rank 3)
	[14311] = "HUNTER", --Freezing Trap
	[60192] = "HUNTER", --Freezing Arrow
	[60210] = "HUNTER", --Freezing Arrow Effect
	[451747] = "HUNTER", --Freezing Grenade (HoT)
	[19577] = "HUNTER", --Intimidation
	[24394] = "HUNTER", --Intimidation (Stun)
	[13809] = "HUNTER", --Frost Trap
	[19185] = "HUNTER", --Entrapment (Rank 1)
	[64803] = "HUNTER", --Entrapment
	[19503] = "HUNTER", --Scatter Shot
	[34490] = "HUNTER", --Silencing Shot
	[181023] = "HUNTER", --Wailing Arrow Silence (HoT)
	[180176] = "HUNTER", --Black Powder Rounds Knockdown (HoT)
	[19386] = "HUNTER", --Wyvern Sting (Rank 1)
	[24132] = "HUNTER", --Wyvern Sting (Rank 2)
	[24133] = "HUNTER", --Wyvern Sting (Rank 3)
	[27068] = "HUNTER", --Wyvern Sting (Rank 4)
	[49011] = "HUNTER", --Wyvern Sting (Rank 5)
	[49012] = "HUNTER", --Wyvern Sting (Rank 6)
	[1513] = "HUNTER", --Scare Beast (Rank 1)
	[14326] = "HUNTER", --Scare Beast (Rank 2)
	[14327] = "HUNTER", --Scare Beast

	-- Shaman / Cunning / Wisdom
	[51514] = "SHAMAN", --Hex
	[64695] = "SHAMAN", --Earthgrab (talent)
	[63685] = "SHAMAN", --Freeze (Frozen Power)
}

DF.SpecIds = {
	[250] = "DEATHKNIGHT",
	[251] = "DEATHKNIGHT",
	[252] = "DEATHKNIGHT",

	[71] = "WARRIOR",
	[72] = "WARRIOR",
	[73] = "WARRIOR",

	[62] = "MAGE",
	[63] = "MAGE",
	[64] = "MAGE",

	[259] = "ROGUE",
	[260] = "ROGUE",
	[261] = "ROGUE",

	[102] = "DRUID",
	[103] = "DRUID",
	[104] = "DRUID",
	[105] = "DRUID",

	[253] = "HUNTER",
	[254] = "HUNTER",
	[255] = "HUNTER",

	[262] = "SHAMAN",
	[263] = "SHAMAN",
	[264] = "SHAMAN",

	[256] = "PRIEST",
	[257] = "PRIEST",
	[258] = "PRIEST",

	[265] = "WARLOCK",
	[266] = "WARLOCK",
	[267] = "WARLOCK",

	[65] = "PALADIN",
	[66] = "PALADIN",
	[70] = "PALADIN",
}

DF.CooldownToClass = {}

DF.CooldownsAttack = {}
DF.CooldownsDeffense = {}
DF.CooldownsExternals = {}
DF.CooldownsRaid = {}
DF.CooldownsUtility = {}

DF.CooldownsAllDeffensive = {}

for specId, cooldownTable in pairs (DF.CooldownsBySpec) do

	for spellId, cooldownType in pairs (cooldownTable) do

		if (cooldownType == 1) then
			DF.CooldownsAttack [spellId] = true

		elseif (cooldownType == 2) then
			DF.CooldownsDeffense [spellId] = true
			DF.CooldownsAllDeffensive [spellId] = true

		elseif (cooldownType == 3) then
			DF.CooldownsExternals [spellId] = true
			DF.CooldownsAllDeffensive [spellId] = true

		elseif (cooldownType == 4) then
			DF.CooldownsRaid [spellId] = true
			DF.CooldownsAllDeffensive [spellId] = true

		elseif (cooldownType == 5) then
			DF.CooldownsUtility [spellId] = true
		end

		DF.CooldownToClass [spellId] = DF.SpecIds [specId]

	end

end

function DF:FindClassForCooldown (spellId)
	for specId, cooldownTable in pairs (DF.CooldownsBySpec) do
		local hasCooldown = cooldownTable [spellId]
		if (hasCooldown) then
			return DF.SpecIds [specId]
		end
	end
end

function DF:GetCooldownInfo (spellId)
	return DF.CooldownsInfo [spellId]
end

------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
--consumables

DF.FlaskIDs = {
	[67016] = true, -- Flask of the North (SP)
	[67017] = true, -- Flask of the North (AP)
	[67018] = true, -- Flask of the North (STR)
	[53755] = true, -- Flask of the Frost Wyrm
	[53758] = true, -- Flask of Stoneblood
	[53760] = true, -- Flask of Endless Rage
	[54212] = true, -- Flask of Pure Mojo
	[53752] = true, -- Lesser Flask of Toughness (50 Resilience)
	[17627] = true, -- Flask of Distilled Wisdom

	[33721] = true, -- Spellpower Elixir
	[53746] = true, -- Wrath Elixir
	[28497] = true, -- Elixir of Mighty Agility
	[53748] = true, -- Elixir of Mighty Strength
	[60346] = true, -- Elixir of Lightning Speed
	[60344] = true, -- Elixir of Expertise
	[60341] = true, -- Elixir of Deadly Strikes
	[60345] = true, -- Elixir of Armor Piercing
	[60340] = true, -- Elixir of Accuracy
	[53749] = true, -- Guru's Elixir

	[60343] = true, -- Elixir of Mighty Defense
	[53751] = true, -- Elixir of Mighty Fortitude
	[53764] = true, -- Elixir of Mighty Mageblood
	[60347] = true, -- Elixir of Mighty Thoughts
	[53763] = true, -- Elixir of Protection
	[53747] = true, -- Elixir of Spirit

	-- Hour of Twilight drafts / elixirs
	[24417] = true, -- Sheen of Zanza
	[30003] = true, -- Sheen of Zanza
	[30331] = true, -- Permanent Sheen of Zanza
	[180054] = true, -- Arsonist's Draft
	[180221] = true, -- Imperceptible Draft
}

DF.FoodIDs = {
	[35272] = 20, -- Well Fed
	[44106] = 20, -- "Well Fed" from Brewfest
	[43722] = 20, -- Enlightened

	[57356] = 40, -- Rhinolicious Wormsteak
	[57358] = 40, -- Hearty Rhino
	[57360] = 40, -- Snapper Extreme/Worg Tartare
	[57367] = 40, -- Blackened Dragonfin
	[57365] = 40, -- Cuttlesteak
	[57371] = 40, -- Dragonfin Filet
	[57399] = 40, -- Fish Feast
	[57329] = 40, -- Spiced Worm Burger/Spicy Blue Nettlefish
	[57332] = 40, -- Imperial Manta Steak/Very Burnt Worg
	[57327] = 40, -- Firecracker Salmon/Tender Shoveltusk Steak
	[57325] = 40, -- Mega Mammoth Meal/Poached Northern Sculpin
	[57334] = 40, -- Mighty Rhino Dogs/Spicy Fried Herring

	-- Hour of Twilight custom food buffs
	[451101] = 23, -- Well Fed (Intellect)
	[451102] = 49, -- Well Fed (AP)
	[451103] = 23, -- Well Fed (Spirit)
	[451104] = 23, -- Well Fed (Agility)
	[451105] = 23, -- Well Fed (Strength)
	[451106] = 23, -- Well Fed (Stamina)
	[451107] = 66, -- Well Fed (Int + SP)
	[451108] = 55, -- Well Fed (Str + Crit)
	[451109] = 55, -- Well Fed (Stam + Def)
	[451110] = 92, -- Well Fed (Agi + AP)
	[451111] = 55, -- Well Fed (Agi + Haste)
	[451112] = 55, -- Well Fed (Spi + MP5)
	[451113] = 86, -- Well Fed (Spi + MP5)
	[451114] = 86, -- Well Fed (Str + Crit)
	[451115] = 86, -- Well Fed (Agi + Haste)
	[451116] = 103, -- Well Fed (Int + SP)
	[451117] = 96, -- Well Fed (Stam + Dodge)
	[451118] = 86, -- Well Fed (Int + Haste)
	[451119] = 86, -- Well Fed (Str + Exp)
	[451120] = 86, -- Well Fed (Agi + ArP)
	[451121] = 96, -- Well Fed (Str + Parry)
	[451124] = 86, -- Well Fed (Stormcaller's Arc)
	[451125] = 86, -- Well Fed (Belch Flame)
	[451126] = 23, -- Well Fed (Barbed Wound)
	[451127] = 44, -- Well Fed (Herbal Glaze)
	[451128] = 55, -- Well Fed (Tolling Ward)
	[451129] = 55, -- Well Fed (Brine Shards)
	[451130] = 86, -- Well Fed (Timeslip)
	[451131] = 23, -- Well Fed (Flowing Tide)
	[451132] = 23, -- Well Fed (Focus Regen)
	[451136] = 86, -- Well Fed (Timeless Spi + MP5)
	[451137] = 86, -- Well Fed (Timeless Str + Crit)
	[451138] = 86, -- Well Fed (Timeless Agi + Haste)
	[451139] = 103, -- Well Fed (Timeless Int + SP)
	[451140] = 96, -- Well Fed (Timeless Stam + Dodge)
	[451141] = 86, -- Well Fed (Timeless Int + Haste)
	[451142] = 86, -- Well Fed (Timeless Str + Exp)
	[451143] = 86, -- Well Fed (Timeless Agi + ArP)
	[451144] = 96, -- Well Fed (Timeless Str + Parry)
	[451320] = 23, -- Well Fed (Wellspring)
	[451321] = 19, -- Well Fed (Sandglass Spark)
	[451322] = 55, -- Well Fed (Haste)
	[451323] = 44, -- Well Fed (Riftfire)
	[451324] = 86, -- Well Fed (Rewind)
	[451325] = 69, -- Well Fed (Everflame Cinders)
	[451326] = 115, -- Well Fed (AP + Hit)
	[451327] = 180, -- Well Fed (AP + Hit)
	[451328] = 180, -- Well Fed (Timeless AP + Hit)
	[451336] = 86, -- Well Fed (Timeless Stormcaller's Arc)
	[451337] = 86, -- Well Fed (Timeless Belch Flame)
	[451338] = 86, -- Well Fed (Timeless Timeslip)
	[451339] = 86, -- Well Fed (Timeless Scouring Sands)
	[451340] = 69, -- Well Fed (Timeless Sands of Respite)
	[451341] = 86, -- Well Fed (Timeless Still the Moment)
	[451342] = 86, -- Well Fed (Timeless Rewind)
	[451343] = 69, -- Well Fed (Timeless Everflame Cinders)
	[451430] = 23, -- Well Fed (Galley Grit)
	[451431] = 23, -- Well Fed (Second Helping)
	[451432] = 19, -- Well Fed (Hearthwarmth)
	[451433] = 55, -- Well Fed (Gutting Edge)
	[451434] = 55, -- Well Fed (Riftsight)
	[451435] = 55, -- Well Fed (Swell Up)
	[451436] = 86, -- Well Fed (Scouring Sands)
	[451437] = 69, -- Well Fed (Sands of Respite)
	[451438] = 86, -- Well Fed (Still the Moment)
	[460259] = 400, -- Well Fed (Spirit + Healing)
	[460265] = 400, -- Well Fed (Int + SP)
	[460267] = 400, -- Well Fed (Stam + Block)
	[460269] = 400, -- Well Fed (Stam + Dodge)
	[460271] = 400, -- Well Fed (Str + AP)
	[460273] = 400, -- Well Fed (Agi + AP)
}

DF.PotionIDs = {
	-- TBC / WotLK potions & runes
	[11359] = true, -- Restorative Potion
	[16666] = true, -- Demonic Rune
	[27869] = true, -- Dark Rune
	[28494] = true, -- Insane Strength Potion
	[28495] = true, -- Super Healing Potion
	[28499] = true, -- Super Mana Potion
	[28504] = true, -- Major Dreamless Sleep
	[28506] = true, -- Potion of Heroes
	[28507] = true, -- Haste Potion
	[28508] = true, -- Destruction Potion
	[28515] = true, -- Ironshield Potion
	[28517] = true, -- Super Rejuvenation Potion
	[38908] = true, -- Fel Regeneration Potion
	[38929] = true, -- Fel Mana Potion
	[45051] = true, -- Mad Alchemist's Potion

	[53909] = true, -- Potion of Wild Magic
	[53908] = true, -- Potion of Speed
	[53750] = true, -- Crazy Alchemist's Potion
	[53761] = true, -- Powerful Rejuvenation Potion
	[43185] = true, -- Runic Healing Potion
	[43186] = true, -- Runic Mana Potion
	[53753] = true, -- Nightmare Slumber
	[17543] = true, -- Greater Fire Protection
	[17544] = true, -- Greater Frost Protection
	[17545] = true, -- Greater Holy Protection
	[17546] = true, -- Greater Nature Protection
	[17548] = true, -- Greater Shadow Protection
	[17549] = true, -- Greater Arcane Protection
	[28511] = true, -- Major Fire Protection
	[28512] = true, -- Major Frost Protection
	[28513] = true, -- Major Nature Protection
	[28536] = true, -- Major Arcane Protection
	[28537] = true, -- Major Shadow Protection
	[28538] = true, -- Major Holy Protection
	[53910] = true, -- Arcane Protection
	[53911] = true, -- Fire Protection
	[53913] = true, -- Frost Protection
	[53914] = true, -- Nature Protection
	[53915] = true, -- Shadow Protection
	[53762] = true, -- Indestructible
	[67486] = true, -- Healing Potion Injector
	[67487] = true, -- Mana Potion Injector
	[67490] = true, -- Runic Mana Injector

	-- Hour of Twilight custom teachable combat potions (Skill 1004)
	[84000] = true, -- Iron Sap
	[84001] = true, -- Felfire
	[84002] = true, -- Gronn's Blood
	[84003] = true, -- Undermine Rocketfuel
	[84004] = true, -- Magic Essence
	[84005] = true, -- Overload
	[84006] = true, -- Elune's Inspiration
	[84007] = true, -- Arthas' Gift
	[84008] = true, -- Tyr's Faith
	[84009] = true, -- Blood of the San'layn

	-- Hour of Twilight custom potions & flasks
	[90034] = true, -- Mana Potion
	[90035] = true, -- Volatile Healing Potion
	[90241] = true, -- Healing Potion (%)
	[90242] = true, -- Restore Mana (%)
	[90465] = true, -- Endless Healing Potion
	[90466] = true, -- Endless Mana Potion
	[91046] = true, -- Diamond Flask
	[98000] = true, -- Restore Mana
	[98001] = true, -- Restore Mana
	[98002] = true, -- Restore Mana
	[98003] = true, -- Restore Mana
	[98004] = true, -- Pure Mana Potion
	[98005] = true, -- Swift Mana Potion
	[98006] = true, -- Precise Mana Potion
	[98007] = true, -- Powerful Mana Potion
	[98010] = true, -- Restore Health
	[98011] = true, -- Restore Health
	[98012] = true, -- Restore Health
	[98013] = true, -- Restore Health
	[98014] = true, -- Pure Health Potion
	[98015] = true, -- Hardened Healing Potion
	[98016] = true, -- Nimble Healing Potion
	[98017] = true, -- Healing Potion of Foresight
	[98018] = true, -- Fortified Healing Potion
	[98019] = true, -- Chromatic Healing Potion
	[98020] = true, -- Restore Focus
	[98021] = true, -- Restore Focus
	[98022] = true, -- Restore Focus
	[98023] = true, -- Restore Focus
	[98024] = true, -- Pure Focus Potion
	[98025] = true, -- Swift Focus Potion
	[98026] = true, -- Precise Focus Potion
	[98027] = true, -- Powerful Focus Potion
	[98030] = true, -- Minor Equilibrium Potion
	[98031] = true, -- Lesser Equilibrium Potion
	[98032] = true, -- Equilibrium Potion
	[98033] = true, -- Superior Equilibrium Potion
	[98034] = true, -- Pure Equilibrium Potion
	[98035] = true, -- Swift Equilibrium Potion
	[98036] = true, -- Precise Equilibrium Potion
	[98037] = true, -- Powerful Equilibrium Potion
	[98040] = true, -- Restore Focus and Mana
	[98041] = true, -- Restore Focus and Mana
	[98042] = true, -- Restore Focus and Mana
	[98043] = true, -- Restore Focus and Mana
	[98044] = true, -- Restore Focus and Mana
	[98045] = true, -- Restore Focus and Mana
	[98046] = true, -- Restore Focus and Mana
	[98047] = true, -- Restore Focus and Mana
	[98098] = true, -- Sunwell's Fortune
}

--	/dump UnitAura ("player", 1)
--	/dump UnitAura ("player", 2)

function DF:GetSpellsForEncounterFromJournal (instanceEJID, encounterEJID)

	DetailsFramework.EncounterJournal.EJ_SelectInstance (instanceEJID)
	local name, description, encounterID, rootSectionID, link = DetailsFramework.EncounterJournal.EJ_GetEncounterInfo (encounterEJID) --taloc (primeiro boss de Uldir)

	if (not name) then
		print ("DetailsFramework: Encounter Info Not Found!", instanceEJID, encounterEJID)
		return {}
	end

	local spellIDs = {}

	--overview
	local sectionInfo = C_EncounterJournal.GetSectionInfo (rootSectionID)
	local nextID = {sectionInfo.siblingSectionID}

	while (nextID [1]) do
		--> get the deepest section in the hierarchy
		local ID = tremove (nextID)
		local sectionInfo = C_EncounterJournal.GetSectionInfo (ID)

		if (sectionInfo) then
			if (sectionInfo.spellID and type (sectionInfo.spellID) == "number" and sectionInfo.spellID ~= 0) then
				tinsert (spellIDs, sectionInfo.spellID)
			end

			local nextChild, nextSibling = sectionInfo.firstChildSectionID, sectionInfo.siblingSectionID
			if (nextSibling) then
				tinsert (nextID, nextSibling)
			end
			if (nextChild) then
				tinsert (nextID, nextChild)
			end
		else
			break
		end
	end

	return spellIDs
end

--default spells to use in the range check
DF.SpellRangeCheckListBySpec = {
	-- 185245 spellID for Torment, it is always failing to check range with IsSpellInRange()

	[250] = 56222, --> blood dk - dark command
	[251] = 56222, --> frost dk - dark command
	[252] = 56222, --> unholy dk - dark command

	[102] = 8921, -->  druid balance - Moonfire (45 yards)
	[103] = 8921, -->  druid feral - Moonfire (40 yards)
	[104] = 6795, -->  druid guardian - Growl
	[105] = 8921, -->  druid resto - Moonfire (40 yards)

	[253] = 193455, -->  hunter bm - Cobra Shot
	[254] = 19434, --> hunter marks - Aimed Shot
	[255] = 271788, --> hunter survivor - Serpent Sting

	[62] = 227170, --> mage arcane - arcane blast
	[63] = 133, --> mage fire - fireball
	[64] = 228597, --> mage frost - frostbolt

	[65] = 20473, --> paladin holy - Holy Shock (40 yards)
	[66] = 62124, --> paladin protect - Hand of Reckoning
	[70] = 62124, --> paladin ret - Hand of Reckoning

	[256] = 585, --> priest disc - Smite
	[257] = 585, --> priest holy - Smite
	[258] = 8092, --> priest shadow - Mind Blast

	[259] = 185565, --> rogue assassination - Poisoned Knife (30 yards)
	[260] = 185763, --> rogue outlaw - Pistol Shot (20 yards)
	[261] = 114014, --> rogue sub - Shuriken Toss (30 yards)

	[262] = 188196, --> shaman elemental - Lightning Bolt
	[263] = 187837, --> shaman enhancement - Lightning Bolt (instance cast)
	[264] = 403, --> shaman resto - Lightning Bolt

	[265] = 686, --> warlock aff - Shadow Bolt
	[266] = 686, --> warlock demo - Shadow Bolt
	[267] = 116858, --> warlock destro - Chaos Bolt

	[71] = 355, --> warrior arms - Taunt
	[72] = 355, --> warrior fury - Taunt
	[73] = 355, --> warrior protect - Taunt
}









