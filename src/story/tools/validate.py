#!/usr/bin/env python3
"""Validate Hearthvale narrative data (src/story/data). Run from the project root:
    python3 src/story/tools/validate.py
Checks: every JSON parses; villager/marker/item/event/quest references resolve (or are on the
'requested' lists below); conversations/schedules are well formed. Exit code 1 on errors."""
import json, os, re, sys, glob

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
DATA = os.path.join(ROOT, "src", "story", "data")
errors, warnings = [], []

def err(m): errors.append(m)
def warn(m): warnings.append(m)

def load(rel):
    p = os.path.join(DATA, rel)
    try:
        with open(p, encoding="utf-8") as f:
            return json.load(f)
    except Exception as e:
        err(f"{rel}: JSON error: {e}")
        return None

# ---------------------------------------------------------------- reference sets
VILLAGERS = ["maple", "brann", "posy", "fennick", "barnaby", "juniper", "rowan", "orrin", "pip", "marigold"]
SPEAKERS = set(VILLAGERS) | {"biscuit"}

# Markers Narrative uses: requested from World in team/inbox/world.md. Real ones come from team/MARKERS.md.
REQUESTED_MARKERS = set("""plaza_centre hearth_shrine well notice_board plaza_bench_1 plaza_bench_2 plaza_bench_3 plaza_bench_4
bakery_door bakery_counter smithy_anvil smithy_forge market_stall wardrobe carpenter_yard library_door observatory_deck
herb_garden tavern_door tavern_inside tavern_bar tavern_hearth tavern_patio playground picnic_lawn village_gate plots_path hearth_ledger
home_maple home_brann home_posy home_fennick home_barnaby home_juniper home_rowan home_orrin home_marigold
pier_end pier_bench lake_shore_west lake_shore_east river_bridge waterfall forest_gate quarry_entrance meadow_hill
waystone_forest waystone_quarry waystone_meadow waystone_lake
secret_waterfall_cave secret_hill_tunnel secret_hidden_glade secret_sunken_garden secret_hollow_oak secret_starfall_ruin""".split())
SECRETS = {m for m in REQUESTED_MARKERS if m.startswith("secret_")}

def markers_from_markers_md():
    p = os.path.join(ROOT, "team", "MARKERS.md")
    found = set()
    if os.path.exists(p):
        for line in open(p, encoding="utf-8"):
            m = re.match(r"^\s*[-*]?\s*`?([a-z][a-z0-9_]+)`?\s+[—-]", line)
            if m:
                found.add(m.group(1))
    return found

def scan_ids(path, pattern):
    p = os.path.join(ROOT, path)
    if not os.path.exists(p):
        return set()
    return set(re.findall(pattern, open(p, encoding="utf-8").read()))

SPEC_ITEMS = set("""axe pickaxe hoe watering_can fishing_rod bug_net hammer
seed_carrot seed_tomato seed_potato seed_wheat seed_pumpkin seed_strawberry seed_corn seed_onion
carrot tomato potato wheat pumpkin strawberry corn onion
log plank stone copper_ore iron_ore gold_ore crystal copper_bar iron_bar gold_bar fiber
mushroom wild_berries wildflower sweet_herb minnow trout bass carp salmon koi
butterfly beetle dragonfly ladybug firefly moth
grilled_fish veggie_stew baked_potato berry_pie mushroom_soup pumpkin_soup
house_cottage house_farmhouse windmill well fence fence_gate chest workbench cooking_station scarecrow lamp_post bed chair
table couch rug shelf lamp potted_plant barrel crate flag tent wheelbarrow
oak_log maple_log maple_sap elder_log starwood_log starsteel_ore starsteel_bar
perch catfish sturgeon moonfish sunscale jewel_beetle starwing
worm cricket glow_grub star_lure moonbait garden_plot garden_bed quality_bed
garnet jade amethyst topaz sapphire starheart bird_nest amber golden_acorn maple_sugar heartwood_knot star_sap
blueprint_room_3x3 blueprint_room_5x5 blueprint_room_10x10""".split())
REQUESTED_ITEMS = {"painted_boat", "star_globe", "hearth_brazier"}  # bundle-group reward decor (asked Gameplay/Farm/Art)
SPEC_ITEMS |= REQUESTED_ITEMS
for t in ["axe", "pickaxe", "fishing_rod", "bug_net", "watering_can", "hoe"]:
    for tier in ["copper", "iron", "gold", "starsteel"]:
        SPEC_ITEMS.add(f"{t}_{tier}")
CODE_ITEMS = (scan_ids("src/gameplay/item_data.gd", r'\["([a-z_0-9]+)",')
              | scan_ids("src/fishing/fishing_items.gd", r'\["([a-z_0-9]+)",')
              | scan_ids("src/events/event_defs.gd", r'"id":\s*"([a-z_0-9]+)"')
              | scan_ids("src/social/social_items.gd", r'\["([a-z_0-9]+)",')
              | scan_ids("src/farm/build_catalogue.gd", r'_add\("([a-z_0-9]+)"')
              | scan_ids("src/content/content_defs.gd", r'\["([a-z_0-9]+)",'))   # SPEC v19 rare materials + tonics
for _b in ["bug_terrarium", "aquarium", "gem_cabinet", "curio_shelf"]:
    CODE_ITEMS |= {_b, _b + "_t2", _b + "_t3"}

story_items = load("story_items.json") or {}
STORY_ITEMS = {i["id"] for i in story_items.get("items", [])}
ITEMS = SPEC_ITEMS | CODE_ITEMS | STORY_ITEMS
EVENTS_CODE = scan_ids("src/events/event_defs.gd", r'^\t"([a-z_]+)":\s*\{') or set()
if not EVENTS_CODE:
    EVENTS_CODE = set(re.findall(r'\n\t"([a-z_]+)": \{', open(os.path.join(ROOT, "src/events/event_defs.gd")).read())) if os.path.exists(os.path.join(ROOT, "src/events/event_defs.gd")) else set()
ef = load("events_flavour.json") or {}
EVENTS = set(ef.get("events", {}).keys()) | EVENTS_CODE
PROPOSED_EVENTS = set(ef.get("proposed", {}).keys())
for e in ef.get("events", {}):
    if EVENTS_CODE and e not in EVENTS_CODE:
        warn(f"events_flavour: '{e}' not in src/events/event_defs.gd")

MARKERS_REAL = markers_from_markers_md()
MARKERS = REQUESTED_MARKERS | MARKERS_REAL
SKILLS = {"woodcutting", "mining", "foraging", "fishing", "bug_catching", "farming", "building", "cooking"}

def check_item(ctx, i):
    if i not in ITEMS:
        err(f"{ctx}: unknown item '{i}'")

def check_marker(ctx, m):
    if m not in MARKERS:
        err(f"{ctx}: unknown marker '{m}' (request it from World)")
    elif MARKERS_REAL and m not in MARKERS_REAL:
        warn(f"{ctx}: marker '{m}' requested but not yet in MARKERS.md")

# ---------------------------------------------------------------- parse everything
for p in sorted(glob.glob(os.path.join(DATA, "**", "*.json"), recursive=True)):
    load(os.path.relpath(p, DATA))

# villagers
vf = load("villagers.json") or {}
vil = {v["id"]: v for v in vf.get("villagers", [])}
if sorted(vil) != sorted(VILLAGERS):
    err(f"villagers.json ids {sorted(vil)} != {sorted(VILLAGERS)}")
for vid, v in vil.items():
    for k in ["name", "title", "role", "personality", "bio", "home", "workplace", "rest_day", "look", "gifts", "friendship", "arc", "weather_behaviour"]:
        if k not in v: err(f"villager {vid}: missing {k}")
    check_marker(f"villager {vid}.home", v["home"])
    check_marker(f"villager {vid}.workplace", v["workplace"])
    for tier, items in v["gifts"].items():
        for i in items: check_item(f"villager {vid}.gifts.{tier}", i)
    lv = v["friendship"]["levels"]
    if [l["level"] for l in lv] != [1, 2, 3, 4, 5]: err(f"villager {vid}: friendship levels must be 1..5")
    for w in ["clear", "cloudy", "rain", "storm", "fog", "windy", "rainbow"]:
        if w not in v["weather_behaviour"]: err(f"villager {vid}: weather_behaviour missing {w}")

# dialogue
TIME_BANDS = ["morning", "afternoon", "evening", "night"]
dl_counts = 0
for vid in VILLAGERS:
    d = load(f"dialogue/{vid}.json")
    if not d: continue
    for b in TIME_BANDS:
        if not d.get("greetings", {}).get(b): err(f"dialogue {vid}: no {b} greetings")
    for w in ["clear", "cloudy", "rain", "storm", "fog", "windy", "rainbow"]:
        if not d.get("weather", {}).get(w): err(f"dialogue {vid}: no weather line for {w}")
    for l in "12345":
        if not d.get("friendship", {}).get(l): err(f"dialogue {vid}: no friendship {l} lines")
    for t in ["love", "like", "neutral", "dislike"]:
        if not d.get("gift", {}).get(t): err(f"dialogue {vid}: no gift {t} lines")
    for e in d.get("events", {}):
        if e not in EVENTS and e not in PROPOSED_EVENTS: err(f"dialogue {vid}: unknown event '{e}'")
    for e in EVENTS:
        if e not in d.get("events", {}): err(f"dialogue {vid}: no reaction to event '{e}'")
    def count(x):
        if isinstance(x, str): return 1
        if isinstance(x, list): return sum(count(i) for i in x)
        if isinstance(x, dict): return sum(count(i) for i in x.values())
        return 0
    dl_counts += count(d)

# schedules
sf = load("schedules.json") or {}
for vid in VILLAGERS:
    s = sf.get("villagers", {}).get(vid)
    if not s: err(f"schedules: no schedule for {vid}"); continue
    for kind in ["workday", "restday", "rain"]:
        if kind not in s: err(f"schedules {vid}: missing {kind}")
    for kind, lst in s.items():
        hours = [e["at"] for e in lst]
        if hours != sorted(hours): err(f"schedules {vid}.{kind}: not sorted by hour")
        if not lst or lst[0]["at"] != 0: err(f"schedules {vid}.{kind}: must start at hour 0")
        for e in lst:
            check_marker(f"schedules {vid}.{kind}@{e['at']}", e["place"])
            if e.get("do") not in {"work", "sit", "idle", "chat", "sleep", "eat", "fish", "stroll", "sweep"}:
                err(f"schedules {vid}.{kind}@{e['at']}: bad do '{e.get('do')}'")

# conversations
cf = load("conversations.json") or {}
convs = cf.get("conversations", [])
ids = set()
for c in convs:
    cid = c.get("id")
    if cid in ids: err(f"conversation duplicate id {cid}")
    ids.add(cid)
    w = set(c.get("with", []))
    if not w or not w <= SPEAKERS: err(f"conversation {cid}: bad participants {w}")
    if not 2 <= len(c.get("lines", [])) <= 6: err(f"conversation {cid}: {len(c.get('lines', []))} lines (want 2-6)")
    for l in c.get("lines", []):
        if l.get("who") not in w and l.get("who") != "biscuit": err(f"conversation {cid}: speaker {l.get('who')} not in 'with'")
    if c.get("place"): check_marker(f"conversation {cid}", c["place"])
    if c.get("event") and c["event"] not in EVENTS and c["event"] not in PROPOSED_EVENTS: err(f"conversation {cid}: unknown event {c['event']}")

# bundles
bf = load("bundles.json") or {}
GROUPS, BUNDLES = {}, {}
for g in bf.get("groups", []):
    GROUPS[g["id"]] = g
    if not 4 <= len(g.get("bundles", [])) <= 6: err(f"bundle group {g['id']}: {len(g.get('bundles', []))} bundles (want 4-6)")
    if g.get("keeper") not in VILLAGERS: err(f"bundle group {g['id']}: bad keeper")
    for i in g.get("reward", {}).get("items", {}): check_item(f"group {g['id']} reward", i)
    for b in g.get("reward", {}).get("blueprints", []): check_item(f"group {g['id']} blueprint", b)
    for b in g["bundles"]:
        bid = b["id"]
        if bid in BUNDLES: err(f"bundle dup {bid}")
        BUNDLES[bid] = b
        for k in ["name", "villager", "flavour", "slots", "reward"]:
            if k not in b: err(f"bundle {bid}: missing {k}")
        if b.get("villager") not in VILLAGERS: err(f"bundle {bid}: bad villager")
        n = len(b["slots"])
        if not 3 <= n <= 6: err(f"bundle {bid}: {n} slots (want 3-6)")
        req = b.get("required", n)
        if not 1 <= req <= n: err(f"bundle {bid}: bad required {req}")
        for sl in b["slots"]:
            for i in sl["accept"]: check_item(f"bundle {bid} slot", i)
            if sl.get("qty", 0) < 1: err(f"bundle {bid}: slot qty < 1")
        # solo check: enough slots fillable without event-only items
        EVENT_ONLY = {"stardust", "starstone_shard", "glowcap", "fairy_dust", "bottled_wisplight", "rainbow_petal", "rainbow_rose",
                      "golden_scale", "sky_lantern", "lantern_charm", "prize_ribbon", "silver_bell", "elder_acorn"}
        solo = sum(1 for sl in b["slots"] if any(i not in EVENT_ONLY for i in sl["accept"]))
        if solo < req: err(f"bundle {bid}: only {solo} slots fillable without events, needs {req}")
        for i in b["reward"].get("items", {}): check_item(f"bundle {bid} reward", i)
        for x in b["reward"].get("blueprints", []) + b["reward"].get("recipes", []): check_item(f"bundle {bid} reward", x)

# community goals
cgf = load("community_goals.json") or {}
for g in cgf.get("goals", []):
    t = g.get("target", {})
    its = t.get("item", [])
    for i in (its if isinstance(its, list) else [its]): check_item(f"community goal {g['id']}", i)
    if g.get("villager") not in VILLAGERS: err(f"community goal {g['id']}: bad villager")
    for i in g.get("contributor_reward", {}).get("items", {}): check_item(f"community goal {g['id']} reward", i)
    if g.get("on_complete", {}).get("kind") not in {"festival", "decoration", "merchant", "upgrade", "cosmetic"}: err(f"community goal {g['id']}: bad on_complete.kind")

# quests
qf = load("quests.json") or {}
quests = qf.get("quests", [])
qids = {q["id"] for q in quests}
chapters = {c["chapter"] for c in qf.get("chapters", [])}
OBJ = {"talk_to", "gather", "deliver", "visit", "catch_fish", "catch_bug", "craft", "build", "plant", "harvest",
       "reach_skill_level", "attend_event", "find_secret", "complete_bundle"}
main_by_ch = {}
for q in quests:
    qid = q["id"]
    for k in ["kind", "title", "summary", "giver", "turn_in", "objectives", "rewards", "dialogue"]:
        if k not in q: err(f"quest {qid}: missing {k}")
    if q["kind"] == "main":
        if q.get("chapter") not in chapters: err(f"quest {qid}: bad chapter")
        main_by_ch.setdefault(q["chapter"], []).append(qid)
    for r in q.get("requires", []):
        if r not in qids: err(f"quest {qid}: requires unknown quest {r}")
    for who in [q.get("giver"), q.get("turn_in")]:
        if who and who not in VILLAGERS: err(f"quest {qid}: unknown npc {who}")
    for v in q.get("min_friendship", {}):
        if v not in VILLAGERS: err(f"quest {qid}: min_friendship unknown npc {v}")
    for o in q.get("objectives", []):
        t, tg = o.get("type"), o.get("target", "any")
        ctx = f"quest {qid} {t}"
        if t not in OBJ: err(f"{ctx}: unknown objective type"); continue
        if t in ("talk_to",):
            if tg not in VILLAGERS: err(f"{ctx}: unknown npc {tg}")
        elif t == "deliver":
            check_item(ctx, tg)
            if o.get("npc", q.get("turn_in")) not in VILLAGERS: err(f"{ctx}: deliver needs npc")
        elif t in ("gather", "craft"):
            if tg != "any": check_item(ctx, tg)
        elif t == "catch_fish":
            if tg not in ("any", "pool"): check_item(ctx, tg)
        elif t == "catch_bug":
            if tg != "any": check_item(ctx, tg)
        elif t in ("plant", "harvest"):
            if tg != "any": check_item(ctx, tg)
        elif t == "build":
            if tg not in ("any", "room"): check_item(ctx, tg)
        elif t == "visit":
            check_marker(ctx, tg)
        elif t == "find_secret":
            if tg not in SECRETS: err(f"{ctx}: unknown secret {tg}")
        elif t == "reach_skill_level":
            if tg not in SKILLS: err(f"{ctx}: unknown skill {tg}")
        elif t == "complete_bundle":
            if tg.startswith("group:") or tg.startswith("any:"):
                if tg.split(":", 1)[1] not in GROUPS: err(f"{ctx}: unknown bundle group {tg}")
            elif tg not in BUNDLES: err(f"{ctx}: unknown bundle {tg}")
        elif t == "attend_event":
            if tg != "any" and tg not in EVENTS: err(f"{ctx}: unknown event {tg}")
    rw = q.get("rewards", {})
    for i in rw.get("items", {}): check_item(f"quest {qid} reward", i)
    for b in rw.get("blueprints", []): check_item(f"quest {qid} blueprint", b)
    for r in rw.get("recipes", []): check_item(f"quest {qid} recipe", r)
    for g in rw.get("unlock_bundles", []):
        if g not in GROUPS: err(f"quest {qid}: unlock_bundles unknown group {g}")
    for s in rw.get("xp", {}):
        if s not in SKILLS: err(f"quest {qid}: unknown xp skill {s}")
    for v in rw.get("friendship", {}):
        if v not in VILLAGERS: err(f"quest {qid}: friendship reward unknown npc {v}")
for ch, lst in main_by_ch.items():
    if not 4 <= len(lst) <= 6: err(f"chapter {ch}: {len(lst)} main quests (want 4-6)")
for gid, g in GROUPS.items():
    aq = g.get("unlock", {}).get("after_quest")
    if aq not in qids: err(f"bundle group {gid}: unlock quest {aq} missing")
print(f"bundle groups: {len(GROUPS)}  bundles: {len(BUNDLES)}  community goals: {len(cgf.get('goals', []))}")
for vid in VILLAGERS:
    for sq in vil.get(vid, {}).get("arc", {}).get("quests", []):
        if sq not in qids: err(f"villager {vid}: arc quest {sq} missing")
    for lv in vil.get(vid, {}).get("friendship", {}).get("levels", []):
        sq = lv.get("unlock", {}).get("side_quest")
        if sq and sq not in qids: err(f"villager {vid}: unlock side quest {sq} missing")

# notices / letters
nf = load("notices.json") or {}
for n in nf.get("notices", []):
    if n.get("author") not in SPEAKERS | {"anon"}: err(f"notice {n.get('id')}: bad author")
lf = load("letters.json") or {}
for l in lf.get("letters", []):
    if l.get("from") not in VILLAGERS: err(f"letter {l.get('id')}: bad sender")
    t = l.get("trigger", {})
    if t.get("type") == "quest_complete" and t.get("quest") not in qids: err(f"letter {l.get('id')}: unknown quest")
    for i in l.get("attach", {}).get("items", {}): check_item(f"letter {l.get('id')}", i)

# dialogues
df = load("dialogues.json") or {}
for did, dg in df.get("dialogues", {}).items():
    nodes = dg.get("nodes", {})
    if dg.get("start") not in nodes: err(f"dialogue {did}: bad start")
    for nid, n in nodes.items():
        nxt = [n.get("next", "")] + [c.get("next", "") for c in n.get("choices", [])]
        for x in nxt:
            if x and x not in nodes: err(f"dialogue {did}.{nid}: bad next {x}")

# lore secrets match markers
lore = load("lore.json") or {}
for s in lore.get("secrets", []):
    if s["id"] not in SECRETS: err(f"lore secret {s['id']} not a requested marker")

# ---------------------------------------------------------------- report
not_in_code = sorted(i for i in ITEMS - CODE_ITEMS if i not in STORY_ITEMS)
print(f"villagers: {len(vil)}  conversations: {len(convs)}  quests: {len(quests)} "
      f"(main {sum(len(v) for v in main_by_ch.values())} in {len(main_by_ch)} chapters, side {len(quests) - sum(len(v) for v in main_by_ch.values())})")
print(f"dialogue lines (all villager files): {dl_counts}  notices: {len(nf.get('notices', []))}  letters: {len(lf.get('letters', []))}")
print(f"markers: {len(REQUESTED_MARKERS)} requested, {len(MARKERS_REAL)} in MARKERS.md")
used = set()
def collect(x):
    if isinstance(x, str) and x in ITEMS: used.add(x)
    elif isinstance(x, list): [collect(i) for i in x]
    elif isinstance(x, dict): [collect(k) or collect(v) for k, v in x.items()]
collect(vf); collect(qf); collect(lf); collect(bf); collect(cgf)
pending = sorted(i for i in used if i not in CODE_ITEMS and i in STORY_ITEMS)
spec_pending = sorted(i for i in used if i not in CODE_ITEMS and i not in STORY_ITEMS and not i.startswith("seed_"))
print(f"story items not yet registered by their owners ({len(pending)}): {', '.join(pending)}")
print(f"SPEC items used but not yet literal in game code ({len(spec_pending)}): {', '.join(spec_pending)}")
for w in warnings: print("WARN", w)
for e in errors: print("ERROR", e)
print("OK" if not errors else f"{len(errors)} errors")
sys.exit(1 if errors else 0)
