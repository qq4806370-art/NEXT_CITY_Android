extends Control

var selected_quality := "high"
var settings_label: Label
var fps_cap := 240

func _ready() -> void:
    _load_settings()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_menu()
    queue_redraw()

func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        queue_redraw()

func _load_settings() -> void:
    var config := ConfigFile.new()
    if config.load("user://settings.cfg") == OK:
        selected_quality = str(config.get_value("graphics", "download_profile", "high"))
    if selected_quality not in ["standard", "high"]:
        selected_quality = "high"
    if OS.has_feature("android"):
        selected_quality = "standard"
        fps_cap = 30

func _save_settings() -> void:
    var config := ConfigFile.new()
    config.set_value("graphics", "download_profile", selected_quality)
    config.save("user://settings.cfg")

func _draw() -> void:
    var size := get_rect().size
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.025, 0.043))
    draw_rect(Rect2(Vector2(0, size.y * 0.42), Vector2(size.x, size.y * 0.58)), Color(0.035, 0.075, 0.105))
    # Cinematic coastal skyline silhouette, drawn as part of the menu rather than a resource picker.
    var horizon := size.y * 0.72
    draw_rect(Rect2(Vector2(0, horizon), Vector2(size.x, size.y - horizon)), Color(0.018, 0.035, 0.048))
    var widths := [54, 78, 46, 92, 62, 110, 58, 84, 48, 100, 64, 72, 52, 88, 60, 96, 44, 82]
    var heights := [190, 270, 150, 330, 225, 390, 185, 295, 170, 355, 215, 260, 145, 315, 205, 365, 155, 285]
    var x := size.x * 0.30
    var index := 0
    while x < size.x + 20:
        var w: float = widths[index % widths.size()]
        var h: float = float(heights[index % heights.size()]) * size.y / 900.0
        var building := Rect2(Vector2(x, horizon - h), Vector2(w, h))
        draw_rect(building, Color(0.025, 0.055, 0.073, 0.96))
        draw_rect(Rect2(Vector2(x + 4, horizon - h + 8), Vector2(2, h - 12)), Color(0.10, 0.32, 0.40, 0.30))
        for floor in range(3, int(h / 22.0)):
            for pane in range(2, int(w / 13.0)):
                if (floor * 7 + pane * 3 + index) % 4 == 0:
                    draw_rect(Rect2(Vector2(x + pane * 12.0, horizon - h + floor * 18.0), Vector2(4, 7)), Color(0.28, 0.62, 0.70, 0.52))
        x += w + 8
        index += 1
    draw_rect(Rect2(Vector2(0, horizon + 5), Vector2(size.x, 3)), Color(0.10, 0.42, 0.52, 0.62))
    # Bay reflections and subtle road markings.
    for i in range(18):
        var rx := fposmod(float(i * 173), maxf(size.x, 1.0))
        draw_line(Vector2(rx, horizon + 24), Vector2(rx + 45, size.y), Color(0.08, 0.25, 0.31, 0.30), 2.0)
    draw_rect(Rect2(Vector2(0, size.y - 5), Vector2(size.x, 5)), Color(0.10, 0.62, 0.78))

func _build_menu() -> void:
    var shade := ColorRect.new()
    shade.color = Color(0.008, 0.018, 0.030, 0.50)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(shade)

    var left := VBoxContainer.new()
    left.position = Vector2(54, 0)
    left.anchor_top = 0.17
    left.anchor_bottom = 0.88
    left.custom_minimum_size = Vector2(430, 0)
    left.add_theme_constant_override("separation", 13)
    add_child(left)

    var eyebrow := Label.new()
    eyebrow.text = "A LIVING COASTAL METROPOLIS"
    eyebrow.add_theme_font_size_override("font_size", 13)
    eyebrow.add_theme_color_override("font_color", Color(0.30, 0.76, 0.88))
    left.add_child(eyebrow)

    var title := Label.new()
    title.text = "NEXT\nCITY"
    title.add_theme_font_size_override("font_size", 72)
    title.add_theme_color_override("font_color", Color(0.93, 0.97, 0.98))
    title.add_theme_constant_override("line_spacing", -12)
    left.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "THE CITY IS YOURS."
    subtitle.add_theme_font_size_override("font_size", 17)
    subtitle.add_theme_color_override("font_color", Color(0.52, 0.78, 0.86))
    left.add_child(subtitle)

    var gap := Control.new()
    gap.custom_minimum_size.y = 20
    left.add_child(gap)

    _add_menu_button(left, "开始游戏", _start_game, true)
    _add_menu_button(left, "继续游戏", _start_game, false)
    _add_menu_button(left, "设置  /  GRAPHICS", _toggle_quality, false)
    settings_label = Label.new()
    settings_label.add_theme_font_size_override("font_size", 11)
    settings_label.add_theme_color_override("font_color", Color(0.68, 0.79, 0.83))
    left.add_child(settings_label)
    _refresh_settings_label()

    if OS.get_name() != "Web":
        _add_menu_button(left, "退出游戏", func(): get_tree().quit(), false)

    var controls := Label.new()
    controls.text = "WASD  DRIVE     SPACE / S  BRAKE\nZ / C  SIGNALS     R  RESET VEHICLE"
    controls.add_theme_font_size_override("font_size", 10)
    controls.add_theme_color_override("font_color", Color(0.57, 0.69, 0.75))
    controls.position = Vector2(54, -64)
    controls.anchor_top = 1.0
    controls.anchor_bottom = 1.0
    add_child(controls)

    var edition := Label.new()
    edition.text = "ANDROID EDITION   •   30 FPS TARGET" if OS.has_feature("android") else "WEB / DESKTOP EDITION   •   240 FPS TARGET"
    edition.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    edition.add_theme_font_size_override("font_size", 12)
    edition.add_theme_color_override("font_color", Color(0.48, 0.76, 0.84))
    edition.anchor_left = 1.0
    edition.anchor_right = 1.0
    edition.offset_left = -360
    edition.offset_right = -42
    edition.offset_top = 34
    edition.offset_bottom = 60
    add_child(edition)

func _add_menu_button(parent: VBoxContainer, caption: String, action: Callable, primary: bool) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(360, 54 if primary else 48)
    button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    button.add_theme_font_size_override("font_size", 19 if primary else 16)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.025, 0.13, 0.18, 0.94) if primary else Color(0.018, 0.045, 0.062, 0.78)
    normal.border_width_left = 4
    normal.border_color = Color(0.12, 0.72, 0.86) if primary else Color(0.18, 0.34, 0.41)
    normal.set_content_margin_all(14)
    normal.set_corner_radius_all(3)
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.06, 0.25, 0.32, 0.98)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", hover)
    button.add_theme_color_override("font_color", Color(0.92, 0.97, 0.98))
    button.pressed.connect(action)
    parent.add_child(button)

func _refresh_settings_label() -> void:
    if settings_label != null:
        settings_label.text = "画质：%s    帧率上限：%d FPS" % ["极高" if selected_quality == "high" else "标准", fps_cap]

func _toggle_quality() -> void:
    selected_quality = "standard" if selected_quality == "high" else "high"
    _save_settings()
    _refresh_settings_label()

func _start_game() -> void:
    get_tree().change_scene_to_file("res://scenes/main.tscn")
