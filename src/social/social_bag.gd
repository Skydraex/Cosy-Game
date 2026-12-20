class_name SocialBag
extends RefCounted
## Adapter from SocialClient's bag interface to the local player's Inventory autoload.

func count(id: String) -> int:
	return Inventory.count(id)

func remove(id: String, n: int) -> bool:
	return Inventory.remove(id, n)

func add(id: String, n: int) -> int:
	return Inventory.add(id, n)

func coins() -> int:
	return Inventory.coins

func spend(n: int) -> bool:
	return Inventory.spend(n)

func add_coins(n: int) -> void:
	Inventory.add_coins(n)
