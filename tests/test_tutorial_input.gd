extends SceneTree
## Plays the tutorial with real mouse events (move, press, release) aimed at what the coach
## highlights, the way a player would. Catches steps whose highlighted spot does not take a tap.
## Needs a display: xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/test_tutorial_input.gd
## Must print "all passed".

var main
var t: Tutorial
var g: GameState
var fails := 0


func _init() -> void:
	Settings.force_off = true
	Session.tutorial = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(6)
	t = main.tutorial
	g = main.game

	_check(t.coach._back.visible and t.coach._back.disabled, "Back shows greyed out on the first step")
	await _expect_step(0, func(): await _click(_center(t.coach._next)))
	await _expect_step(1, func(): await _click(t._cell_rect(Tutorial.UNIT_START).get_center()))
	await _expect_step(2, func(): await _click(_center(t.coach._next)))
	_check(t.coach.frames.size() == 1, "the pattern diagram is outlined")
	await _expect_step(3, func(): await _click(_center(t.coach._next)))
	await _expect_step(4, func():
		await _click(t._cell_rect(Tutorial.UNIT_STEP).get_center())
		await _click(t._cell_rect(Tutorial.UNIT_STEP).get_center()))
	await _expect_step(5, func(): await _click(_center(t.coach._next)))
	await _expect_step(6, func():
		await _click(t._cell_rect(Tutorial.UNIT_STEP).get_center())
		await _click(t._cell_rect(Tutorial.TARGET).get_center())
		await _click(t._cell_rect(Tutorial.TARGET).get_center()))
	await _expect_step(7, func(): await _click(_center(t.coach._next)))
	await _expect_step(8, func():
		await _click_card("smite")
		_check(main.selected_hand == g.hands[0].find("smite"), "Smite selected after tapping it")
		await _click(_center(main.btn_discard)))
	# Back: return to the discard step and forward again without breaking anything.
	_check(t.can_go_back(), "Back is offered after a done step")
	await _click(_center(t.coach._back))
	_check(t.view == 8 and t.reviewing(), "Back shows the discard step again (showing %d)" % (t.view + 1))
	await _click(_center(t.coach._back))
	_check(t.view == 7, "Back again shows the step before it")
	var sel: Vector2i = main.selected_cell
	await _click(t._cell_rect(Tutorial.UNIT_STEP).get_center())
	_check(main.selected_cell == sel, "board taps are blocked while looking back")
	if OS.get_cmdline_user_args().size() > 0:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	await _click(_center(t.coach._next))
	await _click(_center(t.coach._next))
	_check(t.step == 9 and not t.reviewing(), "Next returns to the live step (step %d)" % t.step)
	await _expect_step(9, func():
		await _click(t._cell_rect(Tutorial.UNIT_STEP).get_center())
		await _click(t._cell_rect(Tutorial.TARGET).get_center())
		await _click(t._cell_rect(Tutorial.TARGET).get_center()))
	await _expect_step(10, func(): await _click(_center(main.btn_draw)))
	await _expect_step(11, func():
		await _click_card("imperator")
		# Move off the popped card so it drops back, then pick a square it does not cover.
		await _move(_center(main.status_label))
		await _frames(20)
		var card_rect: Rect2 = t._hand_button("imperator").get_global_rect()
		var cells: Array = g.playable_cells(0).filter(func(c): return not t._cell_rect(c).intersects(card_rect))
		_check(not cells.is_empty(), "Imperator has somewhere to go")
		if not cells.is_empty():
			await _click(t._cell_rect(cells[0]).get_center())
			await _click(t._cell_rect(cells[0]).get_center()))
	await _expect_step(12, func():
		var opts: Array = main.prompt_options.get_children()
		_check(not opts.is_empty(), "discard prompt has options")
		if not opts.is_empty():
			await _click(_center(opts[0])))
	await _expect_step(13, func(): await _click(_center(t.coach._next)))
	await _expect_step(14, func(): await _click(_center(t.coach._next)))
	_check(not t.scripted, "tutorial hands over to the AI at the end")
	print("all passed" if fails == 0 else "%d failed" % fails)
	quit()


func _expect_step(i: int, act: Callable) -> void:
	await _frames(4)
	if t.step != i:
		_check(false, "expected step %d, at step %d" % [i + 1, t.step + 1])
		return
	await act.call()
	await _frames(6)
	_check(t.step > i or not t.scripted, "step %d (%s...) moves on" % [i + 1, str(t._steps[i].text).left(40)])


## Moves onto the card at rest (it pops out), then taps the middle of the popped card, where it shows.
func _click_card(id: String) -> void:
	var b: Control = t._hand_button(id)
	_check(b != null, "%s is in the hand" % id)
	if b == null:
		return
	var rest := b.get_global_rect().get_center()
	await _move(rest)
	await _frames(20)
	var popped: Rect2 = b._shape_rect(1.0)
	await _click(b.get_global_transform() * popped.get_center())


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


## p is in canvas units; events arrive in window pixels, so undo the window's stretch.
func _move(p: Vector2) -> void:
	p = root.get_final_transform() * p
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	root.push_input(m)
	await _frames(2)


func _click(p: Vector2) -> void:
	await _move(p)
	p = root.get_final_transform() * p
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e)
		await _frames(2)
	await _frames(3)


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
