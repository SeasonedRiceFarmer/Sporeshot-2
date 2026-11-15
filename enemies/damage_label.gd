class_name DamageLabel
extends Label
# The damage number shown over enemies and the player: white -> yellow -> orange -> red as it climbs.

const FONT := preload("res://ui/wave_banner/font/wave_font.fnt")
const COLORS := [Color.WHITE, Color("ffd23a"), Color("ff8a2a"), Color("ff3a2a")]
const RED_AT := 120.0  ## damage at which the number is fully red


## Adds a damage number to parent, centred on offset (e.g. just above the head).
static func create(parent: Node, offset: Vector2) -> DamageLabel:
	var l := DamageLabel.new()
	l.name = "DamageLabel"
	var settings := LabelSettings.new()
	settings.font = FONT
	settings.shadow_color = Color("1a1326")
	settings.shadow_offset = Vector2(1, 1)
	l.label_settings = settings
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(48, 12)
	l.position = offset - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.z_index = 40
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.set_damage(0.0, false)
	return l


func set_damage(value: float, pop := true) -> void:
	text = str(roundi(value))
	var k := clampf(value / RED_AT, 0.0, 1.0) * (COLORS.size() - 1)
	var i := mini(int(k), COLORS.size() - 2)
	modulate = COLORS[i].lerp(COLORS[i + 1], k - i)
	if pop:
		scale = Vector2(1.9, 1.9)
		var t := create_tween()
		t.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
