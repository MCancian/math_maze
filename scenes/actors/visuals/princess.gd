extends Node3D
## Princess key holder: gown, head, hair, gold crown, a small gold key held in
## front of her. Mounted by scenes/actors/key.gd, which sets gown_index before
## adding her and calls give_key() once her problem is solved. Idle: gentle
## sway and bob, phase-shifted per princess so they never move in step.

## One gown per princess in a maze, by key index (wraps past the end).
const GOWN_COLORS: Array[Color] = [
    Color(0.98, 0.45, 0.72, 1),  # pink
    Color(0.62, 0.48, 0.95, 1),  # lavender
    Color(0.35, 0.72, 0.98, 1),  # sky blue
    Color(0.35, 0.85, 0.6, 1),   # mint
    Color(1.0, 0.8, 0.25, 1),    # sunflower
    Color(1.0, 0.55, 0.4, 1),    # coral
]

var gown_index := 0

@onready var _body: Node3D = $Body
@onready var _held_key: Node3D = $Body/HeldKey
var _phase := 0.0

func _ready() -> void:
    var mat := ($Body/Gown as MeshInstance3D).material_override.duplicate() as StandardMaterial3D
    var color := gown_color()
    mat.albedo_color = color
    mat.emission = color.darkened(0.6)
    for part: MeshInstance3D in [$Body/Gown, $Body/Bodice, $Body/LeftSleeve, $Body/RightSleeve]:
        part.material_override = mat
    _phase = gown_index * 1.7

func gown_color() -> Color:
    return GOWN_COLORS[posmod(gown_index, GOWN_COLORS.size())]

func has_key() -> bool:
    return _held_key.visible

func give_key() -> void:
    _held_key.visible = false

func _process(_delta: float) -> void:
    var t := Time.get_ticks_msec() / 1000.0 + _phase
    _body.rotation.z = sin(t * 1.2) * 0.05
    _body.position.y = absf(sin(t * 1.6)) * 0.03
