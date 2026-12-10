extends Node
## Runtime gameplay checks, run as a scene (autoloads, groups, signals all live).
##
## Run through tools/gate.sh (which isolates user:// via MM_USER_DIR). Direct:
##   godot --headless --path . res://tools/test_runtime.tscn [-- --test=<_test_name>]
## Each test in _tests() runs standalone (own setup, no reliance on an earlier test). A failure
## prints `FAIL: <test>: <message>` on stdout; the finish line is
## `Runtime gameplay tests: N failure(s)`; exit 0/1; an unknown --test name exits 2.

const GENERATED_LEVEL := preload("res://scenes/levels/level_generated.tscn")
const MATH_UI := preload("res://scenes/ui/math_problem.tscn")
const MAIN_MENU := preload("res://scenes/ui/main_menu.tscn")
const ADDITION := preload("res://data/math/addition.tres")
const EASY_MAZE := preload("res://data/maze/maze_easy.tres")
const MEDIUM_MAZE := preload("res://data/maze/maze_medium.tres")
const HARD_MAZE := preload("res://data/maze/maze_hard.tres")
const GEN_05 := preload("res://data/levels/gen_05.tres")

var _failures: Array[String] = []
var _current := ""

## Name -> Callable, in run order. Names must be unique across both harnesses.
func _tests() -> Dictionary:
    return {
        "_test_main_menu_instantiates": _test_main_menu_instantiates,
        "_test_audio_manager": _test_audio_manager,
        "_test_math_problem_input": _test_math_problem_input,
        "_test_key_loss_clamps": _test_key_loss_clamps,
        "_test_monster_config_gates": _test_monster_config_gates,
        "_test_monster_runtime_easy": func() -> void: await _test_monster_runtime(EASY_MAZE, "easy", "cat", false, 2.2),
        "_test_monster_runtime_medium": func() -> void: await _test_monster_runtime(MEDIUM_MAZE, "medium", "slime", false, 3.0),
        "_test_monster_runtime_hard": func() -> void: await _test_monster_runtime(HARD_MAZE, "hard", "shadow", true, 4.2),
        "_test_music": _test_music,
        "_test_dark_maze_config": _test_dark_maze_config,
        "_test_dark_maze_runtime": _test_dark_maze_runtime,
        "_test_lit_maze_after_dark": _test_lit_maze_after_dark,
        "_test_easy_maze_7x7_4keys": _test_easy_maze_7x7_4keys,
        "_test_princess_key_holders": _test_princess_key_holders,
    }

func _ready() -> void:
    await _run()

func _run() -> void:
    var tests := _tests()
    var only := _requested_test()
    if only != "" and not tests.has(only):
        print("no test named '%s' in tools/test_runtime.gd" % only)
        get_tree().quit(2)
        return
    for test_name in tests:
        if only != "" and test_name != only:
            continue
        _current = test_name
        await tests[test_name].call()
    _finish()

func _requested_test() -> String:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--test="):
            return arg.trim_prefix("--test=")
    return ""

func _check(condition: bool, message: String) -> void:
    if not condition:
        _failures.append(message)
        print("FAIL: %s: %s" % [_current, message])
        push_error("%s: %s" % [_current, message])

func _finish() -> void:
    print("Runtime gameplay tests: %d failure(s)" % _failures.size())
    get_tree().quit(0 if _failures.is_empty() else 1)

func _test_main_menu_instantiates() -> void:
    var main_menu := MAIN_MENU.instantiate()
    add_child(main_menu)
    _check(main_menu != null, "main menu should instantiate")
    main_menu.queue_free()

func _test_audio_manager() -> void:
    for sfx_name in ["correct", "wrong", "key", "door", "flashlight_on", "flashlight_off", "flashlight_dead", "monster_catch", "heartbeat", "growl"]:
        var stream := AudioManager.get_stream(sfx_name) as AudioStreamWAV
        _check(stream != null and stream.get_length() > 0.0, "audio manager should synthesise '%s'" % sfx_name)
        if stream:
            var peak := 0
            for i in range(0, stream.data.size(), 2):
                peak = maxi(peak, absi(stream.data.decode_s16(i)))
            _check(peak > 3000, "sfx '%s' should not be near-silent (peak %d)" % [sfx_name, peak])
    var growl := AudioManager.get_stream("growl") as AudioStreamWAV
    _check(growl != null and growl.loop_mode == AudioStreamWAV.LOOP_FORWARD, "growl should loop")
    AudioManager.play_sfx("correct")
    AudioManager.play_sfx("does_not_exist")
    _check(AudioManager.heartbeat_interval(1.0) < AudioManager.heartbeat_interval(0.0), "heartbeat should speed up with intensity")
    AudioManager.set_heartbeat(0.0)

func _test_math_problem_input() -> void:
    GameManager.math = ADDITION
    var ui := MATH_UI.instantiate()
    add_child(ui)
    await get_tree().process_frame

    ui.show_problem()
    ui.answer_input.text = "12abc/3-+=x"
    ui._on_answer_text_changed(ui.answer_input.text)
    _check(ui.answer_input.text == "12/3", "math input should keep only digits and slashes")

    var wrong_count := {"value": 0}
    ui.wrong_answer.connect(func() -> void: wrong_count["value"] += 1)
    ui.current_answer = 4
    ui.current_question_text = "What is 2 + 2?"
    ui.answer_input.text = "5"
    ui._check_answer()
    _check(wrong_count["value"] == 1, "wrong answer should emit wrong_answer once")
    _check(ui.question_label.text.find("What is 2 + 2?") >= 0, "wrong answer should show the original question again")

    var solved_count := {"value": 0}
    ui.solved.connect(func() -> void: solved_count["value"] += 1)
    ui.current_answer = 4
    ui.answer_input.text = "4/1"
    ui._check_answer()
    _check(solved_count["value"] == 1, "slash answer equivalent to whole number should solve")

    ui.queue_free()
    await get_tree().process_frame

func _test_key_loss_clamps() -> void:
    GameManager.reset_run(3)
    GameManager.collect_key()
    GameManager.collect_key()
    GameManager.lose_key()
    _check(GameManager.keys_collected == 1, "lose_key should remove one collected key")
    GameManager.lose_key()
    GameManager.lose_key()
    _check(GameManager.keys_collected == 0, "lose_key should clamp at zero")

func _test_monster_config_gates() -> void:
    _check(EASY_MAZE.allows_monster(), "easy maze should allow friendly cat monster")
    _check(MEDIUM_MAZE.allows_monster(), "medium maze should allow monster")
    _check(HARD_MAZE.allows_monster(), "hard maze should allow monster")
    _check(EASY_MAZE.monster_visual == &"cat", "easy monster should use the cat visual")
    _check(not EASY_MAZE.monster_sound_enabled, "easy monster should not play sound")
    _check(MEDIUM_MAZE.monster_visual == &"slime", "medium monster should keep slime visual")
    _check(not MEDIUM_MAZE.monster_sound_enabled, "medium monster should not play sound")
    _check(HARD_MAZE.monster_visual == &"shadow", "hard monster should use scary visual")
    _check(HARD_MAZE.monster_sound_enabled, "hard monster should play sound")
    _check(HARD_MAZE.monster_speed > MEDIUM_MAZE.monster_speed, "hard monster should be faster than medium")

func _test_music() -> void:
    for track in ["menu", "explore", "spooky", "dread", "victory"]:
        var stream := AudioManager.get_music(track) as AudioStreamWAV
        _check(stream != null, "music track '%s' should render" % track)
        if stream == null:
            continue
        _check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "music '%s' should loop" % track)
        _check(stream.loop_end == stream.data.size() / 2, "music '%s' should loop over the whole buffer" % track)
        _check(stream.get_length() > 5.0, "music '%s' should be a real tune, not a blip" % track)
        var peak := 0
        for i in range(0, stream.data.size(), 2):
            peak = maxi(peak, absi(stream.data.decode_s16(i)))
        _check(peak > 20000, "music '%s' should use its headroom (peak %d)" % [track, peak])
    _check(AudioManager.get_music("nope") == null, "unknown music track should return null")

    AudioManager.set_music_muted(false)
    AudioManager.play_music("explore")
    _check(AudioManager.current_music() == &"explore", "play_music should set the current track")
    _check(AudioManager.is_music_playing(), "play_music should start playback")
    var before := AudioManager.get_music("explore")
    AudioManager.play_music("explore")
    _check(AudioManager.get_music("explore") == before, "music streams should be cached, not re-rendered")

    AudioManager.set_music_muted(true)
    _check(not AudioManager.is_music_playing(), "muting should stop the music")
    AudioManager.set_music_muted(false)
    _check(AudioManager.is_music_playing(), "unmuting should resume the current track")
    AudioManager.stop_music()
    _check(AudioManager.current_music() == &"" and not AudioManager.is_music_playing(), "stop_music should clear the track")

    # Uncached track: the render is threaded, so playback starts a few frames later.
    AudioManager._music_cache.erase("victory")
    AudioManager.play_music("victory")
    var waited := 0
    while not AudioManager.is_music_playing() and waited < 600:
        waited += 1
        await get_tree().process_frame
    _check(AudioManager.is_music_playing(), "a track that needs rendering should start once the worker finishes")
    _check(AudioManager._music_cache.has("victory"), "a threaded render should land in the cache")
    AudioManager.stop_music()

    _check(InputMap.has_action("music_toggle"), "music toggle input action should exist")
    var mute_bound := false
    for ev in InputMap.action_get_events("music_toggle"):
        # M alone is reserved for the map overlay (milestone map-overlay).
        if ev is InputEventKey and ev.keycode == KEY_M and ev.ctrl_pressed:
            mute_bound = true
    _check(mute_bound, "music toggle should be bound to Ctrl+M")

    _check(EASY_MAZE.music_track == &"explore", "easy maze should play the bouncy theme")
    _check(MEDIUM_MAZE.music_track == &"spooky", "dark medium maze should play the spooky theme")
    _check(HARD_MAZE.music_track == &"dread", "dark hard maze should play the dread theme")

func _test_dark_maze_config() -> void:
    _check(HARD_MAZE.dark_maze, "hard maze should be dark")
    _check(not EASY_MAZE.dark_maze, "easy maze should stay lit")
    _check(MEDIUM_MAZE.dark_maze, "medium maze should be dark")
    _check(HARD_MAZE.flashlight_seconds > 0.0, "hard flashlight needs a positive charge")
    _check(InputMap.has_action("flashlight"), "flashlight input action should exist")
    var f_bound := false
    for ev in InputMap.action_get_events("flashlight"):
        if ev is InputEventKey and ev.keycode == KEY_F:
            f_bound = true
    _check(f_bound, "flashlight action should be bound to F")

func _spawn_level(maze_cfg: MazeConfig, level_data: LevelData = GEN_05) -> Node:
    GameManager.current_level = level_data
    GameManager.maze = maze_cfg
    GameManager.math = ADDITION
    GameManager.reset_run(1)
    var level := GENERATED_LEVEL.instantiate()
    add_child(level)
    await get_tree().process_frame
    await get_tree().process_frame
    await get_tree().process_frame
    return level

func _despawn_level(level: Node) -> void:
    remove_child(level)
    level.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

func _player() -> Node:
    var players := get_tree().get_nodes_in_group("player")
    return players[0] if players.size() == 1 else null

func _test_dark_maze_runtime() -> void:
    var level: Node = await _spawn_level(HARD_MAZE)
    var env: Environment = level.get_node("WorldEnvironment").environment
    _check(env.fog_enabled, "dark maze should enable fog")
    _check(not level.get_node("Sun").visible, "dark maze should hide the sun")

    var player: Node = _player()
    _check(player != null, "dark maze should spawn one player")
    if player:
        var light: SpotLight3D = player.get_node("Head/Camera3D/Flashlight")
        _check(player.flashlight_enabled, "dark maze should enable the flashlight")
        _check(player.flashlight_on and light.visible, "flashlight should start on")
        _check(player.flashlight_charge > HARD_MAZE.flashlight_seconds - 1.0, "flashlight should start (nearly) fully charged")
        _check(GameManager.flashlight_enabled and GameManager.flashlight_on, "GameManager should mirror flashlight state")

        player._press_flashlight()
        _check(not player.flashlight_on and not light.visible, "F should turn the flashlight off")
        player._press_flashlight()
        _check(player.flashlight_on and light.visible, "F should turn the flashlight back on")

        var before: float = player.flashlight_charge
        player._process(1.0)
        _check(player.flashlight_charge < before, "flashlight should drain while on")

        player.flashlight_charge = 0.5
        player._process(1.0)
        _check(not player.flashlight_on and not light.visible, "flashlight should switch off when drained")
        _check(is_zero_approx(GameManager.flashlight_charge_remaining), "GameManager should report a dead battery")

        var hud_label: Label = player.get_node("HUD/FlashlightLabel")
        _check(hud_label.text.find("dead") >= 0, "HUD should say the flashlight is dead")

        player._press_flashlight()
        var ui: Control = player._flashlight_ui
        _check(player.is_interacting, "dead flashlight + F should open a math problem")
        _check(ui != null and ui.visible, "recharge prompt should be visible")
        if ui:
            ui.current_answer = 7
            ui.answer_input.text = "3"
            ui._check_answer()
            _check(player.is_interacting and is_zero_approx(player.flashlight_charge), "wrong answer should not recharge")
            ui.answer_input.text = "7"
            ui._check_answer()
            _check(not player.is_interacting, "correct answer should release the player")
            _check(player.flashlight_on and light.visible, "correct answer should turn the flashlight on")
            _check(is_equal_approx(player.flashlight_charge, HARD_MAZE.flashlight_seconds), "correct answer should fully recharge")

    var keys := get_tree().get_nodes_in_group("key")
    var glowing := 0
    for key in keys:
        for child in key.get_children():
            if child is MeshInstance3D and child.material_override != null:
                glowing += 1
    _check(keys.size() > 0 and glowing == keys.size(), "dark maze keys should glow")

    await _despawn_level(level)

## Every level at Easy: 7 × 7-cell maze, 4 keys placed and required, door shut until the 4th key.
## Keys collected through the key's own solved path; the door is probed, never opened (win() changes scene).
func _test_easy_maze_7x7_4keys() -> void:
    const CELLS := 7
    const KEYS := 4
    _check(EASY_MAZE.maze_size + 3 == CELLS, "easy maze should be %d cells across" % CELLS)
    _check(EASY_MAZE.keys_required == KEYS, "easy maze should require %d keys" % KEYS)
    _check(is_zero_approx(EASY_MAZE.braid_factor), "easy maze should stay loop-free")
    var grid_span := (2 * CELLS + 1) * LevelBuilder.CELL
    for data: LevelData in GameManager.LEVELS:
        var tag := "easy %s" % data.id
        var level: Node = await _spawn_level(EASY_MAZE, data)
        var floor: CSGBox3D = level.get_node("Floor")
        _check(is_equal_approx(floor.size.x, grid_span) and is_equal_approx(floor.size.z, grid_span),
            "%s should build a %d × %d-cell maze (floor %.0f, got %s)" % [tag, CELLS, CELLS, grid_span, floor.size])
        var keys := get_tree().get_nodes_in_group("key")
        _check(keys.size() == KEYS, "%s should place %d keys, placed %d" % [tag, KEYS, keys.size()])
        _check(GameManager.keys_required == KEYS, "%s should require %d keys, requires %d" % [tag, KEYS, GameManager.keys_required])
        var door: Node = level.get_node("Door")
        var player: Node = _player()
        if player and keys.size() == KEYS:
            for i in KEYS:
                door._on_body_entered(player)
                _check(not door.is_open, "%s door should stay shut with %d of %d keys" % [tag, i, KEYS])
                _check(not GameManager.has_required_keys(), "%s should not have the required keys at %d" % [tag, i])
                keys[i]._on_solved()
            _check(GameManager.keys_collected == KEYS, "%s should count %d collected keys" % [tag, KEYS])
            _check(GameManager.has_required_keys(), "%s door should accept the 4th key" % tag)
        await _despawn_level(level)

## Easy keys are held by princesses (each in her own gown); Medium/Hard keep the orb; an
## unknown holder name falls back to the orb. Solving a princess hands over her key, and she
## stays standing, no longer a key and no longer interactive.
func _test_princess_key_holders() -> void:
    _check(MazeConfig.new().key_holder == &"orb", "a maze config without a key holder should default to the orb")
    _check(EASY_MAZE.key_holder == &"princess", "easy maze keys should be held by princesses")
    for pair in [[MEDIUM_MAZE, "medium"], [HARD_MAZE, "hard"]]:
        var orb_level: Node = await _spawn_level(pair[0])
        var orbs := get_tree().get_nodes_in_group("key")
        _check(orbs.size() > 0, "%s maze should place keys" % pair[1])
        for key in orbs:
            _check(_is_orb(key) and not key.has_node("Princess"), "%s keys should stay glowing orbs" % pair[1])
        await _despawn_level(orb_level)

    var unknown: MazeConfig = EASY_MAZE.duplicate()
    unknown.key_holder = &"dragon"
    _check(unknown.resolved_key_holder() == &"orb", "unknown key holder should fall back to the orb")
    var fallback_level: Node = await _spawn_level(unknown)
    for key in get_tree().get_nodes_in_group("key"):
        _check(_is_orb(key) and not key.has_node("Princess"), "unknown key holder keys should be orbs")
    await _despawn_level(fallback_level)

    var level: Node = await _spawn_level(EASY_MAZE)
    var keys := get_tree().get_nodes_in_group("key")
    _check(keys.size() == EASY_MAZE.keys_required, "easy maze should place %d keys, placed %d" % [EASY_MAZE.keys_required, keys.size()])
    var gowns := {}
    for key in keys:
        _check(key.has_node("Princess") and not _is_orb(key), "every easy key should be a princess, not an orb")
        var princess: Node = key.get_node_or_null("Princess")
        if princess:
            _check(princess.has_key(), "a princess should start out holding her key")
            gowns[princess.gown_color()] = true
    _check(gowns.size() == keys.size(), "each princess should wear a different gown (%d colours for %d)" % [gowns.size(), keys.size()])

    var player: Node = _player()
    if player and keys.size() > 0 and keys[0].has_node("Princess"):
        var key: Node = keys[0]
        var princess: Node = key.get_node("Princess")
        key._on_body_entered(player)
        _check(player.is_interacting, "touching a princess should freeze the player for the problem")
        key._on_solved()
        await get_tree().process_frame
        await get_tree().process_frame
        _check(GameManager.keys_collected == 1, "solving a princess's problem should add a key")
        _check(not player.is_interacting, "solving should release the player")
        _check(is_instance_valid(key) and key.is_inside_tree(), "the princess should stay standing after giving her key")
        if is_instance_valid(key):
            _check(not princess.has_key(), "the princess's held key should be gone")
            _check(not key.is_in_group("key"), "a princess who gave her key should no longer count as a key")
            _check(get_tree().get_nodes_in_group("key").size() == keys.size() - 1, "remaining key count should drop by one")
            _check(not key.monitoring, "a princess who gave her key should stop watching for the player")
            key._on_body_entered(player)
            _check(not player.is_interacting, "touching her again should not open another problem")
            _check(GameManager.keys_collected == 1, "touching her again should not add a key")
    await _despawn_level(level)

func _is_orb(key: Node) -> bool:
    for child in key.get_children():
        if child is MeshInstance3D:
            return true
    return false

## Standalone: spawns a dark level first, so the shared Environment has been through _apply_darkness.
func _test_lit_maze_after_dark() -> void:
    var dark: Node = await _spawn_level(HARD_MAZE)
    await _despawn_level(dark)
    var level: Node = await _spawn_level(EASY_MAZE)
    var env: Environment = level.get_node("WorldEnvironment").environment
    _check(not env.fog_enabled, "lit maze after a dark one should have no fog (shared Environment must not be mutated)")
    _check(level.get_node("Sun").visible, "lit maze should keep the sun")
    var player: Node = _player()
    if player:
        _check(not player.flashlight_enabled, "lit maze should disable the flashlight")
        _check(not player.get_node("Head/Camera3D/Flashlight").visible, "lit maze flashlight should be hidden")
        _check(player.get_node("HUD/FlashlightLabel").text == "", "lit maze HUD should hide the flashlight label")
    await _despawn_level(level)

func _test_monster_runtime(maze_cfg: MazeConfig, label: String, expected_visual: String, expect_sound: bool, expected_speed: float) -> void:
    var level: Node = await _spawn_level(maze_cfg)

    var monsters := get_tree().get_nodes_in_group("monster")
    _check(monsters.size() == 1, "%s maze should spawn exactly one monster" % label)
    if monsters.size() == 1:
        var monster: Node = monsters[0]
        _check(is_equal_approx(monster.speed, expected_speed), "%s monster speed should match config" % label)
        _check(monster.visual_name == expected_visual, "%s monster visual should match config" % label)
        var mounted: Node = monster.get_node("Visual")
        _check(mounted.get_child_count() == 1, "%s monster should mount exactly one visual" % label)
        _check(mounted.has_node(expected_visual.capitalize()), "%s monster should mount the %s scene" % [label, expected_visual])
        _check(monster.get_node("HardSound").playing == expect_sound, "%s monster sound state should match config" % label)
        if expect_sound:
            _check(monster.get_node("HardSound").stream == AudioManager.get_stream("growl"), "%s monster should play the growl loop" % label)
            _check(monster.heartbeat_intensity(1.0) > monster.heartbeat_intensity(20.0), "heartbeat should intensify as the monster nears")
            _check(is_zero_approx(monster.heartbeat_intensity(100.0)), "heartbeat should be silent when the monster is far")
        if expected_visual == "shadow":
            _check(monster.get_node("Visual/Shadow/LeftEye").position.z > 0.0, "hard monster eyes should be on the front")
            _check(monster.get_node("Visual/Shadow/RightEye").position.z > 0.0, "hard monster eyes should be on the front")
            var body: MeshInstance3D = monster.get_node("Visual/Shadow/Body")
            var material := body.material_override as StandardMaterial3D
            _check(material != null and material.albedo_color.a < 1.0, "hard monster shadow should be transparent")

    await _despawn_level(level)
