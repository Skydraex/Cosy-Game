extends Node
## P59 / P60 / P62 (owner v0.2.2): the Lost Pup event.
##  P59  Biscuit is a real-sized dog (about 0.42 m at the shoulder) standing on the ground, not on a planter.
##  P60  carried cradled at chest height in the arms (never on the head), with the carry pose; a bubble on pickup.
##  P62  only ONE Biscuit exists at every stage: Pip's everyday dog is away while he's lost and the returned Biscuit
##       becomes Pip's dog again (also after the event ends).
##   tools/godot.sh --headless res://tests/lost_pet_test.tscn

var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[lostpet] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "DogFinder", "appearance": {}}
	main.start_host(false, "LostPetTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	var me := Net.local_player()
	var evm: Node = get_tree().root.get_node_or_null("Main/WorldRoot/Events")
	var npcs: Node = get_tree().root.get_node_or_null("Main/WorldRoot/NPCs")
	var world: Node = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	ok(me != null and evm != null and npcs != null, "world booted")
	if me == null or evm == null or npcs == null: return _finish()
	GameState.set_time(GameState.day(), 10 * 60)
	npcs.resync()
	await wait(2.0)
	var rp = npcs.get("pet")
	ok(rp != null and not bool(rp.get("hidden")), "Pip's dog is with Pip before the event (not hidden)")
	for u in GameState.world.events.active.keys(): evm.end_event(u)
	await wait(0.5)
	var uid := String(evm.force_event("lost_pet"))
	ok(uid != "", "Lost Pup started")
	if uid == "": return _finish()
	await wait(1.5)
	var ev: Node = evm.event_node(uid)
	ok(ev != null and ev.has_method("biscuits_visible"), "event node found")
	if ev == null: return _finish()
	print("[lostpet] NOTE resident: hidden=%s visible=%s in_tree_visible=%s owner_hidden=%s" % [rp.get("hidden"), rp.visible, rp.is_visible_in_tree(), rp.owner_node.get("net_hidden") if rp.owner_node else "-"])
	ok(int(ev.biscuits_visible()) == 1, "while lost: exactly one Biscuit (%d)" % ev.biscuits_visible())
	var pet: Node3D = ev.get("_pet")
	var sc := pet.global_transform.basis.get_scale().x
	ok(absf(sc * 0.49 - 0.42) < 0.05, "real dog size: about %.2f m at the shoulder" % (sc * 0.49))
	var gy: float = world.height_at(pet.global_position.x, pet.global_position.z)
	ok(absf(pet.global_position.y - gy) < 0.05, "standing on the ground (%.2f m above it)" % (pet.global_position.y - gy))
	# pick him up (the host request the [E] prompt sends)
	me.global_position = pet.global_position + Vector3(1.0, 0.3, 0)
	ev.host_request(Net.my_id(), "carry", [])
	await wait(1.0)
	ok(int(ev.get("_carried_by")) == Net.my_id(), "picked up")
	ok(int(ev.biscuits_visible()) == 1, "while carried: exactly one Biscuit (%d)" % ev.biscuits_visible())
	var rel := pet.global_position - me.global_position
	ok(rel.y > 0.7 and rel.y < 1.4, "carried at chest height, not on the head (%.2f m above the feet)" % rel.y)
	var hint: Label3D = ev.get("_hint")
	ok(hint != null and hint.visible and hint.text.contains("belongs to"), "pickup bubble: '%s'" % (hint.text if hint else ""))
	var model = me.get("model")
	ok(model == null or String(model.get("_upper_anim")) in ["hv/walk_carry", ""], "carry pose on the arms (%s)" % (model.get("_upper_anim") if model else "-"))
	# take him home
	ev.host_request(Net.my_id(), "return", [])
	for i in 8:
		await wait(0.5)
		ok(int(ev.biscuits_visible()) == 1, "handing over, step %d: exactly one Biscuit (%d)" % [i, ev.biscuits_visible()])
	ok(rp.is_visible_in_tree(), "after the hand-over Biscuit is Pip's dog again")
	evm.end_event(uid)
	await wait(2.5)
	var resident_ok: bool = rp != null and is_instance_valid(rp) and rp.is_visible_in_tree()
	ok(resident_ok, "after the event: Pip's dog is with Pip (one dog)")
	_finish()

func _finish() -> void:
	print("[lostpet] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/DogFinder.json")
	DirAccess.remove_absolute("user://worlds/LostPetTest.json")
	get_tree().quit(1 if fails else 0)
