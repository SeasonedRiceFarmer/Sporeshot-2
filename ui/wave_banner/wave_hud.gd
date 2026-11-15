@tool
extends Control
## Wave counter banner: "Wave 1 / 5" over "x 6".
##
## Place it like any other UI node, inside a CanvasLayer: pick a preset from
## the Anchor menu in the 2D toolbar (Top Right, Center Top, ...) or drag it.
## Ui Scale sets the size.
##
## This node is kept exactly the size of the banner on screen. When the banner
## widens or narrows to fit its text, it stays put on the side its Grow
## Direction points away from (the anchor presets set that for you), so a
## top-right banner stays against the right edge and a centred one stays centred.
##
## The art is drawn 1:1 and scaled up inside the
## Art child; the children are positioned by this script, so don't move them.
##
## From game code:
##   $WaveHUD.current_wave = 2
##   $WaveHUD.enemies_left -= 1

## Size: each art pixel becomes this many screen pixels.
@export_range(1, 8) var ui_scale := 3:
	set(value):
		ui_scale = value
		_refresh()
@export var current_wave := 1:
	set(value):
		current_wave = value
		_refresh()
@export var total_waves := 5:
	set(value):
		total_waves = value
		_refresh()
@export var enemies_left := 6:
	set(value):
		enemies_left = value
		_refresh()

# Sizes in art pixels; they match the banner art.
const MIN_TOP_WIDTH := 134
const MIN_TAB_WIDTH := 100
const ART_HEIGHT := 44
const TAB_TOP := 22        ## the tab tucks 3 rows under the top banner
const TOP_CENTER_Y := 12   ## middle row of the top banner's fill
const TAB_CENTER_Y := 10   ## middle row of the tab's visible fill
const END_PADDING := 14    ## kept clear at each end (chamfers, rivets, slants)
const TOP_ICON_GAP := 4
const TAB_ICON_GAP := 3
const TEXT_HALF_HEIGHT := 4  ## the font is 9 pixels tall

@onready var _art: Control = $Art
@onready var _top: NinePatchRect = $Art/TopBanner
@onready var _tab: NinePatchRect = $Art/BottomTab
@onready var _swords: TextureRect = $Art/TopBanner/SwordsIcon
@onready var _wave_label: Label = $Art/TopBanner/WaveLabel
@onready var _skull: TextureRect = $Art/BottomTab/SkullIcon
@onready var _enemy_label: Label = $Art/BottomTab/EnemyLabel


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	_wave_label.text = "Wave %d / %d" % [current_wave, total_waves]
	_enemy_label.text = "× %d" % enemies_left

	var tab_w := maxi(MIN_TAB_WIDTH, _row_width(_skull, _enemy_label, TAB_ICON_GAP) + 2 * END_PADDING)
	var top_w := maxi(MIN_TOP_WIDTH, _row_width(_swords, _wave_label, TOP_ICON_GAP) + 2 * END_PADDING)
	top_w = maxi(top_w, tab_w + (MIN_TOP_WIDTH - MIN_TAB_WIDTH))
	if (top_w - tab_w) % 2 == 1:
		tab_w += 1  # keep the tab centred on a whole pixel

	_top.position = Vector2.ZERO
	_top.size = Vector2(top_w, _top.texture.get_height())
	_tab.position = Vector2(floori((top_w - tab_w) / 2.0), TAB_TOP)
	_tab.size = Vector2(tab_w, _tab.texture.get_height())
	_place_row(_swords, _wave_label, TOP_ICON_GAP, top_w, TOP_CENTER_Y)
	_place_row(_skull, _enemy_label, TAB_ICON_GAP, tab_w, TAB_CENTER_Y)

	# The art scales up from this node's top-left corner; this node takes the
	# scaled size so anchors, dragging and containers all see the real banner.
	_art.position = Vector2.ZERO
	_art.size = Vector2(top_w, ART_HEIGHT)
	_art.scale = Vector2.ONE * ui_scale
	var screen_size := Vector2(top_w, ART_HEIGHT) * ui_scale
	custom_minimum_size = screen_size
	if not get_parent() is Container:  # a Container places and sizes us itself
		_resize_in_place(screen_size)


## Resizes this node, keeping fixed the side(s) Grow Direction points away from.
func _resize_in_place(new_size: Vector2) -> void:
	var pos := position
	var shrink := size - new_size
	for axis in 2:
		var grow: int = grow_horizontal if axis == 0 else grow_vertical
		if grow == GROW_DIRECTION_BEGIN:
			pos[axis] += shrink[axis]          # right/bottom edge stays put
		elif grow == GROW_DIRECTION_BOTH:
			pos[axis] += shrink[axis] / 2.0    # centre stays put
	# Size first: moving while smaller than custom_minimum_size would make
	# Godot grow the node itself as well, shifting it twice.
	size = new_size
	position = pos.floor()


func _row_width(icon: TextureRect, label: Label, gap: int) -> int:
	return icon.texture.get_width() + gap + ceili(label.get_minimum_size().x)


## Centres "icon gap label" across a banner piece, on whole pixels.
func _place_row(icon: TextureRect, label: Label, gap: int, width: int, center_y: int) -> void:
	var x := floori((width - _row_width(icon, label, gap)) / 2.0)
	icon.position = Vector2(x, center_y - floori(icon.texture.get_height() / 2.0))
	icon.size = icon.texture.get_size()
	label.position = Vector2(x + icon.texture.get_width() + gap, center_y - TEXT_HALF_HEIGHT)
	label.size = label.get_minimum_size()
