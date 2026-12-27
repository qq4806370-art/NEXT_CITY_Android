extends Node3D

const BLOCK := 42.0
const ROAD := 12.0
const RADIUS := 5
const MAX_SPEED := 24.0

var car: Node3D
var speed := 0.0
var throttle := 0.0
var steer := 0.0
var speed_label: Label

func _ready() -> void:
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.2
    add_child(sun)

    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.62, 0.72, 0.82)
    env.ambient_light_energy = 0.7
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world.environment = env
    add_child(world)

    _build_city()
    _build_car()
    _build_ui()

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    item.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = 0.78
    item.material_override = mat
    item.position = pos
    parent.add_child(item)
    return item

func _build_city() -> void:
    _box(self, Vector3(0, -0.6, 0), Vector3(520, 1, 520), Color(0.16, 0.19, 0.20))
    _box(self, Vector3(0, -0.3, -245), Vector3(520, 0.2, 82), Color(0.04, 0.22, 0.34))
    _box(self, Vector3(0, 0, -245), Vector3(110, 1, 42), Color(0.22, 0.28, 0.25))
    _box(self, Vector3(0, 1, -190), Vector3(18, 1.4, 95), Color(0.34, 0.36, 0.38))

    for gx in range(-RADIUS, RADIUS + 1):
        var x := float(gx) * BLOCK
        _box(self, Vector3(x, 0.03, 0), Vector3(ROAD, 0.12, 460), Color(0.07, 0.08, 0.09))
    for gz in range(-RADIUS, RADIUS + 1):
        var z := float(gz) * BLOCK
        _box(self, Vector3(0, 0.035, z), Vector3(460, 0.12, ROAD), Color(0.07, 0.08, 0.09))

    var rng := RandomNumberGenerator.new()
    rng.seed = 20261227
    for gx in range(-RADIUS, RADIUS):
        for gz in range(-RADIUS, RADIUS):
            if abs(gx) <= 1 and abs(gz) <= 1:
                continue
            var cx := (float(gx) + 0.5) * BLOCK
            var cz := (float(gz) + 0.5) * BLOCK
            for i in range(rng.randi_range(1, 3)):
                var w := rng.randf_range(9.0, 16.0)
                var d := rng.randf_range(9.0, 16.0)
                var h := rng.randf_range(18.0, 100.0)
                var ox := rng.randf_range(-8.0, 8.0)
                var oz := rng.randf_range(-8.0, 8.0)
                var c := rng.randf_range(0.22, 0.46)
                _box(self, Vector3(cx + ox, h / 2.0, cz + oz), Vector3(w, h, d), Color(c, c + 0.04, c + 0.08))

func _build_car() -> void:
    car = Node3D.new()
    car.position = Vector3(0, 1, 0)
    add_child(car)
    _box(car, Vector3(0, 0.55, 0), Vector3(2.2, 0.8, 4.2), Color(0.72, 0.12, 0.08))
    _box(car, Vector3(0, 1.2, -0.25), Vector3(1.65, 0.7, 1.9), Color(0.12, 0.2, 0.25))
    var camera := Camera3D.new()
    camera.position = Vector3(0, 7, 13)
    camera.rotation_degrees = Vector3(-18, 0, 0)
    camera.current = true
    car.add_child(camera)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18, 18)
    panel.custom_minimum_size = Vector2(260, 58)
    layer.add_child(panel)
    speed_label = Label.new()
    speed_label.text = "NEXT CITY  |  0 km/h"
    speed_label.add_theme_font_size_override("font_size", 22)
    panel.add_child(speed_label)

    _button(layer, "◀", Vector2(24, -100), "left")
    _button(layer, "▶", Vector2(112, -100), "right")
    _button(layer, "▲", Vector2(-112, -100), "gas")
    _button(layer, "▼", Vector2(-24, -100), "brake")

func _button(layer: CanvasLayer, caption: String, offset: Vector2, action: String) -> void:
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = Vector2(76, 76)
    b.anchor_left = 0.0 if offset.x >= 0 else 1.0
    b.anchor_right = b.anchor_left
    b.anchor_top = 1.0
    b.anchor_bottom = 1.0
    b.position = offset
    layer.add_child(b)
    b.button_down.connect(func(): _press(action, true))
    b.button_up.connect(func(): _press(action, false))

func _press(action: String, down: bool) -> void:
    match action:
        "left":
            steer = -1.0 if down else 0.0
        "right":
            steer = 1.0 if down else 0.0
        "gas":
            throttle = 1.0 if down else 0.0
        "brake":
            if down:
                speed = 0.0

func _process(delta: float) -> void:
    speed = move_toward(speed, throttle * MAX_SPEED, 16.0 * delta)
    car.rotate_y(-steer * 1.7 * delta * clamp(abs(speed) / MAX_SPEED, 0.2, 1.0))
    car.translate(Vector3(0, 0, -speed * delta))
    speed_label.text = "NEXT CITY  |  %d km/h" % int(abs(speed) * 3.6)
