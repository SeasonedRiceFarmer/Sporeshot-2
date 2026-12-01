@tool
class_name PixelStyleBox
extends StyleBox
## A 9-slice StyleBox for UI art drawn at 1x: the PNG is blown up by pixel_scale with crisp
## pixels (the edges keep their size, the middle stretches), so the art can be edited at
## its real size. The UI kit's styles in ui/kit/ use it.

@export var texture: Texture2D:
	set(value):
		texture = value
		emit_changed()
@export var margin := 4:  ## edge width in art pixels that doesn't stretch
	set(value):
		margin = value
		emit_changed()
@export var pixel_scale := 3:
	set(value):
		pixel_scale = value
		emit_changed()


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	var s := float(pixel_scale)
	var m := Vector2(margin, margin)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D(0.0, Vector2(s, s), 0.0, rect.position))
	RenderingServer.canvas_item_add_nine_patch(to_canvas_item, Rect2(Vector2.ZERO, (rect.size / s).round()),
		Rect2(Vector2.ZERO, texture.get_size()), texture.get_rid(), m, m)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D())
