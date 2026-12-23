class_name ContentParty
extends RefCounted
## Minimal party state (SPEC v21 party loot). Host-authoritative, session-scoped (parties are not saved:
## peer ids change between sessions). Every peer holds the same copy; ContentManager syncs it.
## Changes go through ContentManager: invite(peer) / accept(from_peer) / decline(from_peer) / leave() / kick(peer).

const MAX_SIZE := 8

## party id -> Array[int] of peer ids (first = leader)
static var parties: Dictionary = {}
## host only: invited peer -> {from: peer, until_ms}
static var invites: Dictionary = {}
static var _seq := 0

static func party_of(peer: int) -> int:
	for pid in parties:
		if int(peer) in parties[pid]:
			return int(pid)
	return -1

## Party members of `peer`, including `peer`. [peer] alone when not in a party.
static func members(peer: int) -> Array:
	var p := party_of(peer)
	return Array(parties[p]).duplicate() if p >= 0 else [peer]

static func same_party(a: int, b: int) -> bool:
	if a == b:
		return true
	var p := party_of(a)
	return p >= 0 and p == party_of(b)

static func in_party(peer: int) -> bool:
	return party_of(peer) >= 0

## Group key used for loot: "p<id>" for a party, "s<peer>" for a solo player.
static func group_key(peer: int) -> String:
	var p := party_of(peer)
	return ("p%d" % p) if p >= 0 else ("s%d" % peer)

# ------------------------------------------------------------------ host-side mutations (ContentManager calls these)
static func host_invite(from: int, to: int) -> String:
	if from == to:
		return "You can't invite yourself."
	if same_party(from, to):
		return "Already in your party."
	if in_party(to):
		return "%s is already in a party." % Net.player_name(to)
	if members(from).size() >= MAX_SIZE:
		return "Your party is full."
	invites[to] = {"from": from, "until_ms": Time.get_ticks_msec() + 60000}
	return ""

static func host_accept(peer: int, from: int) -> String:
	var inv: Dictionary = invites.get(peer, {})
	if inv.is_empty() or int(inv.from) != from or Time.get_ticks_msec() > int(inv.until_ms):
		return "That invite has expired."
	invites.erase(peer)
	host_leave(peer)
	var p := party_of(from)
	if p < 0:
		_seq += 1
		p = _seq
		parties[p] = [from]
	if parties[p].size() >= MAX_SIZE:
		return "That party is full."
	parties[p].append(peer)
	return ""

static func host_leave(peer: int) -> void:
	var p := party_of(peer)
	if p < 0:
		return
	parties[p].erase(peer)
	if parties[p].size() <= 1:
		parties.erase(p)

## Drop peers that are no longer in the session.
static func host_prune(present: Array) -> bool:
	var changed := false
	for p in parties.keys():
		for m in Array(parties[p]).duplicate():
			if not (int(m) in present):
				parties[p].erase(m)
				changed = true
		if parties[p].size() <= 1:
			parties.erase(p)
			changed = true
	return changed

static func to_json() -> String:
	return JSON.stringify(parties)

static func from_json(s: String) -> void:
	var d = JSON.parse_string(s)
	parties.clear()
	if d is Dictionary:
		for k in d:
			var arr: Array = []
			for m in d[k]:
				arr.append(int(m))
			parties[int(k)] = arr
			_seq = maxi(_seq, int(k))
