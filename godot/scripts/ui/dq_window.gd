extends RefCounted
class_name DQWindow

static func apply(panel: Control, alpha: float = 0.97) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.063, 0.063, 0.125, alpha)
	style.border_color = Color.WHITE
	style.set_border_width_all(2)
	style.set_corner_radius_all(0)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", style)
	panel.add_theme_color_override("font_color", Color.WHITE)
	panel.add_theme_color_override("font_pressed_color", Color.WHITE)
	panel.add_theme_color_override("font_hover_color", Color.WHITE)

static func box(parent: Node, rect: Rect2 = Rect2(), alpha: float = 0.97) -> PanelContainer:
	var panel := PanelContainer.new()
	apply(panel, alpha)
	if rect.size != Vector2.ZERO:
		panel.position = rect.position
		panel.size = rect.size
	parent.add_child(panel)
	return panel
