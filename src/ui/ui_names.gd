class_name UiNames
extends RefCounted
## Cozy fantasy name generator for the character creator ("Random name" button).
## All names are invented / generic — nothing tied to real people.

const FIRST := [
	"Acorn", "Ada", "Aeris", "Alder", "Alma", "Amber", "Anise", "Apple", "Ash", "Aster",
	"Autumn", "Basil", "Bean", "Bel", "Bellamy", "Berry", "Birch", "Blossom", "Bramble", "Briar",
	"Bree", "Brook", "Bryn", "Bumble", "Button", "Calla", "Calico", "Camellia", "Caraway", "Cedar",
	"Clover", "Coral", "Cosmo", "Cricket", "Cyrus", "Dahlia", "Daisy", "Dandelion", "Dash", "Dew",
	"Dorin", "Dove", "Dusk", "Ebb", "Elm", "Elio", "Elowen", "Ember", "Emrys", "Esme",
	"Fable", "Fennel", "Fern", "Fig", "Finch", "Fiora", "Flint", "Flora", "Forrest", "Fox",
	"Gale", "Garnet", "Ginger", "Glimmer", "Gwyn", "Hazel", "Heather", "Holly", "Honey", "Hopper",
	"Ivy", "Indigo", "Iris", "Isla", "Jasper", "Juniper", "Kestrel", "Kip", "Kit", "Lark",
	"Laurel", "Lavender", "Leaf", "Linden", "Lilou", "Lumi", "Luna", "Lyra", "Mabel", "Maple",
	"Marigold", "Meadow", "Merrin", "Milo", "Mint", "Mira", "Misty", "Moss", "Myrtle", "Nettle",
	"Nim", "Nova", "Nutmeg", "Oak", "Odette", "Olive", "Onyx", "Orla", "Otto", "Paisley",
	"Pebble", "Pepper", "Peony", "Petal", "Pip", "Plum", "Poppy", "Primrose", "Quill", "Quince",
	"Rain", "Raven", "Reed", "Remy", "Robin", "Rosalind", "Rosemary", "Rowan", "Ruby", "Rue",
	"Rustle", "Saffron", "Sage", "Sorrel", "Sparrow", "Spruce", "Sprout", "Sky", "Skye", "Sol",
	"Sorin", "Story", "Sunny", "Tansy", "Tarragon", "Teal", "Thistle", "Thyme", "Toffee", "Tulip",
	"Twig", "Vale", "Velvet", "Verbena", "Wren", "Willow", "Winnie", "Wisp", "Yarrow", "Zinnia",
	"Arlo", "Bastian", "Corin", "Darby", "Eldric", "Ferris", "Gideon", "Hollis", "Ivo", "Jory",
	"Kael", "Lorcan", "Merrick", "Niall", "Osric", "Perrin", "Quentin", "Rhett", "Silas", "Tobin",
	"Ulric", "Vesper", "Wilder", "Yorick", "Zephyr", "Aurelie", "Brielle", "Celeste", "Delphine", "Evangeline",
	"Faye", "Genevieve", "Hestia", "Ines", "Jolie", "Kaia", "Liesel", "Maelle", "Nell", "Opaline",
]

const LAST := [
	"Applewhistle", "Acornfield", "Amberbrook", "Ashgrove", "Barleycorn", "Beanstalk", "Berrybright", "Birchwhistle",
	"Bramblewood", "Brightmeadow", "Bumblefoot", "Buttercup", "Candlewick", "Cloverleaf", "Cobblestone", "Copperkettle",
	"Cozybottom", "Cricketsong", "Dandelight", "Dewdrop", "Dimplewood", "Driftwood", "Elderberry", "Emberly",
	"Fairweather", "Featherfoot", "Fennelby", "Fernsworth", "Fiddlefern", "Fizzlewick", "Foxglove", "Gingersnap",
	"Goldenrod", "Hazelnut", "Hearthstone", "Hedgerow", "Hollyhock", "Honeydew", "Honeysuckle", "Hopscotch",
	"Kettleburn", "Lanternlight", "Larkspur", "Lilypad", "Longbottom", "Marblemoss", "Meadowsweet", "Mistletoe",
	"Moonpetal", "Mossbottom", "Muddlefoot", "Mugwort", "Nettlebrook", "Nimblefinger", "Nutbrown", "Oakenshield",
	"Oatcake", "Pebblebrook", "Peppercorn", "Picklewick", "Pinecone", "Plumpudding", "Puddleby", "Quillfeather",
	"Rainwhistle", "Rosehip", "Rumblebelly", "Sagebrush", "Scufflebean", "Shortbread", "Snapdragon", "Snickerdoodle",
	"Sorrelwood", "Springwater", "Sprocket", "Starflower", "Stillwater", "Sugarplum", "Sunpatch", "Swiftbrook",
	"Teacup", "Thimbleberry", "Thistledown", "Tinkerbottle", "Toadstool", "Treacle", "Tumbleweed", "Twinkletoes",
	"Underhill", "Velvetleaf", "Wafflebee", "Whistlewood", "Wickerbasket", "Willowmere", "Windlebrook", "Woolsey",
]

static func random_name(rng: RandomNumberGenerator = null) -> String:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	for _i in 20:
		var n := "%s %s" % [FIRST[rng.randi() % FIRST.size()], LAST[rng.randi() % LAST.size()]]
		if n.length() <= 20: return n
	return FIRST[rng.randi() % FIRST.size()]

## Returns "" when valid, otherwise a friendly reason.
static func validate(name: String, taken: PackedStringArray, ignore: String = "") -> String:
	var n := name.strip_edges()
	if n.length() < 1: return "Your character needs a name."
	if n.length() > 20: return "Names can be up to 20 characters."
	if n.validate_filename() != n: return "Names can't use  : / \\ ? * \" < > |"
	var mod: Dictionary = load("res://src/social/text_filter.gd").check(n, "name", {"own_name": n})   # v22 moderation (Social)
	if not mod.ok: return String(mod.message)
	for t in taken:
		if t.to_lower() == n.to_lower() and t != ignore:
			return "You already have a character called %s." % t
	return ""
