class_name LicensePage
extends CanvasLayer
## 隱私與授權頁：右上角連到隱私政策（App Store 規定 app 裡要找得到），下面是音效、音樂、字型、引擎的作者與授權。
## 清單照 docs/素材授權清單.md，兩邊要一起改。
## 內容很長，第一次打開才建。

const BG := Color("0b2531")   # 跟開局背景左半邊同色（look_split.gd 的第一套）
const CREAM := Color("f5e8d1")
const YELLOW := Color("ffca52")
const FONT_LICENSE_PATH := "res://assets/fonts/OFL.txt"
const ADMOB_LICENSE_PATH := "res://addons/admob/LICENSE"
const PRIVACY_URL := "https://domyweb.org/tools/zuoyou/privacy/"
const SIDE := 0.12    # 左右各留一成二，閃開瀏海

var scroll: ScrollContainer
var _font: Font
var _list: VBoxContainer


func build(font: Font) -> void:
	_font = font
	layer = 5
	visible = false
	var back := ColorRect.new()
	back.color = BG
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.anchor_left = SIDE
	column.anchor_right = 1.0 - SIDE
	column.offset_top = 20.0
	column.offset_bottom = -30.0
	column.add_theme_constant_override("separation", 12)
	add_child(column)

	var top := HBoxContainer.new()
	column.add_child(top)
	var close := _button("Back", "返回", 140.0)
	close.pressed.connect(hide)
	top.add_child(close)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var privacy := _button("Privacy", "隱私政策", 200.0)
	privacy.pressed.connect(func() -> void: OS.shell_open(PRIVACY_URL))
	top.add_child(privacy)

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)


func _button(node_name: String, text: String, width: float) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 76)
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", CREAM)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("1e3456")
	box.set_corner_radius_all(18)
	for style_name in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(style_name, box)
	return b


func open() -> void:
	if _list == null:
		_fill()
	scroll.scroll_vertical = 0
	show()


func _fill() -> void:
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_theme_constant_override("separation", 14)
	scroll.add_child(_list)

	_text("音效：Helton Yan", 28, YELLOW)
	_text("Pixel Combat，CC BY 4.0，調過音量\nhttps://heltonyan.itch.io/pixelcombat\nhttps://creativecommons.org/licenses/by/4.0/", 22, CREAM)
	_text("音樂：alkakrab", 28, YELLOW)
	_text("https://alkakrab.itch.io/", 22, CREAM)
	_text("字型：Noto Sans TC", 28, YELLOW)
	_text("SIL Open Font License 1.1，只留下遊戲用得到的字", 22, CREAM)
	_text(FileAccess.get_file_as_string(FONT_LICENSE_PATH), 18, CREAM)
	_text("Godot AdMob Plugin：Poing Studios", 28, YELLOW)
	_text(FileAccess.get_file_as_string(ADMOB_LICENSE_PATH), 18, CREAM)
	_text("遊戲引擎：Godot Engine", 28, YELLOW)
	_text(Engine.get_license_text(), 18, CREAM)
	_text("Godot 用到的第三方元件", 28, YELLOW)
	for component in Engine.get_copyright_info():
		var lines := PackedStringArray([component["name"]])
		for part: Dictionary in component["parts"]:
			for holder: String in part["copyright"]:
				lines.append("© " + holder)
			lines.append("License: " + part["license"])
		_text("\n".join(lines), 18, CREAM)
	var licenses := Engine.get_license_info()
	for license_name: String in licenses:
		_text("%s\n\n%s" % [license_name, licenses[license_name]], 18, CREAM)


func _text(text: String, font_size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	_list.add_child(l)
