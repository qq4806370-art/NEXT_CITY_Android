extends Control

const STANDARD_PACKS := ["coastal_core", "vehicles", "audio", "missions_locations"]
const HIGH_PACKS := ["coastal_core", "downtown_landmarks", "waterfront_islands", "vehicles", "people_animation", "audio", "missions_locations", "high_resolution_textures"]

var selected_quality := "standard"
var status_label: Label
var standard_button: Button
var high_button: Button

func _ready() -> void:
    _load_quality()
    _build_screen()
    _refresh_quality_buttons()

func _load_quality() -> void:
    var config := ConfigFile.new()
    if config.load("user://settings.cfg") == OK:
        selected_quality = str(config.get_value("graphics", "download_profile", "standard"))
    if selected_quality not in ["standard", "high"]:
        selected_quality = "standard"

func _save_quality() -> void:
    var config := ConfigFile.new()
    config.set_value("graphics", "download_profile", selected_quality)
    config.save("user://settings.cfg")

func _build_screen() -> void:
    var background := ColorRect.new()
    background.color = Color(0.012, 0.025, 0.043)
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)

    var glow := ColorRect.new()
    glow.color = Color(0.025, 0.12, 0.18, 0.55)
    glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    glow.position = Vector2(0, 0)
    glow.anchor_right = 1.0
    glow.offset_bottom = 250
    background.add_child(glow)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(center)

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(330, 0)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.025, 0.055, 0.078, 0.97)
    style.set_corner_radius_all(18)
    style.set_content_margin_all(20)
    panel.add_theme_stylebox_override("panel", style)
    center.add_child(panel)

    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 10)
    layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_child(layout)

    var brand := Label.new()
    brand.text = "N E X T   C I T Y"
    brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    brand.add_theme_font_size_override("font_size", 25)
    brand.add_theme_color_override("font_color", Color(0.55, 0.86, 1.0))
    layout.add_child(brand)

    var subtitle := Label.new()
    subtitle.text = "COASTAL METROPOLIS  /  ANDROID"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 10)
    subtitle.add_theme_color_override("font_color", Color(0.58, 0.69, 0.76))
    layout.add_child(subtitle)

    var spacer := Control.new()
    spacer.custom_minimum_size.y = 8
    layout.add_child(spacer)

    var quality_title := Label.new()
    quality_title.text = "选择画质资源方案"
    quality_title.add_theme_font_size_override("font_size", 17)
    layout.add_child(quality_title)

    standard_button = Button.new()
    standard_button.text = "性能优先  ·  Snapdragon 662 推荐"
    standard_button.custom_minimum_size.y = 48
    standard_button.pressed.connect(func():
        selected_quality = "standard"
        _save_quality()
        _refresh_quality_buttons()
    )
    layout.add_child(standard_button)

    high_button = Button.new()
    high_button.text = "高清画质资源  ·  更多细节"
    high_button.custom_minimum_size.y = 48
    high_button.pressed.connect(func():
        selected_quality = "high"
        _save_quality()
        _refresh_quality_buttons()
    )
    layout.add_child(high_button)

    var info := Label.new()
    info.text = "Snapdragon 662：性能优先配置，目标稳定 30 FPS；关闭高成本特效并减少远景建筑、车辆和行人。当前城市仍为试玩场景。"
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info.add_theme_font_size_override("font_size", 11)
    info.add_theme_color_override("font_color", Color(0.69, 0.78, 0.83))
    layout.add_child(info)

    var download := Button.new()
    download.text = "下载已发布的城市资源包"
    download.custom_minimum_size.y = 48
    download.add_theme_font_size_override("font_size", 15)
    download.pressed.connect(_download_selected)
    layout.add_child(download)

    var start := Button.new()
    start.text = "进入 NEXT CITY"
    start.custom_minimum_size.y = 52
    start.add_theme_font_size_override("font_size", 17)
    start.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
    start.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
    layout.add_child(start)

    status_label = Label.new()
    status_label.text = "可直接进入城市试玩；已发布资源包可在此下载。"
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.add_theme_font_size_override("font_size", 10)
    status_label.add_theme_color_override("font_color", Color(0.65, 0.78, 0.84))
    layout.add_child(status_label)

    var footer := Label.new()
    footer.text = "NEXT CITY  •  BUILD YOUR OWN CITY EXPERIENCE"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_font_size_override("font_size", 9)
    footer.add_theme_color_override("font_color", Color(0.37, 0.52, 0.60))
    layout.add_child(footer)

    ContentPacks.pack_status_changed.connect(_on_pack_status_changed)

func _refresh_quality_buttons() -> void:
    if standard_button == null or high_button == null:
        return
    standard_button.text = ("✓  " if selected_quality == "standard" else "") + "性能优先  ·  Snapdragon 662 推荐"
    high_button.text = ("✓  " if selected_quality == "high" else "") + "高清画质资源  ·  更多细节"

func _download_selected() -> void:
    var available := 0
    status_label.text = "正在检查已发布资源包…"
    for entry in ContentPacks.get_pack_catalog():
        var pack_id := str(entry.get("id", ""))
        if str(entry.get("status", "")) == "published" and not str(entry.get("url", "")).is_empty():
            available += 1
            ContentPacks.download_pack(pack_id)
    if available == 0:
        status_label.text = "目前没有可下载的已发布资源包；可先进入城市试玩。"

func _on_pack_status_changed(pack_id: String, state: String, detail: String) -> void:
    if status_label != null:
        status_label.text = "%s  ·  %s  ·  %s" % [pack_id, state.to_upper(), detail]
