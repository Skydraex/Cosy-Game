class_name NpcSampleData
extends RefCounted
## Built-in sample villagers, used only until Narrative's data (src/story/) exists.
## Same schema as NpcData documents (see README.md).

static func villagers() -> Array:
	return [
		{
			"id": "mara", "name": "Mara", "title": "Baker",
			"bio": "Mara runs the bakery by the plaza. She's up before the sun and knows everyone's favourite pastry.",
			"portrait_color": "#e07a8a",
			"appearance": {"hair": "neat", "hat": "none", "top": "mage", "arms": "mage", "legs": "mage", "cape": "none",
				"skin": "#eab48c", "hair_color": "#a0472a", "top_color": "#e07a8a", "legs_color": "#f2e6c8",
				"cape_color": "#f2e6c8", "hat_color": "#f2e6c8"},
			"umbrella": "#e07a8a",
			"home": "home_mara",
			"schedule": [
				{"at": 0.0, "place": "home_mara", "do": "sleep"},
				{"at": 6.0, "place": "bakery_counter", "do": "work", "anim": "Interact"},
				{"at": 11.5, "place": "plaza_centre", "do": "chat"},
				{"at": 12.5, "place": "plaza_bench_1", "do": "eat", "held": "res://assets/kaykit/restaurant/food_ingredient_bun.gltf"},
				{"at": 13.5, "place": "bakery_counter", "do": "work", "anim": "Use_Item"},
				{"at": 17.0, "place": "well", "do": "idle"},
				{"at": 18.5, "place": "tavern_door", "do": "chat"},
				{"at": 21.5, "place": "home_mara", "do": "sleep"},
			],
			"rain_schedule": [
				{"at": 0.0, "place": "home_mara", "do": "sleep"},
				{"at": 6.0, "place": "bakery_counter", "do": "work", "anim": "Interact"},
				{"at": 18.5, "place": "tavern_door", "do": "chat"},
				{"at": 21.0, "place": "home_mara", "do": "sleep"},
			],
			"likes": ["wheat", "strawberry", "wild_berries", "wildflower"],
			"loves": ["berry_pie", "sweet_herb"],
			"dislikes": ["stone", "beetle", "copper_ore"],
			"barks": ["Smells like cinnamon today!", "Morning, {player}!", "Mind the flour, dear.", "Fresh rolls at noon!"],
			"talk": [
				["Oh! A new face. I'm Mara — I bake the bread round here. Welcome to Hearthvale, {player}.",
					"If you ever smell burning, that's just Tobin's forge. Probably."],
				["Back again, {player}? Try a honey roll, first one's free.", "The wheat this year is lovely and golden."],
				["I saved you the crusty end of the loaf. Best bit!", "Tobin pretends he doesn't like my scones. He eats three."],
				["You know, the bakery feels warmer when you drop by.", "My gran's recipe book has a page nobody can read. One day we'll crack it."],
				["{player}! My favourite customer — don't tell the others.", "I'd trust you with my sourdough starter. That's a big deal."],
			],
			"gift_lines": {"love": "Oh my stars, for me? You know me too well!", "like": "How thoughtful — thank you!",
				"neutral": "Ah, thank you, dear.", "dislike": "Oh... I'll... find a place for it."},
		},
		{
			"id": "tobin", "name": "Tobin", "title": "Blacksmith",
			"bio": "Tobin keeps the village forge roaring. Gruff on the outside, a soft heart for anyone who tries hard.",
			"portrait_color": "#c4622d",
			"appearance": {"hair": "beard", "hat": "none", "top": "barbarian", "arms": "barbarian", "legs": "barbarian",
				"cape": "none", "skin": "#bf8258", "hair_color": "#4b3024", "top_color": "#6b4632", "legs_color": "#3d3d44",
				"cape_color": "#6b4632", "hat_color": "#6b4632"},
			"home": "home_tobin",
			"schedule": [
				{"at": 0.0, "place": "home_tobin", "do": "sleep"},
				{"at": 7.0, "place": "smithy_anvil", "do": "work", "anim": "1H_Melee_Attack_Chop", "held": "res://assets/custom/tools/hammer.glb"},
				{"at": 11.5, "place": "plaza_centre", "do": "chat"},
				{"at": 13.0, "place": "smithy_anvil", "do": "work", "anim": "1H_Melee_Attack_Chop", "held": "res://assets/custom/tools/hammer.glb"},
				{"at": 17.5, "place": "notice_board", "do": "idle"},
				{"at": 18.5, "place": "tavern_door", "do": "chat"},
				{"at": 22.5, "place": "home_tobin", "do": "sleep"},
			],
			"likes": ["copper_bar", "iron_bar", "grilled_fish", "log"],
			"loves": ["gold_bar", "crystal"],
			"dislikes": ["wildflower", "butterfly"],
			"barks": ["Hmph.", "Good steel takes patience.", "Watch the sparks.", "Need something mended?"],
			"talk": [
				["Name's Tobin. I fix tools. You'll break yours, everyone does.", "...Welcome. I suppose."],
				["Your axe holding up? Bring it by if it chips.", "Copper's soft, but it's honest metal."],
				["You work hard, {player}. I notice that.", "Mara's scones... they're fine. They're very fine."],
				["My father built this anvil. Made my first nail on it when I was six.", "Come by at dusk — the forge glow is the best light in the valley."],
				["You're alright, {player}. More than alright.", "If you ever need a hand — not a hammer, a hand — you ask me."],
			],
			"gift_lines": {"love": "...That's — that's a fine thing. Thank you.", "like": "Useful. Thanks.",
				"neutral": "Hm. Thanks.", "dislike": "What am I meant to do with this?"},
		},
		{
			"id": "wren", "name": "Wren", "title": "Angler",
			"bio": "Wren spends most days by the water, sketching fish and telling stories nobody can quite believe.",
			"portrait_color": "#5ea8d6",
			"appearance": {"hair": "hood", "hat": "none", "top": "rogue", "arms": "rogue", "legs": "rogue", "cape": "rogue",
				"skin": "#f6c8a2", "hair_color": "#e8c473", "top_color": "#2e8b8b", "legs_color": "#6b4632",
				"cape_color": "#2f5e3a", "hat_color": "#2f5e3a"},
			"umbrella": "#6fa8dc",
			"home": "home_wren",
			"schedule": [
				{"at": 0.0, "place": "home_wren", "do": "sleep"},
				{"at": 5.5, "place": "pier_end", "do": "fish"},
				{"at": 10.0, "place": "lake_shore_west", "do": "stroll"},
				{"at": 11.5, "place": "plaza_centre", "do": "chat"},
				{"at": 12.5, "place": "plaza_bench_2", "do": "sit"},
				{"at": 14.0, "place": "notice_board", "do": "work", "anim": "Interact"},
				{"at": 15.0, "place": "pier_end", "do": "fish"},
				{"at": 19.0, "place": "tavern_door", "do": "chat"},
				{"at": 21.0, "place": "home_wren", "do": "sleep"},
			],
			"likes": ["minnow", "trout", "bass", "mushroom", "dragonfly"],
			"loves": ["koi", "salmon", "firefly"],
			"dislikes": ["iron_ore", "plank"],
			"barks": ["The fish are chatty today.", "Shh — I think something's biting!", "Rain's good for fishing!", "Seen any bubbles out there?"],
			"talk": [
				["Oh, hello! I'm Wren. Don't step on the worms, they're for later.", "The lake's deeper than it looks. Much deeper."],
				["Bubbles on the water mean something rare is down there. Trust me.", "Caught a carp this morning that winked at me."],
				["You've got a patient look about you, {player}. Good angler's look.", "Moonfish only come up at night. I've seen one. Once."],
				["I'm sketching every fish in the valley. Want to see? ...Maybe later, they're messy.", "There's a cave behind the waterfall. Don't tell anyone I told you."],
				["You're my favourite fishing buddy, {player}.", "One day we'll catch the Sunscale together. I just know it."],
			],
			"gift_lines": {"love": "No way! This is perfect, {player}!", "like": "Ooh, nice! Thank you!",
				"neutral": "Thanks! I think?", "dislike": "Um. That's... not very fishy."},
		},
	]

## Scripted conversations between villagers (played when the listed villagers are together).
static func conversations() -> Array:
	return [
		{"id": "mara_tobin_scones", "with": ["mara", "tobin"], "hours": [11.0, 14.0], "lines": [
			{"who": "mara", "text": "Tobin! I made extra scones. Purely by accident."},
			{"who": "tobin", "text": "...I suppose I could take one. To be polite."},
			{"who": "mara", "text": "You took four yesterday."},
			{"who": "tobin", "text": "Politeness is hungry work."},
		]},
		{"id": "wren_tobin_hook", "with": ["wren", "tobin"], "hours": [11.0, 14.0], "lines": [
			{"who": "wren", "text": "Tobin, could you forge me a smaller hook? Tiny. Minnow-sized."},
			{"who": "tobin", "text": "How tiny?"},
			{"who": "wren", "text": "Smaller than that. No — smaller."},
			{"who": "tobin", "text": "Bring me the minnow. I'll measure it."},
		]},
		{"id": "mara_wren_fish", "with": ["mara", "wren"], "lines": [
			{"who": "wren", "text": "Mara! I saw a fish with whiskers this long!"},
			{"who": "mara", "text": "Was it a catfish, love?"},
			{"who": "wren", "text": "...It might have been a catfish."},
		]},
		{"id": "tavern_trio", "with": ["mara", "tobin", "wren"], "hours": [18.0, 23.0], "lines": [
			{"who": "wren", "text": "To the lake! May it always be full of fish."},
			{"who": "mara", "text": "To the oven! May it never burn my bread."},
			{"who": "tobin", "text": "...To the forge."},
			{"who": "wren", "text": "That's it? 'To the forge'?"},
			{"who": "tobin", "text": "It's a good forge."},
		]},
		{"id": "rain_mara_tobin", "with": ["mara", "tobin"], "weather": "rain", "lines": [
			{"who": "mara", "text": "This rain! My poor flour's going to clump."},
			{"who": "tobin", "text": "Good for the crops, though."},
			{"who": "mara", "text": "Since when do you care about crops?"},
			{"who": "tobin", "text": "Since I started liking bread."},
		]},
	]

## Generic exchanges for any two villagers with nothing scripted to say. "a" and "b" are the roles.
static func smalltalk() -> Array:
	return [
		[{"who": "a", "text": "Lovely weather today."}, {"who": "b", "text": "Couldn't ask for better."}],
		[{"who": "a", "text": "Did you hear? Someone new moved into the valley."}, {"who": "b", "text": "I hope they like it here."}],
		[{"who": "a", "text": "How's your day going, {b}?"}, {"who": "b", "text": "Busy! But the good kind of busy."}, {"who": "a", "text": "The best kind."}],
		[{"who": "a", "text": "Have you seen the fireflies lately?"}, {"who": "b", "text": "Every night by the river. Magical."}],
		[{"who": "a", "text": "My feet are tired."}, {"who": "b", "text": "Sit a while, then. The bench is free."}],
	]

static func dialogues() -> Dictionary:
	return {
		"mara_intro": {"start": "n1", "nodes": {
			"n1": {"who": "mara", "text": "Oh, you must be the newcomer! I'm Mara. Have you eaten today, {player}?", "choices": [
				{"text": "Not yet!", "next": "n2", "friendship": 10},
				{"text": "I'm fine, thanks.", "next": "n3"},
			]},
			"n2": {"who": "mara", "text": "Then come by the bakery at noon. Nobody goes hungry in Hearthvale.", "next": ""},
			"n3": {"who": "mara", "text": "Well, the offer stands. Bread waits for no one!", "next": ""},
		}},
	}
