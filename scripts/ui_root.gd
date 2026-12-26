extends Control

const UI_SCALE: = 0.75

func _ready() -> void :
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void :
	scale = Vector2.ONE * UI_SCALE
	position = Vector2.ZERO
	size = get_viewport_rect().size / UI_SCALE
