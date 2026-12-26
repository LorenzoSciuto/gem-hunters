## A fast press and release must reach the right hunter even between physics
## ticks. Losing a phone stops only its controls, never the keyboard or a peer.
extends "res://tests/match_test.gd"

const PAD: String = "res://autoloads/PhonePad.gd"
const SAMPLE: Dictionary = {"axes": [0.0, -1.0, 0.0, 0.0],
	"buttons": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]}


func _run_test() -> void:
	var players: Array[Node] = await start_match(3, constants.MatchMode.TIME, 1)
	input.pair_phone(2, game.get_num_humans())
	expect(input.phones.is_empty(), "a bot cannot be paired")
	var first: Node = _pad(0)
	var second: Node = _pad(1)
	var press: Dictionary = SAMPLE.duplicate(true)
	press.buttons[first.KeyPosition.LB] = 1
	first.sample(press)
	first.sample(SAMPLE)
	second.sample(SAMPLE)
	await physics_frame
	await physics_frame
	expect(players[0].look.first_person and not players[1].look.first_person, "only P1 switches view")
	var forward: String = input.action_name(0, "move_forward")
	Input.action_press(forward)
	first.set_state(first.State.RESERVED)
	expect(first.move == Vector2.ZERO and Input.is_action_pressed(forward), "a drop keeps local input")
	expect(second.move == Vector2.UP, "P2 keeps moving")
	Input.action_release(forward)
	first.sample(SAMPLE)
	expect(first.move == Vector2.ZERO, "a late sample cannot revive an offline phone")
	first.set_state(first.State.PAIRED)
	expect(first.move == Vector2.ZERO, "resume starts neutral")
	first.sample(SAMPLE)
	expect(first.move == Vector2.UP, "fresh input works after resume")
	input.drop_phone(0)
	expect(not input.phones.has(0) and input.phones[1] == second, "leaving frees just one seat")
	input.drop_phone(1)
	finish()


func _pad(pid: int) -> Node:
	var pad: Node = load(PAD).new()
	pad.player_id = pid
	input.phones[pid] = pad
	input.add_child(pad)
	pad.set_state(pad.State.PAIRED)
	return pad
