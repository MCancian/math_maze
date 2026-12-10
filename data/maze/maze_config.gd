extends Resource
class_name MazeConfig
## Controls ONLY the maze (independent of math difficulty).
## Authored as .tres in data/maze/. Read by LevelBuilder + level_generated via GameManager.maze.

@export var display_name: String = "Easy"
## Cells per side fed to MazeGen (grid becomes 2*(size+3)+1 walls).
@export var maze_size: int = 1
## 0.0 = perfect maze (single solution, many dead-ends).
## Higher = more dead-ends opened into loops → multiple routes.
@export_range(0.0, 1.0) var braid_factor: float = 0.0
## Keys to collect before the door opens.
@export var keys_required: int = 1

## Default monster gate for open/hard mazes. LevelData can override this.
@export var monster_enabled: bool = false
@export_range(0.0, 1.0) var monster_braid_threshold: float = 0.5
## Player SPEED is 5.0; monster stays slower so escape remains possible.
@export var monster_speed: float = 3.4
@export var monster_cooldown_seconds: float = 120.0
## Presentation knobs. `monster_visual` names a scene in
## scenes/actors/visuals/<name>.tscn — "slime", "bee", "cat", "shadow".
const DEFAULT_VISUAL := &"slime"
@export var monster_visual: StringName = DEFAULT_VISUAL
## What holds each key: "orb" (glowing orb, vanishes when solved) or "princess" (hands over
## the key she holds, then stays standing). Unknown name warns and falls back to the orb.
const DEFAULT_KEY_HOLDER := &"orb"
const KEY_HOLDERS: Array[StringName] = [&"orb", &"princess"]
@export var key_holder: StringName = DEFAULT_KEY_HOLDER
@export var monster_sound_enabled: bool = false
## Looping tune from AudioManager while this maze is being played.
@export var music_track: StringName = &"explore"

## Darkness: sun off, black fog, player carries a flashlight (F key).
## Flashlight drains while on; a dead battery needs a solved math problem to recharge.
@export var dark_maze: bool = false
## Seconds of light per full charge.
@export var flashlight_seconds: float = 30.0

## key_holder, or the orb (with a warning) when the name is unknown.
func resolved_key_holder() -> StringName:
    if key_holder in KEY_HOLDERS:
        return key_holder
    push_warning("Key holder '%s' unknown; using '%s'." % [key_holder, DEFAULT_KEY_HOLDER])
    return DEFAULT_KEY_HOLDER

func allows_monster() -> bool:
    return monster_enabled and braid_factor >= monster_braid_threshold
