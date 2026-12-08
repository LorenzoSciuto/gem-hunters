## Collector mode in real matches, replayed with the game-over Rematch button:
## a full collection brings the golden gem, a rival without one resets every
## collection with it (and no stale gold follows), the next full collection
## brings it back and wins. Each rematch starts with the superpower ready.
extends "res://tests/match_test.gd"

const ROUNDS: int = 3
## Longer than COLLECT_GOLDEN_DELAY plus COLLECT_GOLDEN_ARM_DELAY.
const GOLD_WAIT: float = 3.0
const TRAP_SCENE: String = "res://scenes/traps/TrapBanana.tscn"
const PHYSICS_SETTLE: float = 0.3


func _run_test() -> void:
	var players: Array[Node] = await start_match(2, constants.MatchMode.COLLECT, 0)
	for round_index: int in ROUNDS:
		if round_index > 0:
			players = await _rematch()
		await _play_round(players, round_index)
	finish()


func _play_round(players: Array[Node], round_index: int) -> void:
	var tag: String = "round %d: " % round_index
	var pad: Node = root.find_children("*", "ItemPad", true, false)[0]
	expect(pad._super_ready_at <= game.game_time(), tag + "the superpower starts ready")

	_complete(0)
	await wait(GOLD_WAIT)
	expect(_gold().size() == 1, tag + "a full collection brings the golden gem")
	# Lose a colour and complete again while the gold waits: a second completion.
	game.remove_gems(0, 1)
	_complete(0)
	await wait(GOLD_WAIT)

	var spot: Vector3 = (_gold()[0] as Node3D).global_position
	var away: Vector3 = (players[0] as Node3D).global_position
	game.add_gems(1, 1, true, 0)
	await _walk_into_gold(players[1])
	expect(game.is_playing() and game.get_score(0) == 0 and game.get_score(1) == 0,
		tag + "the gold in incomplete hands empties every collection")
	(players[1] as Node3D).global_position = away
	await wait(GOLD_WAIT)
	expect(_gold().is_empty(), tag + "no gold follows a reset while nobody is full")

	# A rival stands on the gold's spot: it still appears, and shows before they take it.
	(players[1] as Node3D).global_position = spot
	_complete(0)
	await wait(constants.COLLECT_GOLDEN_DELAY + PHYSICS_SETTLE)
	expect(_gold().size() == 1 and game.has_full_collection(0), tag + "the gold appears under a rival and shows first")
	await wait(constants.COLLECT_GOLDEN_ARM_DELAY)
	expect(game.is_playing() and game.get_score(0) == 0, tag + "then the rival standing on it takes it")
	(players[1] as Node3D).global_position = away

	# A trap left on the spot makes way for the gold.
	var trap: Node3D = (load(TRAP_SCENE) as PackedScene).instantiate()
	trap.owner_player_id = 1
	players[0].get_parent().add_child(trap)
	trap.global_position = spot
	_complete(0)
	await wait(GOLD_WAIT)
	expect(_gold().size() == 1 and not is_instance_valid(trap), tag + "a trap on the spot makes way for the gold")
	await _walk_into_gold(players[0])
	expect(not game.is_playing() and game.get_leader() == 0, tag + "a full collection wins with the gold")


func _complete(player_id: int) -> void:
	for color: int in constants.COLLECT_COLORS.size():
		game.add_gems(player_id, 1, true, color)
	expect(game.has_full_collection(player_id), "hunter %d holds every colour" % player_id)


func _gold() -> Array[Node]:
	return get_nodes_in_group(constants.GROUP_PICKUPS).filter(
		func(node: Node) -> bool: return "is_golden" in node and node.is_golden)


func _walk_into_gold(hunter: Node) -> void:
	var gold: Array[Node] = _gold()
	if gold.is_empty():
		return
	(hunter as Node3D).global_position = (gold[0] as Node3D).global_position
	await wait(PHYSICS_SETTLE)


## Waits for the game-over screen, presses Rematch and returns the new hunters.
func _rematch() -> Array[Node]:
	while root.find_child("RematchButton", true, false) == null:
		await process_frame
	(root.find_child("RematchButton", true, false) as Button).pressed.emit()
	await wait(SCENE_SETTLE_TIME)
	while not game.is_playing():
		await process_frame
	return get_nodes_in_group(constants.GROUP_PLAYERS)
