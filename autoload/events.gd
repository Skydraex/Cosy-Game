extends Node
## Global signal bus. Any module can emit/connect without holding references.
## Keep this list in sync with SPEC.md.

# --- Flow ---
signal world_ready                                  # World scene finished building (terrain, nodes, plots)
signal local_player_spawned(player: Node3D)         # the player this machine controls
signal player_spawned(peer_id: int, player: Node3D) # any player (local or remote)
signal player_despawned(peer_id: int)

# --- UI / feedback ---
signal toast(text: String, kind: String)            # kind: "info" | "good" | "warn" | "level"
signal interact_prompt(text: String)                # "" hides the prompt
signal ui_panel_toggled(panel: String, open: bool)  # "inventory","shop","skills","build","pause","chat","wardrobe","creator"
signal open_panel(panel: String, data: Dictionary)  # ask UI to open a panel (e.g. shop from kiosk)
signal chat_message(from_name: String, text: String)

# --- Inventory / economy ---
signal inventory_changed
signal hotbar_selected(index: int, item_id: String) # item_id "" when empty
signal coins_changed(amount: int)
signal item_gained(item_id: String, qty: int)       # for pickup popups
signal use_item(item_id: String, player: Node3D)    # left-click with nothing interactable in focus (farm tools, seeds, food)
signal interact_focus_changed(target: Node)         # player's focused interactable (null = none)

# --- Skills ---
signal xp_gained(skill: String, amount: int, total: int)
signal level_up(skill: String, level: int)

# --- World / time ---
signal time_changed(day: int, minute: int)          # emitted every in-game minute
signal new_day(day: int)

# --- Farm / building ---
signal plot_claimed(plot_id: int, owner_name: String)
signal build_mode_changed(active: bool)
