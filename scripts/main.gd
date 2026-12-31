extends Node3D

const BLOCK := 42.0
const ROAD := 12.0
var radius := 5
var building_variants := 1
var traffic_count := 3
var pedestrian_count := 5
var quality_profile := "standard"
const MAX_SPEED := 34.0
const MAX_REVERSE := 9.0

var car: Node3D
var vehicle_camera: Camera3D
var player_character: Node3D
var player_camera: Camera3D
var player_limbs: Array[Node3D] = []
var driving_mode := true
var mode_button: Button
var speed := 0.0
var throttle := 0.0
var steer := 0.0
var braking := false
var speed_label: Label
var status_label: Label
var traffic: Array[Dictionary] = []
var elapsed := 0.0
var left_down := false
var right_down := false
var pedestrians: Array[Dictionary] = []
var checkpoint_index := 0
var objective_label: Label
var checkpoints := [Vector3(0, 0, -258), Vector3(84, 0, -84), Vector3(0, 0, 168), Vector3(-84, 0, 84)]
var beacon_nodes: Array[MeshInstance3D] = []
var traffic_lights: Array[MeshInstance3D] = []
var collision_cooldown := 0.0
var signal_is_red := true
var content_panel: PanelContainer
var content_status_label: Label
var coastal_assets_loaded := false
var waterfront_assets_loaded := false
var downtown_assets_loaded := false
var sun_light: DirectionalLight3D
var vehicle_headlights: Array[SpotLight3D] = []
var world_environment: WorldEnvironment
var day_cycle := 0.0
var mission_elapsed := 0.0
var completed_routes := 0
var credits := 0
var mission_best_time := 0.0

var fuel_level := 100.0
var vehicle_condition := 100.0
var service_button: Button
var service_hint: Label
var service_stations: Array[Vector3] = []
var economy_label: Label
var autosave_timer := 0.0
var last_checkpoint_distance := 0.0
var turn_signal_mode := 0
var turn_signal_lamps: Array[MeshInstance3D] = []
var brake_lamps: Array[MeshInstance3D] = []
var fps_label: Label
var fps_refresh_timer := 0.0
var _material_cache: Dictionary = {}
var _box_mesh_cache: Dictionary = {}

func _build_service_stations() -> void:
    service_stations = [Vector3(-84.0, 0.0, 0.0), Vector3(84.0, 0.0, 84.0), Vector3(126.0, 0.0, -168.0)]
    for i in range(service_stations.size()):
        var station := Node3D.new()
        station.name = "CityServiceHub_%02d" % (i + 1)
        station.position = service_stations[i]
        add_child(station)
        _box(station, Vector3(0, 0.16, 0), Vector3(27.0, 0.32, 19.0), Color(0.24, 0.27, 0.28), 0.82)
        _box(station, Vector3(0, 5.1, -4.0), Vector3(22.0, 0.42, 10.0), Color(0.08, 0.20, 0.27), 0.28)
        for x in [-9.0, 9.0]:
            _box(station, Vector3(x, 2.55, -4.0), Vector3(0.32, 5.1, 0.32), Color(0.60, 0.66, 0.68), 0.32)
        for x in [-7.0, 0.0, 7.0]:
            var pump := Node3D.new()
            pump.position = Vector3(x, 0.0, 3.0)
            station.add_child(pump)
            _box(pump, Vector3(0, 0.92, 0), Vector3(1.15, 1.84, 0.82), Color(0.82, 0.84, 0.82), 0.3)
            _box(pump, Vector3(0, 1.25, 0.43), Vector3(0.78, 0.48, 0.05), Color(0.025, 0.12, 0.17), 0.18)
            _emissive_box(pump, Vector3(0, 1.65, 0.44), Vector3(0.46, 0.08, 0.05), Color(0.18, 0.82, 1.0))
            _cylinder_part(pump, Vector3(0.63, 0.82, -0.1), 0.055, 1.2, Color(0.08, 0.10, 0.11))
        _box(station, Vector3(0, 3.0, -10.0), Vector3(8.0, 5.8, 0.5), Color(0.12, 0.16, 0.19), 0.35)
        _emissive_box(station, Vector3(0, 5.5, -9.68), Vector3(6.8, 0.16, 0.08), Color(0.16, 0.72, 1.0))
        _box(station, Vector3(0, 0.72, -7.0), Vector3(13.0, 1.4, 5.0), Color(0.20, 0.28, 0.31), 0.48)

func _use_service_station() -> void:
    if not driving_mode:
        status_label.text = "请先驾驶车辆使用加油 / 维修服务"
        return
    var nearest := 999999.0
    for station_position in service_stations:
        nearest = minf(nearest, Vector2(car.position.x - station_position.x, car.position.z - station_position.z).length())
    if nearest > 19.0:
        status_label.text = "驶入服务站范围内再进行补给"
        return
    var fuel_cost := int(ceil((100.0 - fuel_level) * 2.0))
    var repair_cost := int(ceil((100.0 - vehicle_condition) * 3.0))
    var total_cost := fuel_cost + repair_cost
    if credits < total_cost:
        status_label.text = "余额不足  •  需要 %d CR" % total_cost
        return
    credits -= total_cost
    fuel_level = 100.0
    vehicle_condition = 100.0
    speed = 0.0
    _save_progress()
    status_label.text = "补给完成  •  -%d CR" % total_cost

func _update_service_ui() -> void:
    if service_hint == null:
        return
    var position_now: Vector3 = car.position if driving_mode else player_character.position
    var nearest := 999999.0
    for station_position in service_stations:
        nearest = minf(nearest, Vector2(position_now.x - station_position.x, position_now.z - station_position.z).length())
    var in_range := nearest <= 19.0
    service_hint.text = "FUEL %d%%  •  VEHICLE %d%%  •  %s" % [int(fuel_level), int(vehicle_condition), "SERVICE NEARBY" if in_range else "FIND A SERVICE HUB"]
    if service_button != null:
        service_button.disabled = not in_range or not driving_mode
        service_button.text = "加油 / 维修  ·  %d CR" % (int(ceil((100.0 - fuel_level) * 2.0)) + int(ceil((100.0 - vehicle_condition) * 3.0)))

var loading_layer: CanvasLayer
var loading_label: Label
var loading_bar: ProgressBar

func _show_loading_screen() -> void:
    loading_layer = CanvasLayer.new()
    loading_layer.layer = 100
    add_child(loading_layer)
    var backdrop := ColorRect.new()
    backdrop.color = Color(0.012, 0.025, 0.043, 1.0)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    loading_layer.add_child(backdrop)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.add_child(center)
    var panel := VBoxContainer.new()
    panel.custom_minimum_size = Vector2(280, 90)
    panel.add_theme_constant_override("separation", 14)
    center.add_child(panel)
    loading_label = Label.new()
    loading_label.text = "NEXT CITY  ·  正在创建城市…"
    loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    loading_label.add_theme_font_size_override("font_size", 18)
    loading_label.add_theme_color_override("font_color", Color(0.58, 0.86, 1.0))
    panel.add_child(loading_label)
    loading_bar = ProgressBar.new()
    loading_bar.min_value = 0
    loading_bar.max_value = 100
    loading_bar.value = 0
    loading_bar.custom_minimum_size.y = 12
    panel.add_child(loading_bar)

func _loading_step(caption: String, percent: float) -> void:
    if loading_label != null:
        loading_label.text = "NEXT CITY  ·  " + caption
    if loading_bar != null:
        loading_bar.value = percent
    await get_tree().process_frame
    await get_tree().process_frame

func _ready() -> void:
    _show_loading_screen()
    await _loading_step("读取驾驶档案…", 3)
    _load_quality_profile()
    _load_progress()
    await _loading_step("初始化天空与光照…", 8)
    _setup_world()
    await _loading_step("生成城市道路与建筑…", 18)
    await _build_city()
    await _loading_step("生成海岸线与滨水区…", 32)
    _build_waterfront()
    await _loading_step("建造海湾观景塔…", 36)
    _build_signature_landmark()
    await _loading_step("布置游艇码头…", 40)
    _build_marina_fleet()
    await _loading_step("建造客运码头…", 48)
    _build_ferry_terminal()
    await _loading_step("建造城市轨道交通…", 56)
    _build_metro_corridor()
    await _loading_step("建造集装箱港区…", 64)
    _build_container_terminal()
    await _loading_step("布置远洋货轮…", 70)
    _build_harbor_cargo_ship()
    await _loading_step("完善城市天际线…", 75)
    _build_rooftop_helipad()
    _build_city_props()
    await _loading_step("布置服务设施与路线…", 82)
    _build_service_stations()
    _build_checkpoints()
    _build_traffic_lights()
    await _loading_step("准备驾驶车辆与人物…", 89)
    _build_car()
    _build_player_character()
    await _loading_step("启动城市交通…", 94)
    _build_traffic()
    _build_pedestrians()
    _build_ui()
    await _loading_step("载入已安装的扩展资源…", 98)
    if ContentPacks.is_pack_installed("coastal_core"):
        _load_coastal_core_assets()
    if ContentPacks.is_pack_installed("waterfront_islands"):
        _load_waterfront_assets()
    if ContentPacks.is_pack_installed("downtown_landmarks"):
        _load_downtown_assets()
    await _loading_step("准备完成", 100)
    if loading_layer != null:
        loading_layer.queue_free()
        loading_layer = null

func _load_downtown_assets() -> void:
    if downtown_assets_loaded:
        return
    var specs := [
        {"file": "downtown_skyline_cluster.glb", "position": Vector3(-280, 0, -180)},
        {"file": "central_rail_station.glb", "position": Vector3(-180, 0, -180)},
        {"file": "waterfront_shopping_mall.glb", "position": Vector3(-280, 0, -280)},
        {"file": "city_stadium.glb", "position": Vector3(-180, 0, -300)}
    ]
    var loaded_count := 0
    for spec in specs:
        var asset_path := "user://content_packs/downtown_landmarks/" + str(spec["file"])
        if not FileAccess.file_exists(asset_path):
            continue
        var document := GLTFDocument.new()
        var state := GLTFState.new()
        var parse_error := document.append_from_file(ProjectSettings.globalize_path(asset_path), state)
        if parse_error != OK:
            push_warning("NEXT CITY could not import downtown asset: %s" % spec["file"])
            continue
        var instance := document.generate_scene(state)
        if instance == null:
            continue
        instance.name = str(spec["file"]).get_basename()
        instance.position = spec["position"]
        add_child(instance)
        loaded_count += 1
    downtown_assets_loaded = loaded_count == specs.size()
    if content_status_label != null:
        content_status_label.text = "市中心地标资源已加载：%d / %d 个模型" % [loaded_count, specs.size()]
    print("NEXT CITY downtown runtime assets loaded: %d/%d" % [loaded_count, specs.size()])

func _load_waterfront_assets() -> void:
    if waterfront_assets_loaded:
        return
    var specs := [
        {"file": "artificial_island_district.glb", "position": Vector3(360, 0, -240), "scale": Vector3.ONE},
        {"file": "cross_bay_bridge_module.glb", "position": Vector3(360, 0, -80), "scale": Vector3.ONE},
        {"file": "ferry_terminal.glb", "position": Vector3(430, 0, -240), "scale": Vector3.ONE},
        {"file": "container_cargo_ship.glb", "position": Vector3(470, 0, -110), "scale": Vector3.ONE}
    ]
    var loaded_count := 0
    for spec in specs:
        var asset_path := "user://content_packs/waterfront_islands/" + str(spec["file"])
        if not FileAccess.file_exists(asset_path):
            continue
        var document := GLTFDocument.new()
        var state := GLTFState.new()
        var parse_error := document.append_from_file(ProjectSettings.globalize_path(asset_path), state)
        if parse_error != OK:
            push_warning("NEXT CITY could not import waterfront asset: %s" % spec["file"])
            continue
        var instance := document.generate_scene(state)
        if instance == null:
            continue
        instance.name = str(spec["file"]).get_basename()
        instance.position = spec["position"]
        instance.scale = spec["scale"]
        add_child(instance)
        loaded_count += 1
    waterfront_assets_loaded = loaded_count == specs.size()
    if content_status_label != null:
        content_status_label.text = "海湾人工岛资源已加载：%d / %d 个模型" % [loaded_count, specs.size()]
    print("NEXT CITY waterfront runtime assets loaded: %d/%d" % [loaded_count, specs.size()])

func _load_coastal_core_assets() -> void:
    if coastal_assets_loaded:
        return
    var specs := [
        {"file": "coastal_residential_tower.glb", "position": Vector3(126, 0, -126), "scale": Vector3.ONE},
        {"file": "coastal_street_lamp.glb", "position": Vector3(105, 0, -94), "scale": Vector3.ONE},
        {"file": "coastal_bus_shelter.glb", "position": Vector3(84, 0, -108), "scale": Vector3.ONE},
        {"file": "coastal_traffic_signal.glb", "position": Vector3(84, 0, -126), "scale": Vector3.ONE},
        {"file": "coastal_street_furniture.glb", "position": Vector3(98, 0, -112), "scale": Vector3.ONE}
    ]
    var loaded_count := 0
    for spec in specs:
        var asset_path := "user://content_packs/coastal_core/" + str(spec["file"])
        if not FileAccess.file_exists(asset_path):
            continue
        var document := GLTFDocument.new()
        var state := GLTFState.new()
        var parse_error := document.append_from_file(ProjectSettings.globalize_path(asset_path), state)
        if parse_error != OK:
            push_warning("NEXT CITY could not import content asset: %s" % spec["file"])
            continue
        var instance := document.generate_scene(state)
        if instance == null:
            continue
        instance.name = str(spec["file"]).get_basename()
        instance.position = spec["position"]
        instance.scale = spec["scale"]
        add_child(instance)
        loaded_count += 1
    coastal_assets_loaded = loaded_count == specs.size()
    if content_status_label != null:
        content_status_label.text = "海岸城区资源已加载：%d / %d 个模型" % [loaded_count, specs.size()]
    print("NEXT CITY coastal core runtime assets loaded: %d/%d" % [loaded_count, specs.size()])

func _load_quality_profile() -> void:
    var config := ConfigFile.new()
    if config.load("user://settings.cfg") == OK:
        quality_profile = str(config.get_value("graphics", "download_profile", "high"))

    # Snapdragon 662 / Adreno 610 mobile preset.
    # Keep the Windows high-quality profile independent from Android.
    if OS.has_feature("android"):
        Engine.max_fps = 30
        Engine.physics_ticks_per_second = 30
        quality_profile = "standard"
        radius = 3
        building_variants = 1
        traffic_count = 2
        pedestrian_count = 3
    elif quality_profile == "high":
        Engine.max_fps = 240
        Engine.physics_ticks_per_second = 120
        radius = 5
        building_variants = 2
        traffic_count = 6
        pedestrian_count = 10
    else:
        Engine.max_fps = 240
        Engine.physics_ticks_per_second = 120
        quality_profile = "standard"
        radius = 4
        building_variants = 2
        traffic_count = 3
        pedestrian_count = 5

func _load_progress() -> void:
    var config := ConfigFile.new()
    if config.load("user://progress.cfg") == OK:
        completed_routes = int(config.get_value("career", "completed_routes", 0))
        credits = int(config.get_value("career", "credits", 0))
        mission_best_time = float(config.get_value("career", "best_time", 0.0))
        fuel_level = clampf(float(config.get_value("vehicle", "fuel", 100.0)), 0.0, 100.0)
        vehicle_condition = clampf(float(config.get_value("vehicle", "condition", 100.0)), 0.0, 100.0)

func _save_progress() -> void:
    var config := ConfigFile.new()
    config.set_value("career", "completed_routes", completed_routes)
    config.set_value("career", "credits", credits)
    config.set_value("career", "best_time", mission_best_time)
    config.set_value("vehicle", "fuel", fuel_level)
    config.set_value("vehicle", "condition", vehicle_condition)
    config.save("user://progress.cfg")

func _setup_world() -> void:
    sun_light = DirectionalLight3D.new()
    sun_light.rotation_degrees = Vector3(-48, -28, 0)
    sun_light.light_energy = 1.25
    sun_light.shadow_enabled = quality_profile == "high" and not OS.has_feature("android")
    sun_light.directional_shadow_max_distance = 180.0 if quality_profile == "high" else 65.0
    sun_light.shadow_bias = 0.035
    sun_light.shadow_normal_bias = 1.2
    sun_light.shadow_blur = 2.0 if quality_profile == "high" else 0.0
    add_child(sun_light)

    # Higher-quality desktop profile: smoother geometry edges and richer lighting.
    # Android keeps the lightweight profile unless the user explicitly selects High.
    var viewport := get_viewport()
    viewport.msaa_3d = Viewport.MSAA_4X if quality_profile == "high" and not OS.has_feature("android") else Viewport.MSAA_DISABLED
    viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality_profile == "high" and not OS.has_feature("android") else Viewport.SCREEN_SPACE_AA_DISABLED
    # Preserve native-resolution 3D on Android; prioritize image clarity.
    # Improve edge quality with FXAA while keeping the Windows high profile independent.
    viewport.scaling_3d_scale = 1.0
    if OS.has_feature("android"):
        viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA

    world_environment = WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.12, 0.30, 0.52)
    sky_material.sky_horizon_color = Color(0.68, 0.78, 0.86)
    sky_material.ground_bottom_color = Color(0.07, 0.09, 0.12)
    sky_material.ground_horizon_color = Color(0.42, 0.48, 0.52)
    sky_material.sun_angle_max = 18.0
    sky.sky_material = sky_material
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.72
    env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.05
    env.fog_enabled = quality_profile == "high" and not OS.has_feature("android")
    env.fog_light_color = Color(0.60, 0.72, 0.82)
    env.fog_density = 0.00135 if quality_profile == "high" else 0.0018
    env.glow_enabled = quality_profile == "high" and not OS.has_feature("android")
    env.glow_intensity = 0.65 if quality_profile == "high" else 0.0
    env.glow_strength = 0.8
    env.glow_bloom = 0.08
    env.glow_hdr_threshold = 1.15
    env.adjustment_enabled = quality_profile == "high" and not OS.has_feature("android")
    env.adjustment_contrast = 1.08
    env.adjustment_saturation = 1.12
    world_environment.environment = env
    add_child(world_environment)
    _update_day_night(0.0)

func _build_vehicle_headlights() -> void:
    # Two forward-facing beams follow the player vehicle and fade in naturally
    # as the day/night cycle darkens. Shadows stay disabled for mobile cost.
    for x in [-0.68, 0.68]:
        var lamp := SpotLight3D.new()
        lamp.position = Vector3(x, 0.82, -2.05)
        lamp.rotation_degrees = Vector3(-3.0, 0.0, 0.0)
        lamp.spot_range = 52.0
        lamp.spot_angle = 31.0
        lamp.spot_attenuation = 1.35
        lamp.light_energy = 0.0
        lamp.light_color = Color(0.82, 0.91, 1.0)
        lamp.shadow_enabled = false
        car.add_child(lamp)
        vehicle_headlights.append(lamp)

func _update_vehicle_signals() -> void:
    var blink_on := fposmod(elapsed, 0.9) < 0.45
    for i in range(turn_signal_lamps.size()):
        var side_active := (turn_signal_mode == -1 and i < 2) or (turn_signal_mode == 1 and i >= 2)
        var material := turn_signal_lamps[i].material_override as StandardMaterial3D
        material.emission_energy_multiplier = 2.8 if side_active and blink_on else 0.04
    for lamp in brake_lamps:
        var material := lamp.material_override as StandardMaterial3D
        material.emission_energy_multiplier = 2.4 if braking or Input.is_key_pressed(KEY_S) or speed < -0.5 else 0.35

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_Z:
            turn_signal_mode = -1 if turn_signal_mode != -1 else 0
        elif event.keycode == KEY_C:
            turn_signal_mode = 1 if turn_signal_mode != 1 else 0
        elif event.keycode == KEY_X:
            turn_signal_mode = 0

func _update_vehicle_headlights() -> void:
    var angle := day_cycle * TAU - PI * 0.5
    var daylight := clampf(sin(angle) * 0.5 + 0.5, 0.06, 1.0)
    var night_factor := 1.0 - smoothstep(0.18, 0.58, daylight)
    var beam_energy := night_factor * (3.2 if quality_profile == "high" else 2.1)
    for lamp in vehicle_headlights:
        lamp.light_energy = beam_energy


func _update_day_night(delta: float) -> void:
    day_cycle = fposmod(day_cycle + delta / 180.0, 1.0)
    var angle := day_cycle * TAU - PI * 0.5
    var daylight := clampf(sin(angle) * 0.5 + 0.5, 0.06, 1.0)
    sun_light.rotation_degrees = Vector3(-90.0 * daylight - 8.0, -28.0, 0.0)
    sun_light.light_energy = lerpf(0.12, 1.35, daylight)
    if quality_profile == "high":
        sun_light.light_energy *= 1.08
    var env := world_environment.environment
    env.ambient_light_energy = lerpf(0.22, 0.82, daylight)
    env.fog_light_color = Color(0.075, 0.11, 0.19).lerp(Color(0.62, 0.74, 0.84), daylight)
    env.background_energy_multiplier = lerpf(0.35, 1.0, daylight)

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, roughness := 0.78) -> MeshInstance3D:
    var mesh_key := "%.3f|%.3f|%.3f" % [size.x, size.y, size.z]
    var mesh: BoxMesh
    if _box_mesh_cache.has(mesh_key):
        mesh = _box_mesh_cache[mesh_key]
    else:
        mesh = BoxMesh.new()
        mesh.size = size
        _box_mesh_cache[mesh_key] = mesh

    var texture_path := ""
    if size.x > 100.0 and size.z > 40.0 and color.b > color.r * 2.0 and color.g > color.r * 2.0:
        texture_path = "res://assets/generated/ai_water_surface.svg"
    elif roughness >= 0.7 and (size.x > 100.0 or size.z > 100.0) and color.r < 0.2:
        texture_path = "res://assets/generated/ai_asphalt.svg"
    elif roughness <= 0.4 and size.y > 10.0:
        texture_path = "res://assets/generated/ai_glass_facade.svg"
    elif roughness >= 0.55 and size.y <= 2.2 and size.x > 8.0 and size.z > 8.0:
        texture_path = "res://assets/generated/ai_granite_paving.svg"
    elif roughness <= 0.25 and size.y <= 2.2:
        texture_path = "res://assets/generated/ai_brushed_alloy.svg"
    elif roughness >= 0.55 and size.y > 2.2:
        texture_path = "res://assets/generated/ai_concrete_panel.svg"

    var material_key := "box|%s|%.3f|%s" % [color.to_html(true), roughness, texture_path]
    var mat: StandardMaterial3D
    if _material_cache.has(material_key):
        mat = _material_cache[material_key]
    else:
        mat = StandardMaterial3D.new()
        mat.albedo_color = color
        mat.roughness = roughness
        if not texture_path.is_empty():
            mat.albedo_texture = load(texture_path)
            var material_name := texture_path.get_file().get_basename()
            var material_map := {
                "ai_water_surface": "water",
                "ai_asphalt": "road",
                "ai_glass_facade": "glass",
                "ai_granite_paving": "granite",
                "ai_brushed_alloy": "alloy",
                "ai_concrete_panel": "concrete"
            }
            var material_id: String = str(material_map.get(material_name, material_name))
            var normal_path := "res://assets/generated/%s_normal.png" % material_id
            var orm_path := "res://assets/generated/%s_orm.png" % material_id
            if ResourceLoader.exists(normal_path):
                mat.normal_enabled = true
                mat.normal_texture = load(normal_path)
            if ResourceLoader.exists(orm_path):
                mat.roughness_texture = load(orm_path)
                mat.metallic_texture = load(orm_path)
            if material_name == "ai_brushed_alloy":
                mat.metallic = 0.62
            elif material_name == "ai_water_surface":
                mat.metallic = 0.12
        _material_cache[material_key] = mat

    var item := MeshInstance3D.new()
    item.mesh = mesh
    item.material_override = mat
    item.position = pos
    parent.add_child(item)
    return item

func _apply_generated_pbr(item: MeshInstance3D, material_key: String, roughness_value: float, metallic_value: float = 0.0) -> void:
    var ai_texture_map := {
        "glass": "ai_glass_facade.svg",
        "facade_stone": "ai_concrete_panel.svg",
        "concrete": "ai_concrete_panel.svg",
        "road": "ai_asphalt.svg",
        "asphalt_wet": "ai_asphalt.svg",
        "water": "ai_water_surface.svg",
        "granite": "ai_granite_paving.svg",
        "sidewalk": "ai_granite_paving.svg",
        "alloy": "ai_brushed_alloy.svg"
    }
    var texture_file := str(ai_texture_map.get(material_key, material_key + "_albedo.png"))
    var cache_key := "pbr|%s|%.3f|%.3f" % [texture_file, roughness_value, metallic_value]
    var mat: StandardMaterial3D
    if _material_cache.has(cache_key):
        mat = _material_cache[cache_key]
    else:
        mat = StandardMaterial3D.new()
        mat.albedo_texture = load("res://assets/generated/%s" % texture_file)
        var texture_id := texture_file.get_basename()
        if texture_id.begins_with("ai_"):
            texture_id = str({
                "ai_glass_facade": "glass",
                "ai_concrete_panel": "concrete",
                "ai_asphalt": "road",
                "ai_water_surface": "water",
                "ai_granite_paving": "granite",
                "ai_brushed_alloy": "alloy"
            }.get(texture_id, texture_id))
        var normal_path := "res://assets/generated/%s_normal.png" % texture_id
        var orm_path := "res://assets/generated/%s_orm.png" % texture_id
        if ResourceLoader.exists(normal_path):
            mat.normal_enabled = true
            mat.normal_texture = load(normal_path)
        if ResourceLoader.exists(orm_path):
            mat.roughness_texture = load(orm_path)
            mat.metallic_texture = load(orm_path)
        mat.roughness = roughness_value
        mat.metallic = metallic_value
        _material_cache[cache_key] = mat
    item.material_override = mat

func _build_signature_landmark() -> void:
    # Original modeled waterfront landmark: stepped podium, glazed shaft,
    # repeated facade fins, sky lobby, crown and illuminated roof beacon.
    var landmark := Node3D.new()
    landmark.name = "NEXT_CITY_Bay_Observation_Tower"
    landmark.position = Vector3(48.0, 0.0, -260.0)
    add_child(landmark)

    var podium := _box(landmark, Vector3(0, 3.0, 0), Vector3(18.0, 6.0, 20.0), Color(0.30, 0.37, 0.40), 0.48)
    _apply_generated_pbr(podium, "facade_stone", 0.56, 0.12)
    var lower := _box(landmark, Vector3(0, 25.0, 0), Vector3(12.0, 38.0, 13.0), Color(0.08, 0.25, 0.34), 0.2)
    _apply_generated_pbr(lower, "glass", 0.2, 0.28)
    var upper := _box(landmark, Vector3(0, 58.0, 0), Vector3(9.0, 30.0, 10.0), Color(0.10, 0.32, 0.42), 0.18)
    _apply_generated_pbr(upper, "glass", 0.18, 0.32)

    # A generated architectural reference image is used as a dedicated facade
    # display panel, rather than being left as an unused project illustration.
    var image_panel := _box(landmark, Vector3(0, 29.0, 6.62), Vector3(7.8, 27.0, 0.06), Color.WHITE, 0.24)
    var image_material := StandardMaterial3D.new()
    image_material.albedo_texture = load("res://assets/textures/ai_glass_facade_reference.jpg")
    image_material.roughness = 0.24
    image_panel.material_override = image_material

    for y in range(8, 84, 4):
        var width := 12.8 if y < 44 else 9.8
        var depth := 13.8 if y < 44 else 10.8
        _box(landmark, Vector3(0, float(y), depth * 0.5), Vector3(width, 0.16, 0.18), Color(0.63, 0.76, 0.79), 0.26)
        _box(landmark, Vector3(0, float(y), -depth * 0.5), Vector3(width, 0.16, 0.18), Color(0.63, 0.76, 0.79), 0.26)
        _box(landmark, Vector3(width * 0.5, float(y), 0), Vector3(0.18, 0.16, depth), Color(0.63, 0.76, 0.79), 0.26)
        _box(landmark, Vector3(-width * 0.5, float(y), 0), Vector3(0.18, 0.16, depth), Color(0.63, 0.76, 0.79), 0.26)

    for x in [-5.5, -2.8, 0.0, 2.8, 5.5]:
        _box(landmark, Vector3(x, 43.0, 6.62), Vector3(0.12, 34.0, 0.12), Color(0.48, 0.67, 0.73), 0.22)
        _box(landmark, Vector3(x, 43.0, -6.62), Vector3(0.12, 34.0, 0.12), Color(0.48, 0.67, 0.73), 0.22)

    var sky_lobby := _box(landmark, Vector3(0, 76.0, 0), Vector3(14.0, 3.0, 14.0), Color(0.10, 0.22, 0.29), 0.2)
    _apply_generated_pbr(sky_lobby, "glass", 0.18, 0.32)
    _box(landmark, Vector3(0, 78.0, 0), Vector3(17.0, 0.7, 17.0), Color(0.67, 0.76, 0.78), 0.32)
    _box(landmark, Vector3(0, 81.0, 0), Vector3(12.0, 5.0, 12.0), Color(0.12, 0.20, 0.25), 0.34)
    _cylinder_part(landmark, Vector3(0, 86.0, 0), 0.22, 9.0, Color(0.60, 0.70, 0.73))
    _emissive_box(landmark, Vector3(0, 90.8, 0), Vector3(0.75, 0.5, 0.75), Color(0.25, 0.78, 1.0))
    _emissive_box(landmark, Vector3(0, 4.0, 10.2), Vector3(8.0, 0.16, 0.08), Color(0.18, 0.72, 0.94))

func _build_city() -> void:
    _box(self, Vector3(0, -0.6, 0), Vector3(520, 1, 520), Color(0.16, 0.19, 0.20))
    _box(self, Vector3(0, -0.3, -245), Vector3(520, 0.2, 82), Color(0.025, 0.19, 0.29))
    _box(self, Vector3(0, 0, -245), Vector3(110, 1, 42), Color(0.22, 0.28, 0.25))
    _box(self, Vector3(0, 1, -190), Vector3(18, 1.4, 95), Color(0.34, 0.36, 0.38))

    for gx in range(-radius, radius + 1):
        var x := float(gx) * BLOCK
        _box(self, Vector3(x, 0.03, 0), Vector3(ROAD, 0.12, 460), Color(0.065, 0.075, 0.085))
    for gz in range(-radius, radius + 1):
        var z := float(gz) * BLOCK
        _box(self, Vector3(0, 0.035, z), Vector3(460, 0.12, ROAD), Color(0.065, 0.075, 0.085))

    # Central avenue lane markings and sidewalks.
    for n in range(-11, 12):
        var p := float(n) * 19.0
        _box(self, Vector3(-2.1, 0.11, p), Vector3(0.18, 0.025, 7.0), Color(0.82, 0.82, 0.74))
        _box(self, Vector3(2.1, 0.11, p), Vector3(0.18, 0.025, 7.0), Color(0.82, 0.82, 0.74))
        _box(self, Vector3(p, 0.11, -2.1), Vector3(7.0, 0.025, 0.18), Color(0.82, 0.82, 0.74))
        _box(self, Vector3(p, 0.11, 2.1), Vector3(7.0, 0.025, 0.18), Color(0.82, 0.82, 0.74))

    var rng := RandomNumberGenerator.new()
    rng.seed = 20261227
    for gx in range(-radius, radius):
        for gz in range(-radius, radius):
            if gz % 2 == 0:
                await get_tree().process_frame
            if abs(gx) <= 1 and abs(gz) <= 1:
                continue
            var cx := (float(gx) + 0.5) * BLOCK
            var cz := (float(gz) + 0.5) * BLOCK
            var count := building_variants
            for i in range(count):
                var w := rng.randf_range(9.0, 16.0)
                var d := rng.randf_range(9.0, 16.0)
                var h := rng.randf_range(18.0, 82.0)
                var ox := rng.randf_range(-8.0, 8.0)
                var oz := rng.randf_range(-8.0, 8.0)
                var c := rng.randf_range(0.22, 0.46)
                var base := Color(c, c + 0.035, c + 0.075)
                var building := Node3D.new()
                building.position = Vector3(cx + ox, 0, cz + oz)
                add_child(building)
                var tower_body := _box(building, Vector3(0, h * 0.5, 0), Vector3(w, h, d), base, 0.34)
                if (gx + gz + i) % 2 == 0:
                    var facade_material := StandardMaterial3D.new()
                    facade_material.albedo_texture = load("res://assets/generated/ai_glass_facade.svg")
                    facade_material.roughness = 0.32
                    facade_material.metallic = 0.18
                    tower_body.material_override = facade_material
                else:
                    _apply_generated_pbr(tower_body, "facade_stone", 0.62, 0.08)
                _box(building, Vector3(0, 1.0, 0), Vector3(w + 1.2, 2.0, d + 1.2), Color(0.12, 0.15, 0.18))
                _box(building, Vector3(0, h + 0.35, 0), Vector3(w + 0.7, 0.7, d + 0.7), Color(0.18, 0.23, 0.28), 0.4)
                # A contrasting glass strip gives each tower a readable facade.
                _box(building, Vector3(0, h * 0.52, d * 0.501), Vector3(w * 0.72, 0.42, 0.08), Color(0.12, 0.34, 0.43), 0.18)
                _add_tower_windows(building, w, h, d)
                _add_tower_facade_details(building, w, h, d)
                # Rooftop mechanical penthouse and perimeter crown add skyline variation.
                var rooftop_plant := _box(building, Vector3(0, h + 1.15, 0), Vector3(w * 0.42, 1.6, d * 0.42), Color(0.12, 0.16, 0.19), 0.58)
                _apply_generated_pbr(rooftop_plant, "roof_membrane", 0.74)
                _box(building, Vector3(0, h + 2.05, 0), Vector3(w * 0.52, 0.16, d * 0.52), Color(0.34, 0.42, 0.47), 0.32)
                # Yield after each building so browsers can render the loading UI and service input.
                await get_tree().process_frame

    # Make the downtown skyline unmistakably visible from the spawn road.
    # The inner blocks are intentionally left open for the boulevard, so add
    # landmark towers along its forward approach rather than leaving a blue horizon.
    var landmarks := [
        Vector3(-22.0, 0.0, -54.0), Vector3(22.0, 0.0, -54.0),
        Vector3(-24.0, 0.0, -102.0), Vector3(24.0, 0.0, -102.0),
        Vector3(-62.0, 0.0, -34.0), Vector3(62.0, 0.0, -34.0),
        Vector3(-64.0, 0.0, -92.0), Vector3(64.0, 0.0, -92.0)
    ]
    var landmark_heights := [112.0, 138.0, 154.0, 126.0, 96.0, 118.0, 132.0, 108.0]
    for i in range(landmarks.size()):
        var tower := Node3D.new()
        tower.position = landmarks[i]
        add_child(tower)
        var w := 17.0 if i < 4 else 19.0
        var d := 16.0 if i < 4 else 18.0
        var h: float = landmark_heights[i]
        var tint := Color(0.18, 0.29, 0.36) if i % 2 == 0 else Color(0.28, 0.34, 0.39)
        var landmark_body := _box(tower, Vector3(0, h * 0.5, 0), Vector3(w, h, d), tint, 0.28)
        _apply_generated_pbr(landmark_body, "facade_stone", 0.62, 0.08)
        _box(tower, Vector3(0, h + 1.0, 0), Vector3(w * 0.68, 2.0, d * 0.68), Color(0.12, 0.20, 0.26), 0.3)
        _box(tower, Vector3(0, h * 0.54, d * 0.501), Vector3(w * 0.78, h * 0.78, 0.10), Color(0.045, 0.19, 0.27), 0.16)
        _add_tower_windows(tower, w, h, d)
        _add_tower_facade_details(tower, w, h, d)

    _build_street_lights()

func _build_waterfront() -> void:
    # Coastal boulevard, bridge deck, piers and a compact artificial-island district.
    var deck_material := Color(0.105, 0.12, 0.13)
    _box(self, Vector3(0, 1.05, -218), Vector3(30, 0.7, 92), deck_material, 0.82)
    _box(self, Vector3(0, 1.48, -218), Vector3(0.32, 0.08, 92), Color(0.88, 0.78, 0.48), 0.7)
    for side in [-1.0, 1.0]:
        _box(self, Vector3(side * 14.1, 2.0, -218), Vector3(0.42, 1.6, 92), Color(0.42, 0.48, 0.51), 0.36)
        for z in range(-258, -176, 16):
            _box(self, Vector3(side * 14.1, 0.2, float(z)), Vector3(1.2, 2.4, 1.2), Color(0.34, 0.38, 0.40), 0.65)
    for z in [-242.0, -218.0, -194.0]:
        for x in [-11.0, 11.0]:
            _box(self, Vector3(x, -5.0, z), Vector3(1.8, 12.0, 2.0), Color(0.30, 0.34, 0.36), 0.78)
    # Island promenade and planted public space.
    var promenade := _box(self, Vector3(0, 0.05, -270), Vector3(112, 0.35, 28), Color(0.42, 0.43, 0.38), 0.9)
    _apply_generated_pbr(promenade, "sidewalk", 0.86)
    var beach_sand := _box(self, Vector3(-54.0, -0.02, -286.0), Vector3(18.0, 0.18, 22.0), Color(0.68, 0.60, 0.43), 0.96)
    _apply_generated_pbr(beach_sand, "sand", 0.94)
    var planted_lawn := _box(self, Vector3(42.0, 0.04, -270.0), Vector3(20.0, 0.16, 17.0), Color(0.20, 0.34, 0.17), 0.98)
    _apply_generated_pbr(planted_lawn, "grass", 0.96)
    var tree_canopy := _box(self, Vector3(42.0, 3.5, -270.0), Vector3(7.0, 5.0, 7.0), Color(0.12, 0.28, 0.12), 0.96)
    _apply_generated_pbr(tree_canopy, "foliage", 0.92)
    var island_path := _box(self, Vector3(0, 0.28, -280), Vector3(78, 0.18, 8), Color(0.62, 0.61, 0.52), 0.88)
    _apply_generated_pbr(island_path, "sidewalk", 0.86)
    for x in range(-34, 35, 17):
        _box(self, Vector3(float(x), 1.6, -269), Vector3(2.0, 3.2, 2.0), Color(0.28, 0.34, 0.25), 0.95)
        _box(self, Vector3(float(x), 3.5, -269), Vector3(6.0, 1.4, 6.0), Color(0.12, 0.29, 0.16), 0.96)
    # Marina piers and mooring lights.
    for x in [-28.0, -14.0, 14.0, 28.0]:
        _box(self, Vector3(x, 0.2, -290), Vector3(3.0, 0.5, 22.0), Color(0.34, 0.27, 0.19), 0.9)
        _emissive_box(self, Vector3(x, 1.5, -280), Vector3(0.18, 2.6, 0.18), Color(0.95, 0.68, 0.32))

func _build_city_props() -> void:
    # Street-level furniture and planted public spaces make the downtown blocks
    # feel inhabited instead of leaving the sidewalks as empty strips.
    var tree_positions := [
        Vector3(-10.2, 0.0, -144.0), Vector3(10.2, 0.0, -144.0),
        Vector3(-10.2, 0.0, -72.0), Vector3(10.2, 0.0, -72.0),
        Vector3(-10.2, 0.0, 72.0), Vector3(10.2, 0.0, 72.0),
        Vector3(-10.2, 0.0, 144.0), Vector3(10.2, 0.0, 144.0),
        Vector3(-42.0, 0.0, -18.0), Vector3(42.0, 0.0, -18.0),
        Vector3(-42.0, 0.0, 18.0), Vector3(42.0, 0.0, 18.0)
    ]
    for i in range(tree_positions.size()):
        var tree := Node3D.new()
        tree.position = tree_positions[i]
        add_child(tree)
        _cylinder_part(tree, Vector3(0, 1.55, 0), 0.22, 3.1, Color(0.27, 0.18, 0.12))
        var crown := MeshInstance3D.new()
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = 1.55 if i % 3 == 0 else 1.28
        crown_mesh.height = crown_mesh.radius * 1.8
        crown_mesh.radial_segments = 12
        crown_mesh.rings = 6
        crown.mesh = crown_mesh
        var foliage := StandardMaterial3D.new()
        foliage.albedo_color = [Color(0.10, 0.28, 0.17), Color(0.14, 0.34, 0.19), Color(0.19, 0.36, 0.20)][i % 3]
        foliage.roughness = 0.92
        crown.material_override = foliage
        crown.position = Vector3(0, 3.55, 0)
        tree.add_child(crown)
        _box(tree, Vector3(0, 0.18, 0), Vector3(2.5, 0.36, 2.5), Color(0.34, 0.36, 0.33), 0.82)

    # Public seating on the waterfront promenade and selected sidewalks.
    for seat_position in [Vector3(-6.0, 0.0, -278.0), Vector3(6.0, 0.0, -278.0), Vector3(-11.0, 0.0, 54.0), Vector3(11.0, 0.0, 126.0)]:
        var bench := Node3D.new()
        bench.position = seat_position
        add_child(bench)
        _box(bench, Vector3(0, 0.62, 0), Vector3(2.4, 0.16, 0.62), Color(0.40, 0.25, 0.13), 0.72)
        _box(bench, Vector3(0, 1.02, 0.24), Vector3(2.4, 0.72, 0.14), Color(0.36, 0.22, 0.12), 0.74)
        for x in [-0.86, 0.86]:
            _box(bench, Vector3(x, 0.32, 0), Vector3(0.12, 0.62, 0.48), Color(0.18, 0.21, 0.23), 0.42)

    # A glazed bus shelter with a canopy, route panel and seating.
    var shelter := Node3D.new()
    shelter.position = Vector3(11.0, 0.0, 30.0)
    add_child(shelter)
    for x in [-2.1, 2.1]:
        _box(shelter, Vector3(x, 1.55, 0), Vector3(0.12, 3.1, 0.12), Color(0.28, 0.34, 0.38), 0.32)
    _box(shelter, Vector3(0, 3.15, 0), Vector3(4.5, 0.18, 1.65), Color(0.12, 0.20, 0.25), 0.3)
    for x in [-1.0, 1.0]:
        var glass_panel := _box(shelter, Vector3(x, 1.72, -0.72), Vector3(1.8, 2.65, 0.045), Color(0.22, 0.42, 0.50, 0.38), 0.16)
        var glass_material := StandardMaterial3D.new()
        glass_material.albedo_color = Color(0.30, 0.54, 0.62, 0.34)
        glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        glass_material.roughness = 0.12
        glass_panel.material_override = glass_material
    _box(shelter, Vector3(0, 0.72, 0.35), Vector3(2.8, 0.16, 0.55), Color(0.22, 0.25, 0.27), 0.42)
    _box(shelter, Vector3(2.28, 2.15, -0.78), Vector3(0.52, 1.05, 0.12), Color(0.04, 0.30, 0.48), 0.28)
    _emissive_box(shelter, Vector3(0, 3.28, 0), Vector3(3.4, 0.045, 0.06), Color(0.28, 0.62, 0.82))

    # Stone planters and protective bollards around the central pedestrian plaza.
    for x in [-18.0, 18.0]:
        var planter := Node3D.new()
        planter.position = Vector3(x, 0.0, 0.0)
        add_child(planter)
        _box(planter, Vector3(0, 0.48, 0), Vector3(4.0, 0.96, 2.2), Color(0.34, 0.38, 0.39), 0.78)
        _box(planter, Vector3(0, 1.02, 0), Vector3(3.55, 0.18, 1.78), Color(0.12, 0.24, 0.15), 0.96)
        for offset in [-0.9, 0.0, 0.9]:
            var shrub := MeshInstance3D.new()
            var shrub_mesh := SphereMesh.new()
            shrub_mesh.radius = 0.55
            shrub_mesh.height = 0.72
            shrub.mesh = shrub_mesh
            var shrub_mat := StandardMaterial3D.new()
            shrub_mat.albedo_color = Color(0.12, 0.32, 0.17)
            shrub_mat.roughness = 0.95
            shrub.material_override = shrub_mat
            shrub.position = Vector3(offset, 1.52, 0)
            planter.add_child(shrub)

    for z in [-18.0, -12.0, 12.0, 18.0]:
        for x in [-9.2, 9.2]:
            _cylinder_part(self, Vector3(x, 0.55, z), 0.14, 1.1, Color(0.62, 0.67, 0.68))

func _add_tower_windows(parent: Node3D, width: float, height: float, depth: float) -> void:
    # Instanced PBR window geometry: many visible panes with a small draw-call footprint.
    var columns := maxi(3, int(width / 1.65))
    var rows := maxi(5, int(height / 3.2))
    var pane_mesh := BoxMesh.new()
    pane_mesh.size = Vector3(0.78, 1.42, 0.075)
    var pane_material := StandardMaterial3D.new()
    pane_material.albedo_color = Color(0.055, 0.16, 0.22)
    pane_material.metallic = 0.48
    pane_material.roughness = 0.19
    pane_material.emission_enabled = true
    pane_material.emission = Color(0.018, 0.035, 0.045)
    pane_mesh.material = pane_material
    var panes := MultiMesh.new()
    panes.transform_format = MultiMesh.TRANSFORM_3D
    panes.mesh = pane_mesh
    panes.instance_count = columns * rows * 4
    var index := 0
    for face in range(4):
        for row in range(rows):
            for column in range(columns):
                var x := -width * 0.5 + (float(column) + 0.5) * width / float(columns)
                var y := 2.0 + float(row) * maxf(2.7, (height - 4.0) / float(rows))
                var z := depth * 0.5 + 0.045
                var position := Vector3(x, y, z)
                var rotation := 0.0
                if face == 1:
                    position.z = -z
                    rotation = PI
                elif face == 2:
                    position = Vector3(depth * 0.5 + 0.045, y, x * depth / width)
                    rotation = PI * 0.5
                elif face == 3:
                    position = Vector3(-depth * 0.5 - 0.045, y, x * depth / width)
                    rotation = -PI * 0.5
                panes.set_instance_transform(index, Transform3D(Basis(Vector3.UP, rotation), position))
                index += 1
    var pane_instance := MultiMeshInstance3D.new()
    pane_instance.multimesh = panes
    parent.add_child(pane_instance)

func _add_tower_facade_details(parent: Node3D, width: float, height: float, depth: float) -> void:
    # Batch repeated facade fins and floor bands into MultiMeshes.
    # This preserves the architectural detail while cutting dozens of draw calls per tower.
    var fin_mesh := BoxMesh.new()
    fin_mesh.size = Vector3(0.12, height, 0.12)
    var fin_material := StandardMaterial3D.new()
    fin_material.albedo_color = Color(0.10, 0.17, 0.22)
    fin_material.roughness = 0.38
    fin_mesh.material = fin_material
    var fins := MultiMesh.new()
    fins.transform_format = MultiMesh.TRANSFORM_3D
    fins.mesh = fin_mesh
    fins.instance_count = 4
    var fin_index := 0
    for side in [-1.0, 1.0]:
        for z_side in [-1.0, 1.0]:
            var fin_position := Vector3(side * (width * 0.5 + 0.055), height * 0.5, z_side * (depth * 0.5 + 0.055))
            fins.set_instance_transform(fin_index, Transform3D(Basis.IDENTITY, fin_position))
            fin_index += 1
    var fin_instance := MultiMeshInstance3D.new()
    fin_instance.multimesh = fins
    parent.add_child(fin_instance)

    var band_count := maxi(3, int(height / 12.0))
    var band_mesh := BoxMesh.new()
    band_mesh.size = Vector3(width + 0.18, 0.10, 0.12)
    var band_material := StandardMaterial3D.new()
    band_material.albedo_color = Color(0.32, 0.40, 0.45)
    band_material.roughness = 0.42
    band_mesh.material = band_material
    var bands := MultiMesh.new()
    bands.transform_format = MultiMesh.TRANSFORM_3D
    bands.mesh = band_mesh
    bands.instance_count = (band_count - 1) * 2
    var band_index := 0
    for band in range(1, band_count):
        var y := float(band) * height / float(band_count)
        bands.set_instance_transform(band_index, Transform3D(Basis.IDENTITY, Vector3(0, y, depth * 0.5 + 0.075)))
        band_index += 1
        bands.set_instance_transform(band_index, Transform3D(Basis.IDENTITY, Vector3(0, y, -depth * 0.5 - 0.075)))
        band_index += 1
    var band_instance := MultiMeshInstance3D.new()
    band_instance.multimesh = bands
    parent.add_child(band_instance)

func _build_street_lights() -> void:
    for z in range(-160, 161, 80):
        for side in [-1.0, 1.0]:
            var lamp := Node3D.new()
            lamp.position = Vector3(side * 8.2, 0, float(z))
            add_child(lamp)
            _box(lamp, Vector3(0, 3.0, 0), Vector3(0.16, 6.0, 0.16), Color(0.20, 0.22, 0.24))
            _box(lamp, Vector3(-side * 0.75, 5.9, 0), Vector3(1.6, 0.14, 0.22), Color(0.28, 0.30, 0.32))
            # Mobile-safe build: lamp geometry only; dynamic point lights are omitted.


func _emissive_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var item := _box(parent, pos, size, color, 0.25)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.emission_enabled = true
    mat.emission = color
    mat.emission_energy_multiplier = 1.8
    item.material_override = mat
    return item

func _build_checkpoints() -> void:
    for point in checkpoints:
        var beacon := Node3D.new()
        beacon.position = point
        add_child(beacon)
        var pillar := CylinderMesh.new()
        pillar.top_radius = 0.22
        pillar.bottom_radius = 0.42
        pillar.height = 7.0
        var post := MeshInstance3D.new()
        post.mesh = pillar
        post.position.y = 3.5
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.08, 0.72, 1.0, 0.72)
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.emission_enabled = true
        mat.emission = Color(0.04, 0.62, 1.0)
        mat.emission_energy_multiplier = 2.5
        post.material_override = mat
        beacon.add_child(post)
        var ring_mesh := CylinderMesh.new()
        ring_mesh.top_radius = 2.4
        ring_mesh.bottom_radius = 2.4
        ring_mesh.height = 0.12
        var ring := MeshInstance3D.new()
        ring.mesh = ring_mesh
        ring.position.y = 0.18
        var ring_mat := StandardMaterial3D.new()
        ring_mat.albedo_color = Color(0.05, 0.68, 1.0)
        ring_mat.emission_enabled = true
        ring_mat.emission = Color(0.02, 0.55, 1.0)
        ring_mat.emission_energy_multiplier = 2.0
        ring.material_override = ring_mat
        beacon.add_child(ring)
        beacon_nodes.append(post)

func _build_traffic_lights() -> void:
    for side in [-1.0, 1.0]:
        var pole := Node3D.new()
        pole.position = Vector3(side * 8.5, 0, 0)
        add_child(pole)
        _box(pole, Vector3(0, 3.1, 0), Vector3(0.18, 6.2, 0.18), Color(0.16, 0.18, 0.20))
        _box(pole, Vector3(0, 5.7, 0), Vector3(0.75, 1.65, 0.42), Color(0.035, 0.04, 0.045))
        var red := _emissive_box(pole, Vector3(0, 6.15, -0.23), Vector3(0.28, 0.28, 0.08), Color(1.0, 0.035, 0.02))
        var green := _emissive_box(pole, Vector3(0, 5.25, -0.23), Vector3(0.28, 0.28, 0.08), Color(0.02, 0.9, 0.18))
        traffic_lights.append(red)
        traffic_lights.append(green)

func _update_traffic_lights() -> void:
    signal_is_red = fposmod(elapsed, 12.0) < 6.0
    for i in range(traffic_lights.size()):
        var active := (i % 2 == 0 and signal_is_red) or (i % 2 == 1 and not signal_is_red)
        var mat := traffic_lights[i].material_override as StandardMaterial3D
        mat.emission_energy_multiplier = 2.2 if active else 0.04
        mat.albedo_color = Color(1.0, 0.035, 0.02) if i % 2 == 0 else Color(0.02, 0.9, 0.18)

func _cylinder_part(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, axis_x := false) -> MeshInstance3D:
    var part := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 20
    part.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.48
    part.material_override = material
    part.position = pos
    if axis_x:
        part.rotation.z = PI * 0.5
    parent.add_child(part)
    return part

func _make_vehicle(parent: Node3D, body_color: Color, player := false) -> Node3D:
    var vehicle := Node3D.new()
    parent.add_child(vehicle)
    # A layered sedan silhouette: lower chassis, separate hood, cabin, glass,
    # bumpers and actual cylindrical wheels (rather than one red rectangular block).
    _box(vehicle, Vector3(0, 0.52, 0), Vector3(2.02, 0.48, 4.18), body_color.darkened(0.10), 0.32)
    _box(vehicle, Vector3(0, 0.78, -1.28), Vector3(1.98, 0.34, 1.42), body_color, 0.28)
    _box(vehicle, Vector3(0, 0.77, 1.48), Vector3(1.96, 0.32, 1.02), body_color, 0.3)
    _box(vehicle, Vector3(0, 1.12, 0.08), Vector3(1.62, 0.72, 1.92), body_color.lightened(0.035), 0.3)
    _box(vehicle, Vector3(0, 1.50, 0.08), Vector3(1.48, 0.10, 1.68), body_color.darkened(0.04), 0.3)
    # Side windows and windscreen panels make the cabin read as glazed automotive glass.
    var glass := Color(0.035, 0.105, 0.145)
    _box(vehicle, Vector3(-0.817, 1.19, 0.08), Vector3(0.035, 0.43, 1.52), glass, 0.12)
    _box(vehicle, Vector3(0.817, 1.19, 0.08), Vector3(0.035, 0.43, 1.52), glass, 0.12)
    _box(vehicle, Vector3(0, 1.19, -0.91), Vector3(1.34, 0.43, 0.035), glass, 0.12)
    _box(vehicle, Vector3(0, 1.19, 1.07), Vector3(1.34, 0.43, 0.035), glass, 0.12)
    # Four rubber tyres and metallic hubs.
    for x in [-1.02, 1.02]:
        for z in [-1.30, 1.34]:
            _cylinder_part(vehicle, Vector3(x, 0.40, z), 0.39, 0.30, Color(0.018, 0.021, 0.025), true)
            _cylinder_part(vehicle, Vector3(x * 1.012, 0.40, z), 0.19, 0.315, Color(0.48, 0.53, 0.57), true)
    _box(vehicle, Vector3(0, 0.48, -2.10), Vector3(1.78, 0.20, 0.12), Color(0.22, 0.24, 0.25), 0.42)
    _box(vehicle, Vector3(0, 0.48, 2.10), Vector3(1.78, 0.20, 0.12), Color(0.22, 0.24, 0.25), 0.42)
    for x in [-0.70, 0.70]:
        _box(vehicle, Vector3(x, 0.79, -2.00), Vector3(0.34, 0.18, 0.08), Color(1.0, 0.91, 0.68), 0.2)
        var tail_lamp := _emissive_box(vehicle, Vector3(x, 0.79, 2.00), Vector3(0.34, 0.18, 0.08), Color(0.88, 0.025, 0.012))
        if player:
            brake_lamps.append(tail_lamp)
        var front_indicator := _emissive_box(vehicle, Vector3(x * 1.15, 0.78, -2.055), Vector3(0.16, 0.12, 0.045), Color(1.0, 0.36, 0.025))
        var rear_indicator := _emissive_box(vehicle, Vector3(x * 1.15, 0.78, 2.055), Vector3(0.16, 0.12, 0.045), Color(1.0, 0.36, 0.025))
        if player:
            turn_signal_lamps.append(front_indicator)
            turn_signal_lamps.append(rear_indicator)
        _box(vehicle, Vector3(x * 1.12, 1.22, -0.57), Vector3(0.22, 0.12, 0.25), body_color.darkened(0.12), 0.3)
    if player:
        _box(vehicle, Vector3(0, 0.83, -2.17), Vector3(0.46, 0.16, 0.05), Color(0.96, 0.96, 0.88), 0.3)
    return vehicle

func _build_car() -> void:
    car = _make_vehicle(self, Color(0.72, 0.10, 0.055), true)
    car.position = Vector3(0, 0.15, 0)
    vehicle_camera = Camera3D.new()
    vehicle_camera.position = Vector3(0, 7.2, 13.5)
    vehicle_camera.rotation_degrees = Vector3(-19, 0, 0)
    vehicle_camera.current = true
    vehicle_camera.fov = 76.0
    vehicle_camera.far = 1200.0
    car.add_child(vehicle_camera)
    vehicle_camera.look_at(Vector3(0.0, -8.0, -55.0), Vector3.UP)

func _build_traffic() -> void:
    var colors := [Color(0.12, 0.35, 0.72), Color(0.78, 0.78, 0.72), Color(0.12, 0.48, 0.32), Color(0.72, 0.48, 0.12), Color(0.28, 0.28, 0.32)]
    for i in range(traffic_count):
        var vehicle := _make_vehicle(self, colors[i % colors.size()])
        var lane := -3.0 if i % 2 == 0 else 3.0
        var z := -155.0 + float(i) * 68.0
        vehicle.position = Vector3(lane, 0.15, z)
        traffic.append({"node": vehicle, "direction": 1.0 if i % 2 == 0 else -1.0, "speed": 7.0 + float(i % 3) * 2.0})

func _build_pedestrians() -> void:
    var colors := [Color(0.82, 0.42, 0.20), Color(0.18, 0.42, 0.72), Color(0.72, 0.72, 0.62), Color(0.24, 0.55, 0.38)]
    var skin_colors := [Color(0.66, 0.43, 0.31), Color(0.84, 0.65, 0.49), Color(0.48, 0.31, 0.23)]
    for i in range(pedestrian_count):
        var person := Node3D.new()
        add_child(person)
        var side := -1.0 if i % 2 == 0 else 1.0
        person.position = Vector3(side * 8.8, 0.0, -175.0 + float(i) * 48.0)
        _capsule_part(person, Vector3(0, 1.12, 0), 0.25, 0.92, colors[i % colors.size()])
        var head := MeshInstance3D.new()
        var head_mesh := SphereMesh.new()
        head_mesh.radius = 0.21
        head_mesh.height = 0.42
        head.mesh = head_mesh
        var head_mat := StandardMaterial3D.new()
        head_mat.albedo_color = skin_colors[i % skin_colors.size()]
        head.material_override = head_mat
        head.position = Vector3(0, 1.82, -0.015)
        person.add_child(head)
        var limbs: Array[Node3D] = [
            _capsule_part(person, Vector3(-0.34, 1.16, 0), 0.095, 0.76, colors[i % colors.size()]),
            _capsule_part(person, Vector3(0.34, 1.16, 0), 0.095, 0.76, colors[i % colors.size()]),
            _capsule_part(person, Vector3(-0.14, 0.46, 0), 0.115, 0.78, Color(0.075, 0.09, 0.12)),
            _capsule_part(person, Vector3(0.14, 0.46, 0), 0.115, 0.78, Color(0.075, 0.09, 0.12))
        ]
        pedestrians.append({"node": person, "limbs": limbs, "speed": 1.0 + float(i % 3) * 0.25, "phase": float(i) * 0.7})

func _capsule_part(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
    var part := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    mesh.radial_segments = 12
    mesh.rings = 4
    part.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.78
    part.material_override = material
    part.position = pos
    parent.add_child(part)
    return part

func _build_player_character() -> void:
    player_character = Node3D.new()
    player_character.name = "PlayerCharacter"
    player_character.position = Vector3(2.8, 0.0, 0.0)
    add_child(player_character)
    var skin := Color(0.66, 0.43, 0.31)
    var shirt := Color(0.10, 0.34, 0.52)
    var trousers := Color(0.075, 0.095, 0.13)
    _capsule_part(player_character, Vector3(0, 1.12, 0), 0.29, 0.92, shirt)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.22
    head_mesh.height = 0.44
    head.mesh = head_mesh
    var head_material := StandardMaterial3D.new()
    head_material.albedo_color = skin
    head.material_override = head_material
    head.position = Vector3(0, 1.82, -0.015)
    player_character.add_child(head)
    var left_arm := _capsule_part(player_character, Vector3(-0.37, 1.16, 0), 0.105, 0.78, shirt)
    var right_arm := _capsule_part(player_character, Vector3(0.37, 1.16, 0), 0.105, 0.78, shirt)
    left_arm.rotation.z = -0.12
    right_arm.rotation.z = 0.12
    var left_leg := _capsule_part(player_character, Vector3(-0.15, 0.48, 0), 0.125, 0.78, trousers)
    var right_leg := _capsule_part(player_character, Vector3(0.15, 0.48, 0), 0.125, 0.78, trousers)
    player_limbs = [left_arm, right_arm, left_leg, right_leg]
    player_camera = Camera3D.new()
    player_camera.position = Vector3(0, 5.2, 8.4)
    player_camera.fov = 74.0
    player_camera.far = 900.0
    player_character.add_child(player_camera)
    player_camera.look_at(player_character.global_position + Vector3(0, 1.1, -8.0), Vector3.UP)
    player_character.visible = false

func _format_race_time(value: float) -> String:
    if value <= 0.0:
        return "--:--"
    var minutes := int(value / 60.0)
    var seconds := int(fposmod(value, 60.0))
    return "%02d:%02d" % [minutes, seconds]

func _toggle_drive_mode() -> void:
    driving_mode = not driving_mode
    if driving_mode:
        car.position = player_character.position
        car.position.y = 0.15
        car.rotation.y = player_character.rotation.y
        speed = 0.0
        car.visible = true
        player_character.visible = false
        vehicle_camera.make_current()
        if mode_button != null:
            mode_button.text = "下车 / 步行"
        status_label.text = "DRIVE MODE"
    else:
        player_character.position = car.position + car.global_basis * Vector3(2.4, -0.15, 0.0)
        player_character.rotation.y = car.rotation.y
        speed = 0.0
        car.visible = false
        player_character.visible = true
        player_camera.make_current()
        if mode_button != null:
            mode_button.text = "进入车辆"
        status_label.text = "ON FOOT  •  WASD / TOUCH"

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)

    var panel := PanelContainer.new()
    panel.position = Vector2(18, 18)
    panel.custom_minimum_size = Vector2(245, 70)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.025, 0.045, 0.065, 0.88)
    style.set_corner_radius_all(12)
    style.set_content_margin_all(12)
    panel.add_theme_stylebox_override("panel", style)
    layer.add_child(panel)

    var labels := VBoxContainer.new()
    panel.add_child(labels)
    var title := Label.new()
    title.text = "NEXT CITY  /  " + ("HIGH QUALITY" if quality_profile == "high" else "STANDARD")
    title.add_theme_font_size_override("font_size", 12)
    title.add_theme_color_override("font_color", Color(0.48, 0.78, 0.91))
    labels.add_child(title)
    speed_label = Label.new()
    speed_label.text = "0 km/h"
    speed_label.add_theme_font_size_override("font_size", 25)
    labels.add_child(speed_label)
    status_label = Label.new()
    status_label.text = "DRIVE  •  TOUCH CONTROLS"
    status_label.add_theme_font_size_override("font_size", 11)
    status_label.add_theme_color_override("font_color", Color(0.72, 0.80, 0.84))
    status_label.position = Vector2(18, 102)
    layer.add_child(status_label)
    objective_label = Label.new()
    objective_label.position = Vector2(18, 126)
    objective_label.add_theme_font_size_override("font_size", 12)
    objective_label.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
    layer.add_child(objective_label)
    fps_label = Label.new()
    fps_label.anchor_left = 1.0
    fps_label.anchor_right = 1.0
    fps_label.offset_left = -180
    fps_label.offset_right = -18
    fps_label.offset_top = 18
    fps_label.offset_bottom = 42
    fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    fps_label.add_theme_font_size_override("font_size", 12)
    fps_label.add_theme_color_override("font_color", Color(0.50, 0.82, 0.90))
    fps_label.text = "FPS -- / CAP 240"
    layer.add_child(fps_label)
    economy_label = Label.new()
    economy_label.position = Vector2(18, 174)
    economy_label.add_theme_font_size_override("font_size", 10)
    economy_label.add_theme_color_override("font_color", Color(0.72, 0.84, 0.88))
    economy_label.text = "FUEL 100%   CONDITION 100%\nCAREER 0 ROUTES   BEST --:--"
    layer.add_child(economy_label)

    service_hint = Label.new()
    service_hint.position = Vector2(18, 152)
    service_hint.add_theme_font_size_override("font_size", 11)
    service_hint.add_theme_color_override("font_color", Color(0.98, 0.78, 0.38))
    layer.add_child(service_hint)
    service_button = Button.new()
    service_button.text = "加油 / 维修"
    service_button.position = Vector2(-174, 122)
    service_button.anchor_left = 1.0
    service_button.anchor_right = 1.0
    service_button.custom_minimum_size = Vector2(156, 44)
    service_button.disabled = true
    service_button.pressed.connect(_use_service_station)
    layer.add_child(service_button)

    mode_button = Button.new()
    mode_button.text = "下车 / 步行"
    mode_button.position = Vector2(-158, 68)
    mode_button.anchor_left = 1.0
    mode_button.anchor_right = 1.0
    mode_button.custom_minimum_size = Vector2(140, 42)
    mode_button.pressed.connect(_toggle_drive_mode)
    layer.add_child(mode_button)

    _button(layer, "◀", Vector2(24, -104), "left")
    _button(layer, "▶", Vector2(112, -104), "right")
    _button(layer, "▲", Vector2(-112, -104), "gas")
    _button(layer, "▼", Vector2(-24, -104), "brake")
    var controls_hint := Label.new()
    controls_hint.text = "Z 左转灯  /  C 右转灯  /  X 关闭  •  R 重置车辆"
    controls_hint.position = Vector2(18, -24)
    controls_hint.anchor_top = 1.0
    controls_hint.anchor_bottom = 1.0
    controls_hint.add_theme_font_size_override("font_size", 10)
    controls_hint.add_theme_color_override("font_color", Color(0.68, 0.78, 0.83))
    layer.add_child(controls_hint)


func _build_content_catalog(layer: CanvasLayer) -> void:
    var open_button := Button.new()
    open_button.text = "2GB CONTENT"
    open_button.position = Vector2(-158, 18)
    open_button.anchor_left = 1.0
    open_button.anchor_right = 1.0
    open_button.custom_minimum_size = Vector2(140, 42)
    layer.add_child(open_button)

    content_panel = PanelContainer.new()
    content_panel.position = Vector2(18, 170)
    content_panel.custom_minimum_size = Vector2(330, 420)
    content_panel.visible = false
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.018, 0.035, 0.052, 0.96)
    panel_style.set_corner_radius_all(12)
    panel_style.set_content_margin_all(12)
    content_panel.add_theme_stylebox_override("panel", panel_style)
    layer.add_child(content_panel)

    var layout := VBoxContainer.new()
    content_panel.add_child(layout)
    var heading := Label.new()
    heading.text = "NEXT CITY  /  2GB CONTENT"
    heading.add_theme_font_size_override("font_size", 16)
    heading.add_theme_color_override("font_color", Color(0.45, 0.82, 1.0))
    layout.add_child(heading)
    var note := Label.new()
    note.text = "真实资源包逐步发布；不会用空文件填充容量。"
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    note.add_theme_font_size_override("font_size", 11)
    layout.add_child(note)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(scroll)
    var pack_list := VBoxContainer.new()
    pack_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(pack_list)

    for entry in ContentPacks.get_pack_catalog():
        var pack_id := str(entry.get("id", "unknown"))
        var published_mb := float(entry.get("installed_bytes", 0)) / 1000000.0
        var target_mb := float(entry.get("target_bytes", 0)) / 1000000.0
        var size_text := "%.2f MB 已发布" % published_mb if str(entry.get("status", "")) == "published" else "目标 %.0f MB" % target_mb
        var pack_button := Button.new()
        pack_button.text = "%s  •  %s  •  %s" % [
            str(entry.get("id", "pack")).replace("_", " ").to_upper(),
            size_text,
            "已安装" if ContentPacks.is_pack_installed(pack_id) else ("可下载" if not str(entry.get("url", "")).is_empty() else "制作中")
        ]
        pack_button.custom_minimum_size.y = 42
        pack_button.add_theme_font_size_override("font_size", 11)
        pack_button.pressed.connect(func(): ContentPacks.download_pack(pack_id))
        pack_list.add_child(pack_button)

    content_status_label = Label.new()
    var published_bytes := 0
    for entry in ContentPacks.get_pack_catalog():
        if str(entry.get("status", "")) == "published":
            published_bytes += int(entry.get("installed_bytes", 0))
    content_status_label.text = "已发布真实资源：%.2f MB  /  目标 2,000 MB" % (float(published_bytes) / 1000000.0)
    content_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content_status_label.add_theme_font_size_override("font_size", 11)
    content_status_label.add_theme_color_override("font_color", Color(0.66, 0.82, 0.9))
    layout.add_child(content_status_label)

    var close_button := Button.new()
    close_button.text = "关闭"
    close_button.pressed.connect(func(): content_panel.visible = false)
    layout.add_child(close_button)

    open_button.pressed.connect(func(): content_panel.visible = not content_panel.visible)
    ContentPacks.pack_status_changed.connect(_on_pack_status_changed)

func _on_pack_status_changed(pack_id: String, status: String, detail: String) -> void:
    if content_status_label != null:
        content_status_label.text = "%s  •  %s  •  %s" % [pack_id, status.to_upper(), detail]
    if pack_id == "coastal_core" and status == "installed":
        _load_coastal_core_assets()
    elif pack_id == "waterfront_islands" and status == "installed":
        _load_waterfront_assets()
    elif pack_id == "downtown_landmarks" and status == "installed":
        _load_downtown_assets()

func _button(layer: CanvasLayer, caption: String, offset: Vector2, action: String) -> void:
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = Vector2(76, 76)
    b.add_theme_font_size_override("font_size", 26)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035, 0.07, 0.095, 0.82)
    style.set_corner_radius_all(18)
    b.add_theme_stylebox_override("normal", style)
    var pressed_style := style.duplicate()
    pressed_style.bg_color = Color(0.10, 0.34, 0.45, 0.95)
    b.add_theme_stylebox_override("pressed", pressed_style)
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
            left_down = down
        "right":
            right_down = down
        "gas":
            throttle = 1.0 if down else 0.0
        "brake":
            braking = down

func _inside_building_lot(world_position: Vector3) -> bool:
    # Match the deterministic city block grid; keep the player on roads and plazas.
    for gx in range(-radius, radius):
        for gz in range(-radius, radius):
            if abs(gx) <= 1 and abs(gz) <= 1:
                continue
            var lot_center := Vector2((float(gx) + 0.5) * BLOCK, (float(gz) + 0.5) * BLOCK)
            var player_point := Vector2(world_position.x, world_position.z)
            if abs(player_point.x - lot_center.x) < 15.5 and abs(player_point.y - lot_center.y) < 15.5:
                return true
    return false

func _process(delta: float) -> void:
    elapsed += delta
    fps_refresh_timer += delta
    if fps_refresh_timer >= 0.25 and fps_label != null:
        fps_refresh_timer = 0.0
        fps_label.text = "FPS %d  /  CAP 240" % Engine.get_frames_per_second()
    _update_day_night(delta)
    _update_vehicle_headlights()
    _update_vehicle_signals()
    # Keyboard support for desktop builds; touch controls remain available on Android.
    var key_left := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
    var key_right := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
    var key_gas := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
    var key_brake := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
    var active_throttle := maxf(throttle, 1.0 if key_gas else 0.0)
    var active_brake := braking or key_brake
    steer = float(right_down or key_right) - float(left_down or key_left)
    var previous_position := car.position
    if Input.is_key_pressed(KEY_R) and driving_mode:
        car.position = Vector3(0, 0.15, 0)
        car.rotation = Vector3.ZERO
        speed = 0.0
    if driving_mode:
        if active_brake:
            speed = move_toward(speed, 0.0, 30.0 * delta)
            if abs(speed) < 0.6 and active_throttle <= 0.0:
                speed = move_toward(speed, -MAX_REVERSE, 8.0 * delta)
        else:
            speed = move_toward(speed, active_throttle * MAX_SPEED, 12.0 * delta)
        var turn_factor: float = clampf(abs(speed) / MAX_SPEED, 0.12, 1.0)
        car.rotate_y(-steer * 1.55 * delta * turn_factor * (1.0 if speed >= 0.0 else -1.0))
        previous_position = car.position
        car.translate(Vector3(0, 0, -speed * delta))
        car.position.x = clamp(car.position.x, -222.0, 222.0)
        car.position.z = clamp(car.position.z, -300.0, 222.0)
        if _inside_building_lot(car.position):
            car.position = previous_position
            vehicle_condition = maxf(0.0, vehicle_condition - 8.0)
            _save_progress()
            speed = 0.0
            collision_cooldown = 1.0
    else:
        var walk_speed := 5.2
        speed = move_toward(speed, 0.0 if active_brake else active_throttle * walk_speed, 18.0 * delta)
        player_character.rotate_y(-steer * 2.0 * delta)
        var previous_walk_position := player_character.position
        player_character.translate(Vector3(0, 0, -speed * delta))
        player_character.position.x = clamp(player_character.position.x, -222.0, 222.0)
        player_character.position.z = clamp(player_character.position.z, -300.0, 222.0)
        if _inside_building_lot(player_character.position):
            player_character.position = previous_walk_position
            speed = 0.0
        var gait := sin(elapsed * 9.0) * clampf(abs(speed) / walk_speed, 0.0, 1.0)
        player_limbs[0].rotation.x = gait * 0.62
        player_limbs[1].rotation.x = -gait * 0.62
        player_limbs[2].rotation.x = -gait * 0.78
        player_limbs[3].rotation.x = gait * 0.78

    _update_traffic_lights()
    collision_cooldown = maxf(0.0, collision_cooldown - delta)
    for entry in traffic:
        var vehicle: Node3D = entry["node"]
        var direction := float(entry["direction"])
        var traffic_speed := float(entry["speed"])
        if signal_is_red:
            if direction > 0.0 and vehicle.position.z < -9.0 and vehicle.position.z + traffic_speed * delta > -9.0:
                vehicle.position.z = -9.0
            elif direction < 0.0 and vehicle.position.z > 9.0 and vehicle.position.z - traffic_speed * delta < 9.0:
                vehicle.position.z = 9.0
            else:
                vehicle.position.z += direction * traffic_speed * delta
        else:
            vehicle.position.z += direction * traffic_speed * delta
        if vehicle.position.z > 225.0:
            vehicle.position.z = -225.0
        elif vehicle.position.z < -225.0:
            vehicle.position.z = 225.0
        if driving_mode and collision_cooldown <= 0.0 and Vector2(car.position.x - vehicle.position.x, car.position.z - vehicle.position.z).length() < 3.4:
            # Roll back the player car so a traffic impact cannot leave vehicles interpenetrating.
            car.position = previous_position
            vehicle_condition = maxf(0.0, vehicle_condition - 12.0)
            _save_progress()
            speed = 0.0
            collision_cooldown = 1.5

    for entry in pedestrians:
        var person: Node3D = entry["node"]
        person.position.z += float(entry["speed"]) * delta
        if person.position.z > 220.0:
            person.position.z = -220.0
        person.position.y = 0.025 * sin(elapsed * 5.0 + float(entry["phase"]))
        var pedestrian_gait := sin(elapsed * 7.0 + float(entry["phase"]))
        var pedestrian_limbs: Array = entry["limbs"]
        pedestrian_limbs[0].rotation.x = pedestrian_gait * 0.48
        pedestrian_limbs[1].rotation.x = -pedestrian_gait * 0.48
        pedestrian_limbs[2].rotation.x = -pedestrian_gait * 0.62
        pedestrian_limbs[3].rotation.x = pedestrian_gait * 0.62

    if driving_mode:
        fuel_level = maxf(0.0, fuel_level - abs(speed) * delta * 0.00115)
        if active_brake and abs(speed) > 2.0:
            vehicle_condition = maxf(0.0, vehicle_condition - delta * 0.018)
        if fuel_level <= 0.0:
            speed = move_toward(speed, 0.0, 16.0 * delta)
        if vehicle_condition <= 0.0:
            speed = move_toward(speed, minf(speed, 8.0), 10.0 * delta)
    _update_service_ui()
    autosave_timer += delta
    if autosave_timer >= 20.0:
        autosave_timer = 0.0
        _save_progress()
    mission_elapsed += delta
    var mission_position: Vector3 = car.position if driving_mode else player_character.position
    var target: Vector3 = checkpoints[checkpoint_index]
    var distance := Vector2(mission_position.x - target.x, mission_position.z - target.z).length()
    if distance < 7.0:
        checkpoint_index += 1
        if checkpoint_index >= checkpoints.size():
            completed_routes += 1
            credits += 500
            if mission_best_time <= 0.0 or mission_elapsed < mission_best_time:
                mission_best_time = mission_elapsed
            _save_progress()
            mission_elapsed = 0.0
            checkpoint_index = 0
            status_label.text = "ROUTE COMPLETE  •  +500 CREDITS"
        target = checkpoints[checkpoint_index]
        distance = Vector2(mission_position.x - target.x, mission_position.z - target.z).length()
    for i in range(beacon_nodes.size()):
        var beacon_mat := beacon_nodes[i].material_override as StandardMaterial3D
        var active := i == checkpoint_index
        beacon_mat.emission_energy_multiplier = 3.2 if active else 0.45
        beacon_mat.albedo_color = Color(0.04, 0.82, 1.0, 0.82) if active else Color(0.04, 0.34, 0.48, 0.48)
    speed_label.text = ("%d km/h" % int(abs(speed) * 3.6)) if driving_mode else ("%0.1f m/s  •  WALK" % abs(speed))
    objective_label.text = "ROUTE %02d/04  •  %.0f m  •  %d CR" % [checkpoint_index + 1, distance, credits]
    if economy_label != null:
        economy_label.text = "FUEL %03d%%   CONDITION %03d%%\nCAREER %d ROUTES   BEST %s" % [int(fuel_level), int(vehicle_condition), completed_routes, _format_race_time(mission_best_time)]
    if collision_cooldown > 0.0:
        status_label.text = "COLLISION  •  SLOW DOWN"
    elif signal_is_red:
        status_label.text = "RED LIGHT  •  DRIVE CAREFULLY"
    else:
        status_label.text = "REVERSE" if speed < -0.5 else ("BRAKING" if active_brake else "DRIVE  •  WASD / ARROWS / TOUCH")


func _build_marina_fleet() -> void:
    # A small marina fleet adds recognizable scale and activity to the waterfront.
    # Each vessel is assembled from reusable low-cost meshes for mobile compatibility.
    var hull_colors := [
        Color(0.88, 0.90, 0.88), Color(0.12, 0.22, 0.30),
        Color(0.78, 0.24, 0.16), Color(0.86, 0.72, 0.38),
        Color(0.16, 0.36, 0.42), Color(0.78, 0.82, 0.84)
    ]
    var boat_positions := [
        Vector3(-31.0, 0.0, -301.0), Vector3(-17.0, 0.0, -304.0),
        Vector3(-3.0, 0.0, -301.0), Vector3(11.0, 0.0, -304.0),
        Vector3(25.0, 0.0, -301.0), Vector3(39.0, 0.0, -304.0)
    ]
    for i in range(boat_positions.size()):
        var vessel := Node3D.new()
        vessel.position = boat_positions[i]
        vessel.rotation.y = 0.08 if i % 2 == 0 else PI - 0.08
        add_child(vessel)
        var hull := _box(vessel, Vector3(0, 0.55, 0), Vector3(5.8, 0.9, 13.0), hull_colors[i], 0.28)
        hull.rotation_degrees.x = -2.0
        _box(vessel, Vector3(0, 1.08, -0.6), Vector3(4.4, 0.16, 8.8), Color(0.82, 0.84, 0.82), 0.42)
        _box(vessel, Vector3(0, 1.92, -1.3), Vector3(3.1, 1.65, 3.6), Color(0.88, 0.90, 0.88), 0.34)
        var windshield := _box(vessel, Vector3(0, 2.18, -3.14), Vector3(2.5, 0.78, 0.08), Color(0.08, 0.24, 0.32), 0.16)
        var glass := StandardMaterial3D.new()
        glass.albedo_color = Color(0.12, 0.32, 0.42, 0.82)
        glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        glass.metallic = 0.24
        glass.roughness = 0.12
        windshield.material_override = glass
        _box(vessel, Vector3(0, 2.82, -1.15), Vector3(3.5, 0.14, 4.2), Color(0.16, 0.20, 0.23), 0.3)
        _box(vessel, Vector3(-1.75, 1.62, 1.0), Vector3(0.08, 0.9, 5.2), Color(0.54, 0.60, 0.62), 0.38)
        _box(vessel, Vector3(1.75, 1.62, 1.0), Vector3(0.08, 0.9, 5.2), Color(0.54, 0.60, 0.62), 0.38)
        _cylinder_part(vessel, Vector3(0, 3.65, 0.2), 0.055, 1.6, Color(0.72, 0.76, 0.78))
        _emissive_box(vessel, Vector3(0, 3.55, -0.1), Vector3(0.22, 0.12, 0.22), Color(0.92, 0.82, 0.54))


func _build_ferry_terminal() -> void:
    # Waterfront passenger terminal: a recognizable public destination with
    # covered boarding lanes, glazed waiting hall and illuminated wayfinding.
    var terminal := Node3D.new()
    terminal.name = "WaterfrontFerryTerminal"
    terminal.position = Vector3(0, 0.0, -253.0)
    add_child(terminal)

    var terminal_floor := _box(terminal, Vector3(0, 0.22, 0), Vector3(48.0, 0.44, 17.0), Color(0.48, 0.51, 0.50), 0.72)
    _apply_generated_pbr(terminal_floor, "marble", 0.24)
    var terminal_roof := _box(terminal, Vector3(0, 3.9, -1.8), Vector3(39.0, 0.34, 12.0), Color(0.12, 0.20, 0.25), 0.3)
    _apply_generated_pbr(terminal_roof, "roof_tile", 0.82)
    _box(terminal, Vector3(0, 4.12, -1.8), Vector3(36.0, 0.10, 10.0), Color(0.30, 0.43, 0.48), 0.22)

    # Glazed waiting hall with structural mullions and a visible entrance.
    for x in range(-17, 18, 4):
        _box(terminal, Vector3(float(x), 2.0, -5.6), Vector3(0.16, 3.6, 0.16), Color(0.28, 0.36, 0.40), 0.34)
        if abs(x) > 2:
            var pane := _box(terminal, Vector3(float(x) + 2.0, 2.0, -5.58), Vector3(3.75, 3.15, 0.055), Color(0.20, 0.40, 0.49), 0.16)
            var pane_mat := StandardMaterial3D.new()
            pane_mat.albedo_color = Color(0.28, 0.52, 0.61, 0.42)
            pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            pane_mat.metallic = 0.18
            pane_mat.roughness = 0.12
            pane.material_override = pane_mat

    _box(terminal, Vector3(0, 1.65, -5.42), Vector3(4.0, 3.2, 0.12), Color(0.07, 0.17, 0.22), 0.22)
    _box(terminal, Vector3(0, 3.25, -5.30), Vector3(5.0, 0.18, 0.16), Color(0.62, 0.72, 0.74), 0.28)

    # Passenger canopy, supports, queue rails and ticket kiosks.
    for x in [-20.0, -10.0, 10.0, 20.0]:
        _box(terminal, Vector3(x, 2.55, 4.2), Vector3(0.28, 5.1, 0.28), Color(0.30, 0.38, 0.42), 0.34)
    _box(terminal, Vector3(0, 5.15, 4.2), Vector3(46.0, 0.28, 7.2), Color(0.10, 0.18, 0.23), 0.3)
    _emissive_box(terminal, Vector3(0, 4.96, 7.55), Vector3(42.0, 0.06, 0.08), Color(0.22, 0.62, 0.82))

    for x in [-12.0, -6.0, 6.0, 12.0]:
        _box(terminal, Vector3(x, 0.68, 5.2), Vector3(0.10, 1.35, 0.10), Color(0.52, 0.60, 0.62), 0.34)
        _box(terminal, Vector3(x, 1.28, 5.2), Vector3(0.10, 0.10, 0.10), Color(0.90, 0.68, 0.30), 0.26)

    for x in [-5.5, 0.0, 5.5]:
        var kiosk := Node3D.new()
        kiosk.position = Vector3(x, 0.0, 1.0)
        terminal.add_child(kiosk)
        _box(kiosk, Vector3(0, 1.0, 0), Vector3(1.7, 2.0, 1.0), Color(0.12, 0.22, 0.28), 0.34)
        _box(kiosk, Vector3(0, 1.55, 0.53), Vector3(1.25, 0.62, 0.06), Color(0.06, 0.32, 0.46), 0.18)
        _emissive_box(kiosk, Vector3(0, 1.98, 0.53), Vector3(0.75, 0.045, 0.05), Color(0.30, 0.72, 0.94))

    # Platform edge markers and a large terminal identity sign.
    for x in range(-21, 22, 3):
        _box(terminal, Vector3(float(x), 0.48, 8.0), Vector3(1.5, 0.035, 0.22), Color(0.88, 0.72, 0.34), 0.6)
    _box(terminal, Vector3(0, 6.65, -1.7), Vector3(13.0, 1.25, 0.22), Color(0.035, 0.12, 0.18), 0.3)
    _emissive_box(terminal, Vector3(0, 6.68, -1.55), Vector3(10.8, 0.10, 0.08), Color(0.25, 0.72, 0.92))

func _build_metro_corridor() -> void:
    # Elevated coastal metro: viaduct, twin rails, station, platform equipment
    # and a complete five-car train set. All geometry is part of the live scene.
    var rail_y := 13.5
    var rail_z := 42.0
    _box(self, Vector3(0, rail_y, rail_z), Vector3(470, 1.15, 9.0), Color(0.34, 0.38, 0.41), 0.62)
    for x in range(-220, 221, 22):
        _box(self, Vector3(float(x), rail_y + 0.68, rail_z - 2.15), Vector3(0.16, 0.12, 3.1), Color(0.19, 0.21, 0.23), 0.34)
        _box(self, Vector3(float(x), rail_y + 0.68, rail_z + 2.15), Vector3(0.16, 0.12, 3.1), Color(0.19, 0.21, 0.23), 0.34)
    for side in [-1.0, 1.0]:
        _box(self, Vector3(0, rail_y + 0.95, rail_z + side * 2.05), Vector3(470, 0.22, 0.22), Color(0.58, 0.62, 0.65), 0.22)
    for x in range(-210, 211, 42):
        _box(self, Vector3(float(x), 6.2, rail_z), Vector3(2.0, 12.4, 2.2), Color(0.40, 0.43, 0.45), 0.82)
        _box(self, Vector3(float(x), 12.35, rail_z), Vector3(4.0, 0.42, 13.0), Color(0.26, 0.30, 0.33), 0.56)

    # Central interchange station with a glazed concourse and weather canopy.
    _box(self, Vector3(0, 14.35, rail_z), Vector3(72, 0.5, 24), Color(0.42, 0.46, 0.48), 0.58)
    _box(self, Vector3(0, 18.2, rail_z + 8.4), Vector3(72, 7.2, 0.32), Color(0.12, 0.30, 0.38), 0.18)
    _box(self, Vector3(0, 22.0, rail_z), Vector3(76, 0.42, 26), Color(0.18, 0.23, 0.27), 0.3)
    for x in [-34.0, -17.0, 0.0, 17.0, 34.0]:
        _box(self, Vector3(x, 18.0, rail_z - 8.8), Vector3(0.7, 7.0, 0.7), Color(0.58, 0.63, 0.66), 0.28)
        _box(self, Vector3(x, 18.0, rail_z + 8.8), Vector3(0.7, 7.0, 0.7), Color(0.58, 0.63, 0.66), 0.28)
        _emissive_box(self, Vector3(x, 22.35, rail_z), Vector3(8.0, 0.12, 0.12), Color(0.30, 0.78, 1.0))
    for x in [-25.0, -12.5, 0.0, 12.5, 25.0]:
        _box(self, Vector3(x, 15.2, rail_z - 8.5), Vector3(0.12, 1.5, 0.12), Color(0.80, 0.82, 0.84), 0.25)
        _box(self, Vector3(x, 15.2, rail_z + 8.5), Vector3(0.12, 1.5, 0.12), Color(0.80, 0.82, 0.84), 0.25)
    # Platform access stairs and elevator towers.
    for side in [-1.0, 1.0]:
        _box(self, Vector3(side * 27.0, 8.0, rail_z + side * 13.0), Vector3(7.0, 0.35, 20.0), Color(0.38, 0.42, 0.45), 0.7)
        _box(self, Vector3(side * 31.0, 10.0, rail_z + side * 5.0), Vector3(4.0, 8.0, 4.0), Color(0.12, 0.28, 0.34), 0.2)
    _emissive_box(self, Vector3(0, 24.0, rail_z - 12.2), Vector3(18.0, 1.1, 0.22), Color(0.08, 0.68, 0.92))

    # Five articulated metro cars on the western track.
    var train := Node3D.new()
    train.position = Vector3(-76.0, rail_y + 1.35, rail_z - 2.0)
    add_child(train)
    for car_index in range(5):
        var cx := float(car_index) * 14.2
        _box(train, Vector3(cx, 0.0, 0.0), Vector3(13.6, 3.5, 3.25), Color(0.76, 0.80, 0.82), 0.26)
        _box(train, Vector3(cx, 0.12, 1.67), Vector3(13.2, 0.42, 0.12), Color(0.02, 0.34, 0.53), 0.22)
        _box(train, Vector3(cx, 0.72, 1.69), Vector3(10.8, 1.05, 0.08), Color(0.035, 0.16, 0.23), 0.12)
        for wx in range(-5, 6, 2):
            _box(train, Vector3(cx + float(wx), 0.76, 1.75), Vector3(1.15, 0.78, 0.06), Color(0.08, 0.28, 0.37), 0.12)
        for wheel_x in [-4.5, 4.5]:
            _cylinder_part(train, Vector3(cx + wheel_x, -1.62, 0.0), 0.58, 0.32, Color(0.10, 0.12, 0.14), true)
        _emissive_box(train, Vector3(cx, -0.15, 1.72), Vector3(1.1, 0.16, 0.08), Color(0.12, 0.76, 1.0))
        if car_index < 4:
            _box(train, Vector3(cx + 7.0, 0.0, 0.0), Vector3(0.5, 2.6, 2.4), Color(0.14, 0.17, 0.19), 0.6)
    _emissive_box(train, Vector3(35.8, 0.0, 1.72), Vector3(0.16, 0.34, 0.08), Color(1.0, 0.24, 0.08))

func _build_container_terminal() -> void:
    # Working-looking container port district beside the bay: stacked freight,
    # quay edge, gantry cranes, service vehicles and illuminated yard lanes.
    var yard_center := Vector3(150.0, 0.0, -218.0)
    var container_yard := _box(self, Vector3(150.0, 0.12, -220.0), Vector3(142.0, 0.28, 74.0), Color(0.24, 0.28, 0.29), 0.88)
    _apply_generated_pbr(container_yard, "ceramic_panel", 0.34, 0.08)
    _box(self, Vector3(150.0, 0.34, -255.0), Vector3(142.0, 0.5, 4.0), Color(0.38, 0.42, 0.43), 0.62)
    # Painted traffic lanes and numbered loading bays.
    for x in range(88, 213, 16):
        _box(self, Vector3(float(x), 0.31, -220.0), Vector3(0.16, 0.025, 58.0), Color(0.88, 0.72, 0.28), 0.7)
        _box(self, Vector3(float(x), 0.33, -247.0), Vector3(8.0, 0.025, 0.16), Color(0.92, 0.92, 0.84), 0.7)
    var container_colors := [
        Color(0.68, 0.19, 0.12), Color(0.12, 0.29, 0.42),
        Color(0.72, 0.48, 0.13), Color(0.16, 0.38, 0.29),
        Color(0.48, 0.51, 0.54), Color(0.55, 0.22, 0.24)
    ]
    for row in range(4):
        for col in range(7):
            var x := 96.0 + float(col) * 17.0
            var z := -238.0 + float(row) * 13.0
            var color: Color = container_colors[(row * 3 + col) % container_colors.size()]
            var height := 2.8 if (row + col) % 3 != 0 else 5.6
            _box(self, Vector3(x, height * 0.5 + 0.35, z), Vector3(14.2, height, 11.2), color, 0.72)
            for rib in range(1, 8):
                _box(self, Vector3(x - 6.6 + float(rib) * 1.8, height * 0.5 + 0.35, z + 5.67), Vector3(0.075, height - 0.18, 0.045), Color(0.82, 0.82, 0.78), 0.5)
            _box(self, Vector3(x, height + 0.44, z), Vector3(13.8, 0.12, 10.8), Color(0.10, 0.12, 0.13), 0.84)

    # Two ship-to-shore gantry cranes, with lattice-like legs and long booms.
    for crane_x in [112.0, 190.0]:
        var crane := Node3D.new()
        crane.position = Vector3(crane_x, 0.0, -258.0)
        add_child(crane)
        var steel := Color(0.82, 0.48, 0.12)
        for side in [-1.0, 1.0]:
            var crane_leg := _box(crane, Vector3(side * 12.0, 14.0, 0.0), Vector3(1.4, 28.0, 1.5), steel, 0.34)
            _apply_generated_pbr(crane_leg, "painted_steel", 0.42, 0.48)
            _box(crane, Vector3(side * 12.0, 1.0, 0.0), Vector3(5.0, 1.8, 6.0), Color(0.18, 0.20, 0.21), 0.55)
            _box(crane, Vector3(side * 12.0, 8.0, 0.0), Vector3(0.25, 16.0, 0.25), Color(0.34, 0.30, 0.24), 0.6)
        var crane_boom := _box(crane, Vector3(0.0, 28.0, 0.0), Vector3(28.0, 1.5, 2.0), steel, 0.34)
        _apply_generated_pbr(crane_boom, "weathered_steel", 0.76, 0.35)
        _box(crane, Vector3(-5.0, 32.0, 0.0), Vector3(38.0, 1.2, 2.0), steel, 0.34)
        _box(crane, Vector3(12.0, 30.0, 0.0), Vector3(1.2, 5.0, 2.0), Color(0.18, 0.21, 0.23), 0.38)
        _box(crane, Vector3(-4.0, 19.0, 0.0), Vector3(1.0, 18.0, 1.0), Color(0.24, 0.27, 0.28), 0.45)
        _box(crane, Vector3(-4.0, 9.0, 0.0), Vector3(3.0, 0.7, 3.0), Color(0.14, 0.16, 0.17), 0.4)
        for lamp_x in [-10.0, 0.0, 10.0]:
            _emissive_box(crane, Vector3(lamp_x, 27.0, 1.15), Vector3(0.5, 0.3, 0.12), Color(1.0, 0.72, 0.28))

    # Port administration building, security gate and quay bollards.
    _box(self, Vector3(218.0, 4.0, -202.0), Vector3(22.0, 8.0, 25.0), Color(0.32, 0.39, 0.42), 0.5)
    _box(self, Vector3(218.0, 5.0, -189.2), Vector3(18.0, 4.0, 0.18), Color(0.035, 0.18, 0.24), 0.16)
    _box(self, Vector3(218.0, 8.2, -202.0), Vector3(24.0, 0.5, 27.0), Color(0.15, 0.20, 0.23), 0.38)
    _box(self, Vector3(150.0, 1.2, -181.0), Vector3(140.0, 0.4, 2.0), Color(0.40, 0.44, 0.46), 0.5)
    for x in range(84, 221, 12):
        _cylinder_part(self, Vector3(float(x), 0.8, -182.0), 0.32, 1.6, Color(0.18, 0.20, 0.21))
    for x in [92.0, 208.0]:
        _emissive_box(self, Vector3(x, 5.0, -181.0), Vector3(0.22, 7.0, 0.22), Color(0.98, 0.72, 0.30))


func _build_harbor_cargo_ship() -> void:
    # A large container vessel gives the harbor a clear sense of scale and
    # links the industrial port visually to the waterfront shipping lanes.
    var ship := Node3D.new()
    ship.name = "HarborContainerVessel"
    ship.position = Vector3(150.0, 0.0, -300.0)
    ship.rotation.y = PI
    add_child(ship)

    # Deep hull, waterline stripe, deck and raised bow.
    var ship_hull := _box(ship, Vector3(0.0, 1.45, 0.0), Vector3(22.0, 2.9, 88.0), Color(0.075, 0.13, 0.19), 0.34)
    _apply_generated_pbr(ship_hull, "ship_hull", 0.48, 0.32)
    var ship_waterline := _box(ship, Vector3(0.0, 2.85, 0.0), Vector3(21.4, 0.28, 84.0), Color(0.72, 0.16, 0.11), 0.42)
    _apply_generated_pbr(ship_waterline, "copper", 0.32, 0.62)
    var ship_deck := _box(ship, Vector3(0.0, 3.15, -2.0), Vector3(20.0, 0.35, 73.0), Color(0.22, 0.25, 0.27), 0.62)
    _apply_generated_pbr(ship_deck, "timber_deck", 0.78)
    _box(ship, Vector3(0.0, 3.15, -41.0), Vector3(18.0, 0.55, 5.0), Color(0.78, 0.80, 0.78), 0.38)

    # Six bays of stacked freight containers, each with visible corner posts
    # and corrugated side ribs; varied paint makes the cargo readable at distance.
    var freight_colors := [
        Color(0.12, 0.29, 0.43), Color(0.72, 0.20, 0.13),
        Color(0.76, 0.49, 0.13), Color(0.17, 0.39, 0.30),
        Color(0.55, 0.58, 0.59), Color(0.15, 0.20, 0.27)
    ]
    for row in range(3):
        for bay in range(6):
            var x := -6.4 if row % 2 == 0 else 6.4
            var z := -30.0 + float(bay) * 11.0
            var color: Color = freight_colors[(row + bay * 2) % freight_colors.size()]
            var y := 5.0 + float(row) * 2.8
            _box(ship, Vector3(x, y, z), Vector3(11.8, 2.65, 10.4), color, 0.56)
            for rib in range(1, 8):
                _box(ship, Vector3(x - 5.7 + float(rib) * 1.62, y, z + 5.24), Vector3(0.055, 2.38, 0.045), Color(0.82, 0.82, 0.78), 0.5)
            for corner_x in [-5.55, 5.55]:
                _box(ship, Vector3(x + corner_x, y, z - 5.12), Vector3(0.12, 2.55, 0.12), Color(0.12, 0.14, 0.16), 0.48)

    # Bridge and engine block above the stern, with glazed navigation deck.
    _box(ship, Vector3(0.0, 7.2, 35.0), Vector3(15.0, 8.0, 13.0), Color(0.82, 0.84, 0.82), 0.32)
    _box(ship, Vector3(0.0, 11.8, 29.0), Vector3(13.0, 1.8, 5.0), Color(0.08, 0.24, 0.32), 0.18)
    _box(ship, Vector3(0.0, 12.9, 35.0), Vector3(16.0, 0.55, 14.0), Color(0.15, 0.19, 0.22), 0.38)
    for x in [-5.0, -2.5, 0.0, 2.5, 5.0]:
        _box(ship, Vector3(x, 11.8, 22.35), Vector3(2.0, 1.5, 0.08), Color(0.20, 0.48, 0.58), 0.16)
    _box(ship, Vector3(0.0, 15.0, 37.0), Vector3(4.0, 4.0, 4.0), Color(0.82, 0.84, 0.82), 0.36)
    _cylinder_part(ship, Vector3(0.0, 18.0, 37.0), 0.42, 5.0, Color(0.34, 0.38, 0.40))
    _emissive_box(ship, Vector3(-7.7, 12.0, 34.0), Vector3(0.28, 0.28, 0.28), Color(0.98, 0.12, 0.08))
    _emissive_box(ship, Vector3(7.7, 12.0, 34.0), Vector3(0.28, 0.28, 0.28), Color(0.12, 0.92, 0.28))
    _emissive_box(ship, Vector3(0.0, 19.0, 37.0), Vector3(0.38, 0.38, 0.38), Color(1.0, 0.88, 0.62))

    # Mooring fittings and deck safety markings.
    for x in [-8.5, 8.5]:
        for z in [-38.0, 38.0]:
            _cylinder_part(ship, Vector3(x, 3.65, z), 0.24, 0.55, Color(0.12, 0.14, 0.15))
    for z in range(-34, 35, 11):
        _box(ship, Vector3(0.0, 3.36, float(z)), Vector3(0.22, 0.025, 5.0), Color(0.88, 0.72, 0.28), 0.6)

func _build_rooftop_helipad() -> void:
    # A landmark rooftop aviation pad and adjoining observation deck.
    # Geometry is deliberately integrated into the downtown skyline.
    var roof := Node3D.new()
    roof.position = Vector3(-108.0, 0.0, -104.0)
    add_child(roof)
    _box(roof, Vector3(0, 43.0, 0), Vector3(44.0, 2.2, 38.0), Color(0.24, 0.28, 0.31), 0.72)
    _box(roof, Vector3(0, 44.2, 0), Vector3(39.0, 0.18, 33.0), Color(0.12, 0.15, 0.18), 0.82)
    # Helipad perimeter and central H marking.
    for side in [-1.0, 1.0]:
        _box(roof, Vector3(side * 14.0, 44.34, 0), Vector3(0.18, 0.04, 25.0), Color(0.92, 0.92, 0.86), 0.65)
        _box(roof, Vector3(0, 44.34, side * 12.0), Vector3(28.0, 0.04, 0.18), Color(0.92, 0.92, 0.86), 0.65)
    _box(roof, Vector3(-2.5, 44.38, 0), Vector3(1.0, 0.08, 9.0), Color(0.95, 0.95, 0.90), 0.6)
    _box(roof, Vector3(2.5, 44.38, 0), Vector3(1.0, 0.08, 9.0), Color(0.95, 0.95, 0.90), 0.6)
    _box(roof, Vector3(0, 44.38, 0), Vector3(6.0, 0.08, 1.0), Color(0.95, 0.95, 0.90), 0.6)
    # Safety lights around the landing area.
    for x in [-14.0, -7.0, 0.0, 7.0, 14.0]:
        for z in [-12.0, 12.0]:
            _emissive_box(roof, Vector3(x, 44.55, z), Vector3(0.5, 0.18, 0.5), Color(0.12, 0.82, 1.0))
    # Observation lounge, glass balustrades and access core.
    _box(roof, Vector3(0, 46.0, -14.2), Vector3(27.0, 3.0, 5.5), Color(0.12, 0.30, 0.37), 0.18)
    _box(roof, Vector3(-13.0, 45.2, 0), Vector3(0.18, 1.8, 26.0), Color(0.36, 0.72, 0.80), 0.16)
    _box(roof, Vector3(13.0, 45.2, 0), Vector3(0.18, 1.8, 26.0), Color(0.36, 0.72, 0.80), 0.16)
    _box(roof, Vector3(0, 45.2, 12.0), Vector3(26.0, 1.8, 0.18), Color(0.36, 0.72, 0.80), 0.16)
    _box(roof, Vector3(0, 47.7, -14.0), Vector3(29.0, 0.4, 7.0), Color(0.16, 0.20, 0.23), 0.32)
    for x in [-10.0, -5.0, 0.0, 5.0, 10.0]:
        _emissive_box(roof, Vector3(x, 47.95, -14.0), Vector3(0.8, 0.12, 0.12), Color(0.35, 0.78, 1.0))
    # Rooftop antenna mast and red aviation beacon.
    _cylinder_part(roof, Vector3(18.0, 49.0, -14.0), 0.16, 10.0, Color(0.45, 0.49, 0.52))
    _emissive_box(roof, Vector3(18.0, 54.1, -14.0), Vector3(0.55, 0.35, 0.55), Color(1.0, 0.12, 0.06))
