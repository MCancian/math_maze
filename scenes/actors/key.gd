extends Area3D
## A key earned by solving a math problem. What holds it comes from
## MazeConfig.key_holder: the glowing orb (vanishes when solved) or a princess
## (hands over the key she holds, then stays standing, no longer a key).

const PRINCESS := preload("res://scenes/actors/visuals/princess.tscn")
## Key actor floats at LevelBuilder's y = 1.0; a princess stands on the floor.
const PRINCESS_FLOOR_Y := -1.0

var ui_scene = preload("res://scenes/ui/math_problem.tscn")
var ui_instance: Control
var time_passed := 0.0
var base_y := 0.0
var _princess: Node3D
var _given := false

func _ready() -> void:
    # Keys already in the group = this key's index, so each princess gets her own gown.
    var index := get_tree().get_nodes_in_group("key").size()
    add_to_group("key")
    body_entered.connect(_on_body_entered)
    ui_instance = ui_scene.instantiate()
    get_tree().root.call_deferred("add_child", ui_instance)
    ui_instance.solved.connect(_on_solved)
    base_y = position.y
    var holder: StringName = GameManager.maze.resolved_key_holder() if GameManager.maze else MazeConfig.DEFAULT_KEY_HOLDER
    if holder == &"princess":
        _become_princess(index)
    elif GameManager.maze and GameManager.maze.dark_maze:
        _glow()

## Swap the orb mesh for a princess standing on the floor.
func _become_princess(index: int) -> void:
    for child in get_children():
        if child is MeshInstance3D:
            remove_child(child)
            child.queue_free()
    _princess = PRINCESS.instantiate()
    _princess.gown_index = index
    _princess.position.y = PRINCESS_FLOOR_Y
    add_child(_princess)

func _glow() -> void:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.4, 0.7, 1.0, 1.0)
    mat.emission_enabled = true
    mat.emission = Color(0.3, 0.6, 1.0, 1.0)
    mat.emission_energy_multiplier = 2.5
    for child in get_children():
        if child is MeshInstance3D:
            child.material_override = mat

func _process(delta: float) -> void:
    if _princess:
        return  # she animates herself and stays on the floor
    time_passed += delta
    position.y = base_y + sin(time_passed * 3.0) * 0.2
    var mesh = get_node_or_null("MeshInstance3D")
    if mesh:
        mesh.rotate_y(delta)

func _on_body_entered(body: Node3D) -> void:
    if _given:
        return
    if body.is_in_group("player"):
        body.set_interacting(true)
        ui_instance.show_problem()
        set_deferred("monitoring", false)

func _on_solved() -> void:
    var player = get_tree().get_nodes_in_group("player")
    if player.size() > 0:
        player[0].set_interacting(false)
    GameManager.collect_key()
    AudioManager.play_sfx("key")
    ui_instance.queue_free()
    if _princess == null:
        queue_free()
        return
    _given = true
    _princess.give_key()
    remove_from_group("key")
    set_deferred("monitoring", false)
