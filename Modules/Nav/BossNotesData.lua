-------------------------------------------------------------------------------
-- Flow - Nav/BossNotesData.lua
-- Flow's own note for each boss (0.35.874), shown under its name on Flow Dungeon Map (BossNotes.lua):
-- what it does and what to watch for, in at most three sentences.
--
-- Written for Flow, in Flow's words: nothing here is copied from a guide, a website or another add-on.
-- Where a mechanic isn't certain the note stays general ("no special tricks Flow knows of") rather than
-- wrong. Each is filed by the boss's creature number (the numbers of BossLootData.lua) with the name it
-- was written for: shown only when that name matches what the game calls the boss. A player who finds a
-- note wrong fixes it in game (right-click > Edit); a fix worth everyone's having goes here.
--
-- So far: the dungeons up to about level 50 (The Deadmines to Maraudon). Not yet: Blackrock Depths,
-- Blackrock Spire, Dire Maul, Stratholme, Scholomance, the Sunken Temple, Onyxia, and WoW: Forever's own
-- new dungeons.
-------------------------------------------------------------------------------

local _, ns = ...

local function note(npc, name, text)
    ns:Register("bossNote", npc, { name = name, text = text })
end

local RARE = "A rare that isn't always there: tank it and burn it, no special tricks Flow knows of."

-- Ragefire Chasm
note(11517, "Oggleflint", "The first boss, a trogg. He cleaves, so everyone but the tank stands behind him.")
note(11520, "Taragaman the Hungerer", "His Fire Nova burns everyone close and his uppercut knocks the tank back. Casters keep their distance; melee heal up between novas.")
note(11518, "Jergosh the Invoker", "A caster with Immolate and a curse: interrupt him and remove what you can. Easy for a ready group.")
note(11519, "Bazzalan", "Quick hits with a poison on them: cure the poison and heal through. No other tricks.")

-- The Deadmines
note(596, "Brainwashed Noble", RARE)
note(626, "Foreman Thistlenettle", "Not a hard fight: tank him and kill him. Some quests want what he carries.")
note(599, "Marisa du'Paige", RARE)
note(3586, "Miner Johnson", "In the first mine tunnels. " .. RARE)
note(644, "Rhahk'Zor", "The first boss, an ogre who hits hard and has no tricks. Clear the mobs around him first, then tank and kill.")
note(642, "Sneed's Shredder", "When the Shredder breaks, Sneed climbs out and fights on. Keep some health and cooldowns for him.")
note(643, "Sneed", "Climbs out of his Shredder when it breaks. He can disarm the tank: kill him quickly.")
note(1763, "Gilnid", "In the foundry among goblin workers: clear the workers on the walkways first. Gilnid himself is easy.")
note(646, "Mr. Smite", "At about two thirds and one third health he stomps, stunning everyone near, and goes to his chest to change weapons. Heal up in the pause; he hits hardest with the last one.")
note(647, "Captain Greenskin", "On the ship's deck with his crew: pull the crew first if you can. He cleaves, so only the tank stands in front.")
note(639, "Edwin VanCleef", "Partway through he calls in Defias Blackguards: kill or control them before they reach your healer. Then finish him with your cooldowns.")
note(645, "Cookie", "The ship's murloc cook heals himself by cooking: interrupt or stun it if you can. Otherwise easy.")

-- Wailing Caverns
note(3671, "Lady Anacondra", "A Druid of the Fang: she puts players to sleep and heals herself. Interrupt her heals.")
note(3653, "Kresh", "A big turtle in the water. It does nothing special: tank it and kill it.")
note(3670, "Lord Pythas", "Puts players to sleep, casts Thunderclap and heals himself: interrupt the heals.")
note(3669, "Lord Cobrahn", "Puts players to sleep and turns into a big serpent whose bite poisons. Cure the poison and interrupt his heals.")
note(3674, "Skum", "A big lizard in the water. No special tricks Flow knows of: tank and spank.")
note(5912, "Deviate Faerie Dragon", RARE)
note(3673, "Lord Serpentis", "The same tricks as the other Fang lords: sleep, lightning and heals. Interrupt his heals.")
note(5775, "Verdan the Everliving", "A plant giant whose vines knock everyone near him down. Casters and healers stay back.")
note(3654, "Mutanus the Devourer", "Comes at the end of the Disciple of Naralex's escort. He puts players to sleep and hits everyone near: heal through it.")

-- Shadowfang Keep
note(3914, "Rethilgore", "The first boss, in the cellar off the courtyard. Kill him, then free the prisoner nearby to open the way on. He has no tricks to worry about.")
note(3864, "Fel Steed", "A ghostly horse in the stables. No special tricks Flow knows of: tank it and kill it.")
note(3886, "Razorclaw the Butcher", "In the kitchen. He cleaves, so everyone but the tank stands behind him.")
note(3887, "Baron Silverlaine", "His Veil of Shadow cuts the healing a player takes: remove it if you can, or burn him fast.")
note(4278, "Commander Springvale", "A paladin: interrupt his Holy Light or he heals back up. He stuns with his hammer; heal through it.")
note(3872, "Deathsworn Captain", "Near Commander Springvale. " .. RARE)
note(4279, "Odo the Blindwatcher", "He hits harder as he loses health. Save your cooldowns for the end of the fight.")
note(4274, "Fenrus the Devourer", "A big wolf whose bite poisons: cure it if you can. Otherwise tank and spank.")
note(4627, "Arugal's Voidwalker", "Voidwalkers walk the stairs together. Pull them into a cleared spot and keep them all on the tank.")
note(3927, "Wolf Master Nandos", "Calls wolves into the fight: kill them or keep them on the tank, away from the healer.")
note(4275, "Archmage Arugal", "He teleports around his room and hits hard with shadow bolts: interrupt them, and go to him each time he moves. Clear his room's edges first.")

-- The Stockade
note(1720, "Bruegal Ironknuckle", RARE)
note(1666, "Kam Deepfury", "A dwarf prisoner. No special tricks Flow knows of: tank and spank.")
note(1663, "Dextren Ward", "He fears players: fight him away from other prisoners, so nobody runs into more of them.")
note(1717, "Hamhock", "Casts Chain Lightning that jumps between players: spread out a little.")
note(1696, "Targorr the Dread", "He enrages near the end: save cooldowns for it.")
note(1716, "Bazil Thredd", "Throws a smoke bomb that stuns: heal through it. Otherwise easy.")

-- Blackfathom Deeps
note(4887, "Ghamoo-ra", "A big turtle with thick armour: spells do better than weapons. It tramples, but has no other tricks.")
note(4831, "Lady Sarevess", "Comes with two naga guards: control or kill them first. She casts lightning in front of her and slows players: only the tank stands there.")
note(12876, "Baron Aquanis", "Only there when someone uses the Strange Water Globe's stone in the water. He casts Frostbolt and Frost Nova: casters spread out, melee step out of the nova.")
note(6243, "Gelihast", "In a murloc cave: clear the murlocs first, they come in numbers. He nets players in place; just fight on.")
note(12902, "Lorgus Jett", "Walks with cultists. A shaman: kill his totems and interrupt his lightning.")
note(4830, "Old Serra'kis", "A shark in the flooded room: you fight underwater, so watch your breath. No other tricks.")
note(4832, "Twilight Lord Kelris", "He puts players to sleep and casts Mind Blast: heal through. After him, lighting the shrine's braziers sends waves of mobs: fight each wave where you stand.")
note(4829, "Aku'mai", "A hydra that breathes a poison cloud: step out of it. It goes into a frenzy near the end, so save your cooldowns.")

-- Gnomeregan
note(6231, "Techbot", "An easy robot near the start. No special tricks Flow knows of: tank and kill it.")
note(7361, "Grubbis", "Comes at the end of Blastmaster Emi Shortfuse's event, after waves of troggs pour out of the tunnels: keep Emi alive. Then Grubbis and his pet Chomper: tank both.")
note(7079, "Viscous Fallout", "An ooze in the tunnels with a poison: cure it if you can, and burn it.")
note(6235, "Electrocutioner 6000", "Casts lightning that jumps between players: spread out. It drops the key to the workshop doors.")
note(6229, "Crowd Pummeler 9-60", "In its arena: it hits everyone near it and knocks them back. Casters and healers keep away.")
note(6228, "Dark Iron Ambassador", RARE)
note(7800, "Mekgineer Thermaplugg", "Bombs walk out of the faces on the walls: someone stands by and presses the button under each face that lights up. Burn him meanwhile.")

-- Razorfen Kraul
note(6168, "Roogug", "No special tricks Flow knows of: clear around him and tank and spank.")
note(4424, "Aggem Thorncurse", "A quilboar caster: interrupt him so he can't heal, and kill what he calls up.")
note(4428, "Death Speaker Jargba", "He takes control of a player's mind: control or stun them rather than kill them, and interrupt his shadow bolts.")
note(4438, "Razorfen Spearhide", RARE)
note(4420, "Overlord Ramtusk", "A big quilboar warrior with guards: pull him alone if you can. Then tank and spank.")
note(4842, "Earthcaller Halmgar", RARE)
note(4425, "Blind Hunter", RARE)
note(4422, "Agathelos the Raging", "A huge boar that hits hard and enrages: save your cooldowns for that.")
note(4421, "Charlga Razorflank", "A quilboar priestess who heals herself and her guards: interrupt her heals, and take out her guards first.")

-- Scarlet Monastery
note(6488, "Fallen Champion", "In the Graveyard. " .. RARE)
note(6490, "Azshir the Sleepless", "In the Graveyard. " .. RARE)
note(6489, "Ironspine", "In the Graveyard. " .. RARE)
note(3983, "Interrogator Vishas", "The Graveyard's first boss, a shadow priest: remove his Shadow Word: Pain. He goes down easily.")
note(4543, "Bloodmage Thalnos", "A caster with fire spells and a nova around him: interrupt him, and stay back if you're not tanking.")
note(3974, "Houndmaster Loksey", "Comes with his dogs: kill the dogs or tank them together. He speeds himself up with Bloodlust.")
note(6487, "Arcanist Doan", "At half health he shields himself, then explodes: everyone runs away from him when the shield goes up. He silences and polymorphs too.")
note(3975, "Herod", "He whirlwinds: when he starts to spin, everyone but the tank runs away. When he dies a crowd of trainees runs in: fight them together with area spells.")
note(6575, "Scarlet Trainee", "The trainees that rush in when Herod dies. Weak alone, many together: area spells, and the tank gathers them.")
note(4542, "High Inquisitor Fairbanks", "Tucked away at the back of the Cathedral. No special tricks Flow knows of.")
note(3976, "Scarlet Commander Mograine", "When he dies, High Inquisitor Whitemane comes in and later raises him. He heals himself and can turn immune for a while: be patient.")
note(3977, "High Inquisitor Whitemane", "Comes in when Mograine dies. At about half health she puts everyone to sleep and raises him, then both fight: kill her first and interrupt her heals.")

-- Razorfen Downs
note(7895, "Ambassador Bloodrage", "No special tricks Flow knows of: tank and spank.")
note(7355, "Tuten'kash", "Ring the gong: waves of beasts come, then Tuten'kash. He poisons and webs players: cure the poison.")
note(7356, "Plaguemaw the Rotting", "A diseased beast: cure the disease. Otherwise tank and spank.")
note(7357, "Mordresh Fire Eye", "A skeletal caster with fireballs and a fire nova: interrupt him, and casters stay out of the nova.")
note(8567, "Glutton", "He grows fiercer near the end: save your cooldowns for it.")
note(7354, "Ragglesnout", RARE)
note(7358, "Amnennar the Coldbringer", "His Frost Nova roots everyone near him; casters stay back. Partway through he calls frost spirits: kill them fast.")

-- Uldaman
note(7057, "Digmaster Shovelphlange", RARE)
note(6906, "Baelog", "One of three dwarves who fight together (Baelog, Eric \"The Swift\" and Olaf). Pull them as one and kill them one at a time.")
note(6907, "Eric \"The Swift\"", "One of three dwarves who fight together (Baelog, Eric and Olaf). Pull them as one and kill them one at a time.")
note(6908, "Olaf", "One of three dwarves who fight together (Baelog, Eric and Olaf). Pull them as one and kill them one at a time.")
note(6912, "Remains of a Paladin", "Not a fight: the remains are looked at for a quest.")
note(6910, "Revelosh", "A trogg caster with Chain Lightning: spread out and interrupt. His guards come with him.")
note(7228, "Ironaya", "A stone giant who knocks the tank away and smashes in a wide arc: everyone else stands behind her.")
note(7023, "Obsidian Sentinel", "A stone guardian. No special tricks Flow knows of: tank and spank.")
note(7206, "Ancient Stone Keeper", "Calls up sand storms that wander the room: keep out of them.")
note(7291, "Galgann Firehammer", "A dwarf with fire spells and a fire nova: casters stay back, and interrupt what you can.")
note(4854, "Grimlok", "A trogg chief who shrinks players and casts lightning: interrupt him. Take out his guards first.")
note(2748, "Archaedas", "As the fight goes on he wakes stone dwarves, then big Vault Warders: area spells for the dwarves, the tank holds the Warders. Burn him: the longer it lasts, the more wake.")

-- Zul'Farrak
note(10080, "Sandarr Dunereaver", RARE)
note(10082, "Zerillis", RARE)
note(10081, "Dustwraith", RARE)
note(7272, "Theka the Martyr", "He changes shape partway through: keep going. Don't wake the scarabs around his room.")
note(8127, "Antu'sul", "Calls basilisks and totems on his hill: break the healing totem first, then him. Area spells help with the basilisks.")
note(7271, "Witch Doctor Zum'rah", "Raises zombies from the graves around him and drops a healing ward: smash the ward and kill him fast.")
note(7795, "Hydromancer Velratha", "A naga caster by the pool: interrupt her heals.")
note(7273, "Gahz'rilla", "Called up at the pool with the Mallet of Zul'Farrak. He freezes players solid and slams: heal through it, and keep him off the healer.")
note(7796, "Nekrum Gutchewer", "Comes with Shadowpriest Sezz'ziz after the waves on the temple stairs. Kill Sezz'ziz first.")
note(7275, "Shadowpriest Sezz'ziz", "Comes with Nekrum after the waves on the temple stairs. He heals and shields: interrupt him and kill him first.")
note(7604, "Sergeant Bly", "One of the prisoners you free at the temple: they help you hold the stairs, then turn on you. Kill them one at a time.")
note(7797, "Ruuzlu", "Chief Ukorz Sandscalp's bodyguard at the top of the temple: pull him first if you can.")
note(7267, "Chief Ukorz Sandscalp", "At the top of the temple with Ruuzlu. He cleaves and enrages near the end: only the tank in front, and save cooldowns.")

-- Maraudon
note(13282, "Noxxion", "Every so often he goes still and spawns little slimes: kill them with area spells. Cure his poison.")
note(12258, "Razorlash", "A thorny beast that cleaves and pierces armour: only the tank stands in front.")
note(12236, "Lord Vyletongue", "A satyr who shoots from range and blinks away: chase him, or pull him round a corner. Clear his guards first.")
note(12237, "Meshlok the Harvester", RARE)
note(12225, "Celebras the Cursed", "Roots players and casts Wrath: interrupt him. When he dies his spirit has a quest for you.")
note(12203, "Landslide", "A rock giant who knocks players back and calls rock elementals: kill them. Fight him with your backs to a wall.")
note(13601, "Tinkerer Gizlock", "A goblin with a flame gun and bombs: only the tank in front, and heal through.")
note(13596, "Rotgrip", "A big crocolisk that pierces armour. Otherwise tank and spank.")
note(12201, "Princess Theradras", "She throws boulders at players far from her and knocks down those near: casters stand at middle range. A long fight: spend mana carefully.")
