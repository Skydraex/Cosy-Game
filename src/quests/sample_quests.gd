extends RefCounted
## Sample quest data used until Narrative's res://src/story/quest_data.gd lands.
## Same schema as Narrative's file (see src/quests/README.md). NPC ids: mayor, fisher, baker.

static func npc_names() -> Dictionary:
	return {"mayor": "Mayor Rosalind", "fisher": "Old Finn", "baker": "Hazel"}

static func chapters() -> Array:
	return [
		{"chapter": 1, "title": "New Roots", "blurb": "A fresh start in a sleepy valley that has been waiting for someone just like you."},
		{"chapter": 2, "title": "Whispers by the Falls", "blurb": "Strange lights flicker behind the waterfall. The valley is keeping a secret."},
		{"chapter": 3, "title": "The Lantern Festival", "blurb": "The whole valley gathers to light the sky. Something old stirs with it."},
	]

static func quests() -> Array:
	return [
		# ------------------------------------------------------------ chapter 1 (main)
		{"id": "ch1_arrival", "kind": "main", "chapter": 1, "title": "A Fresh Start",
			"summary": "You've arrived in Hearthvale with a bag of tools and a head full of dreams. Take a look around the plaza.",
			"giver": "", "turn_in": "",
			"objectives": [
				{"type": "visit", "target": "notice_board", "count": 1, "text": "Read the notice board in the plaza"},
				{"type": "talk_to", "target": "mayor", "count": 1, "text": "Say hello to Mayor Rosalind"},
			],
			"rewards": {"coins": 50},
			"dialogue": {"complete": ["Oh! A new face! Welcome, welcome to Hearthvale.", "We've kept a plot of land aside for someone just like you."]}},
		{"id": "ch1_roots", "kind": "main", "chapter": 1, "title": "Putting Down Roots",
			"summary": "Rosalind wants to see your little farm sprout. Gather some wood and get your first seeds in the ground.",
			"giver": "mayor", "turn_in": "mayor", "requires": ["ch1_arrival"],
			"objectives": [
				{"type": "gather", "target": "log", "count": 5, "text": "Chop some logs", "marker": "forest_gate"},
				{"type": "plant", "target": "any", "count": 3, "text": "Plant seeds on your plot"},
			],
			"rewards": {"coins": 80, "items": {"seed_carrot": 6, "seed_potato": 4}, "xp": {"farming": 30}},
			"dialogue": {
				"offer": ["Every good life in the valley starts with a little dirt under the fingernails.", "Fetch some wood and plant a few seeds, would you?"],
				"progress": ["Logs from the forest edge, seeds in your soil. You'll get there!"],
				"complete": ["Look at that! Sprouts already. You're a natural."]}},
		{"id": "ch1_fishy", "kind": "main", "chapter": 1, "title": "Something Fishy",
			"summary": "Old Finn spends every morning on the pier. He swears the lake is friendlier to newcomers.",
			"giver": "fisher", "turn_in": "fisher", "requires": ["ch1_arrival"],
			"objectives": [
				{"type": "visit", "target": "pier_end", "count": 1, "text": "Walk out to the end of the pier"},
				{"type": "catch_fish", "target": "any", "count": 3, "text": "Catch 3 fish"},
			],
			"rewards": {"coins": 60, "items": {"worm_bait": 10}, "xp": {"fishing": 40}, "recipes": ["grilled_fish"]},
			"dialogue": {
				"offer": ["Hrm. Another one wanting to learn the line, eh?", "Go stand at the end of the pier and catch me three fish. Any fish."],
				"progress": ["Patience. The lake rewards patience."],
				"complete": ["Three! Not bad at all. Here, take some worms. And my grilled fish recipe — don't tell Hazel."]}},
		{"id": "ch1_supper", "kind": "main", "chapter": 1, "title": "Supper for the Square",
			"summary": "Hazel the baker is feeding the whole plaza tonight and needs an extra pair of hands at the cooking station.",
			"giver": "baker", "turn_in": "baker", "requires": ["ch1_fishy"],
			"objectives": [
				{"type": "craft", "target": "grilled_fish", "count": 1, "text": "Cook a Grilled Fish", "marker": "cooking_station"},
				{"type": "deliver", "target": "grilled_fish", "count": 1, "npc": "baker", "text": "Bring the Grilled Fish to Hazel"},
			],
			"rewards": {"coins": 90, "items": {"berry_pie": 2}, "xp": {"cooking": 40}},
			"dialogue": {
				"offer": ["You're the one Finn's been grumbling about? Good! Grumbling means he likes you.", "Cook me a grilled fish for the supper table, would you, dear?"],
				"progress": ["The cooking station's just by the plaza. Mind the sparks!"],
				"complete": ["Oh, it smells wonderful. Take a pie — no, take two."]}},
		{"id": "ch1_lanterns", "kind": "main", "chapter": 1, "title": "Lights in the Valley",
			"summary": "As dusk settles, Rosalind asks you to help gather fireflies for the plaza lanterns.",
			"giver": "mayor", "turn_in": "mayor", "requires": ["ch1_roots", "ch1_supper"],
			"objectives": [
				{"type": "catch_bug", "target": "any", "count": 2, "text": "Catch 2 bugs with your net", "marker": "meadow_hill"},
				{"type": "reach_skill_level", "target": "woodcutting", "count": 2, "text": "Reach Woodcutting level 2"},
				{"type": "talk_to", "target": "mayor", "count": 1, "text": "Report back to Rosalind"},
			],
			"rewards": {"coins": 150, "blueprints": ["blueprint_room_3x3"], "xp": {"bug_catching": 30}},
			"dialogue": {
				"offer": ["The plaza lanterns are looking a little sad. Bugs from the meadow will brighten them right up!"],
				"progress": ["The meadow's east of the village. Bring your net!"],
				"complete": ["Hearthvale already feels brighter with you in it.", "Here — a blueprint for a new room. Your home should grow with you."]}},
		# ------------------------------------------------------------ chapter 2 (main)
		{"id": "ch2_whispers", "kind": "main", "chapter": 2, "title": "Whispers by the Falls",
			"summary": "Finn has seen a light flickering behind the waterfall at night. Someone ought to take a look.",
			"giver": "fisher", "turn_in": "fisher",
			"objectives": [
				{"type": "find_secret", "target": "secret_waterfall_cave", "count": 1, "text": "Find the way behind the waterfall"},
			],
			"rewards": {"coins": 200, "xp": {"foraging": 60}},
			"dialogue": {"offer": ["Lights. Behind the falls. Don't look at me like that — I know what I saw."],
				"complete": ["A cave? All these years... well I'll be."]}},
		{"id": "ch2_gathering", "kind": "main", "chapter": 2, "title": "The Valley Gathers",
			"summary": "Something brings the whole valley together. Join in when it happens.",
			"giver": "mayor", "turn_in": "mayor", "requires": ["ch2_whispers"],
			"objectives": [
				{"type": "attend_event", "target": "any", "count": 1, "text": "Join a valley event"},
				{"type": "harvest", "target": "any", "count": 5, "text": "Harvest 5 crops"},
			],
			"rewards": {"coins": 250, "blueprints": ["blueprint_room_5x5"]},
			"dialogue": {"offer": ["When something happens in the valley, we all turn up. That's the Hearthvale way."]}},
		# ------------------------------------------------------------ side quests
		{"id": "side_bubbles", "kind": "side", "title": "Bubbles in the Shallows",
			"summary": "Finn says rare fish gather where the water bubbles. Try your luck in one of the pools.",
			"giver": "fisher", "turn_in": "fisher", "requires": ["ch1_fishy"],
			"objectives": [{"type": "catch_fish", "target": "pool", "count": 1, "text": "Catch a fish from a bubbling pool"}],
			"rewards": {"coins": 120, "items": {"worm_bait": 10}, "xp": {"fishing": 60}},
			"dialogue": {"offer": ["See the bubbles out there? Something big likes those spots."],
				"complete": ["Now that's a fish worth bragging about."]}},
		{"id": "side_berries", "kind": "side", "title": "Berry Good Pie",
			"summary": "Hazel's pie tin is empty and the berry bushes are heavy with fruit.",
			"giver": "baker", "turn_in": "baker", "requires": ["ch1_supper"],
			"objectives": [
				{"type": "gather", "target": "wild_berries", "count": 6, "text": "Pick wild berries"},
				{"type": "deliver", "target": "wild_berries", "count": 6, "npc": "baker", "text": "Bring the berries to Hazel"},
			],
			"rewards": {"coins": 100, "items": {"berry_pie": 3}, "recipes": ["berry_pie"]},
			"dialogue": {"offer": ["Six handfuls of berries and I'll teach you my pie."], "complete": ["Perfect! Now watch closely — butter first."]}},
		{"id": "side_blooms", "kind": "side", "title": "A Blooming Plaza",
			"summary": "Rosalind would love some wildflowers to brighten up the plaza planters.",
			"giver": "mayor", "turn_in": "mayor", "requires": ["ch1_arrival"],
			"objectives": [{"type": "deliver", "target": "wildflower", "count": 4, "npc": "mayor", "text": "Bring Rosalind 4 wildflowers"}],
			"rewards": {"coins": 70, "xp": {"foraging": 30}},
			"dialogue": {"offer": ["Wildflowers grow all over the meadow. Bring me a few?"], "complete": ["Lovely! The planters will be the talk of the town."]}},
	]
