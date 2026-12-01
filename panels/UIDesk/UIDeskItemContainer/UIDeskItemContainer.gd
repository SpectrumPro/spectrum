# Copyright (c) Liam Sherwin. All rights reserved.
# This file is part of the Spectrum Lighting Engine.
# Licensed under the GPL v3.0 or later. See the LICENSE.md file for details.

class_name UIDeskItemContainer extends UIComponent
## Acts as a container for setting the position and size of a UIPanel shown on a UIDesk


## Emitted when the UIPanel shown changes
signal panel_changed(panel: UIPanel)

## Emitted when the z_index changes
signal z_index_changed(z_index: int)

## Emitted when the auto z index state changes
signal auto_z_index_changed(auto_z_index: bool)

## Emitted when the top anchor is changed
signal anchor_top_changed(anchor_top: float)

## Emitted when the left anchor is changed
signal anchor_left_changed(anchor_left: float)

## Emitted when the right anchor is changed
signal anchor_right_changed(anchor_right: float)

## Emitted when the bottom anchor is changed
signal anchor_bottom_changed(anchor_bottom: float)

## Emitted when the lock transform state is changed
signal lock_transform_changed(lock_transform: bool)


## Background color when selected
const SELECTED_COLOR: Color = ThemeManager.Colors.Selections.SelectedGray

## Border color when selected
const SELECTED_BORDER_COLOR: Color = ThemeManager.Colors.Selections.Selected


## The label node that displays the position and size of this item
@onready var _transform_label: Label = %TransformLabel

## The TextureRect shown when transform lock is enabled
@onready var _transform_lock_icon: TextureRect = %TransformLockIcon

## The Background Panel
@onready var _background: Panel = %Background

## The Container for all the handles
@onready var _handles_container: Control = %HandleContainer


## Stores the raw, un-snapped position of this container. Used to avoid issues when dragging
var _raw_position: Vector2 = position

## Stores the raw, un-snapped size of this container. Used to avoid issues when dragging
var _raw_size: Vector2 = size

## Target size of this container, used when animating
var _target_size: Vector2 = size

## Target position of this container, used when animating
var _target_position: Vector2 = position

## The snapping distance of this container
var _snapping_distance: Vector2 = Vector2(20, 20)

## UIPanel displayed inside this container
var _panel: UIPanel = null

## If true, this container will be automaticaly moved to the front when its position or size is changed
var _auto_z_index: bool = true

## If true, moving or resizing this container via the mouse will be disabled
var _lock_transform: bool = false

## True if this container is selected
var _is_selected: bool = false

## True when the transform of this container has been changed via a mouse action
## Used to ignore the following mouse buton released event to avoid opening setting after transform
var _transform_changed_via_mouse_movement: bool = false

## If true, the next resized signal will be ignored.
## Used to avoid feeback loop when animating position
var _ignore_next_resize_signal: bool = false

## The UIDesk that is the parent of this container
var _parent_desk: UIDesk

## The StyleBox for the Background node
var _background_stylebox: StyleBoxFlat

## The orignal background color of the Background panel, used as a default when not selected
var _orignal_background_color: Color 

## The orignal border color of the Background panel, used as a default when not selected
var _orignal_border_color: Color 

## SignalGroup for the parent UIDesk
var _parent_connections: SignalGroup = SignalGroup.new([
	_on_parent_edit_mode_toggled,
	_on_parent_snapping_distance_changed,
]).set_prefix("_on_parent_")

## SignalGroup for the UIPanel
var _panel_connections: SignalGroup = SignalGroup.new([
	_on_panel_request_move,
	_on_panel_request_resize,
]).set_prefix("_on_panel_")


## init
func _init(p_uuid: String = UUID.v4(), ...p_args: Array[Variant]) -> void:
	super._init(p_uuid, p_args)
	_set_class_name("UIDeskItemContainer")
	set_uname("UIDeskItemContainer")
	
	_settings.register_setting("UIPanel", Data.Type.PACKEDSCENE, set_panel, get_panel, [panel_changed]).\
		set_sub_type(Data.Sub.Type.PACKEDSCENE_UIPANEL)
	
	_settings.register_setting("ZIndex", Data.Type.INT, set_container_z_index, get_container_z_index, [z_index_changed]).\
		set_min_max(0, INF)
	
	_settings.register_setting("AutoZIndex", Data.Type.BOOL, set_auto_z_index, get_auto_z_index, [auto_z_index_changed])
	_settings.register_setting("AnchorTop", Data.Type.FLOAT, set_anchor_top, get_anchor_top, [anchor_top_changed])
	_settings.register_setting("AnchorLeft", Data.Type.FLOAT, set_anchor_left, get_anchor_left, [anchor_left_changed])
	_settings.register_setting("AnchorRight", Data.Type.FLOAT, set_anchor_right, get_anchor_right, [anchor_right_changed])
	_settings.register_setting("AnchorBottom", Data.Type.FLOAT, set_anchor_bottom, get_anchor_bottom, [anchor_bottom_changed])
	_settings.register_setting("LockTransform", Data.Type.BOOL, set_lock_transform, get_lock_transform, [lock_transform_changed])
	
	_settings.add_primary_module("UIPanel")
	_settings.set_sort_module("UIPanel")


## Ready
func _ready() -> void:
	_background_stylebox = _background.get_theme_stylebox("panel").duplicate()
	_background.add_theme_stylebox_override("panel", _background_stylebox)
	_transform_label.set_label_settings(_transform_label.get_label_settings().duplicate())
	
	_orignal_background_color = _background_stylebox.bg_color
	_orignal_border_color = _background_stylebox.border_color
	
	set_process(false)
	_parent_desk = get_parent_object()
	_parent_connections.connect_object(_parent_desk)
	
	_on_parent_edit_mode_toggled(_parent_desk.get_edit_mode())
	_on_parent_snapping_distance_changed(_parent_desk.get_snapping_distance())
	
	await get_tree().process_frame
	_set_anchors_to_current_size()
	_update_transform_label()


## process
func _process(delta: float) -> void:
	var pos_speed: float = max(position.distance_to(_target_position) / ThemeManager.Constants.Times.DeskItemMoveTime, 10)
	var size_speed: float = max(size.distance_to(_target_size) / ThemeManager.Constants.Times.DeskItemMoveTime, 10)
	
	_ignore_next_resize_signal = true
	
	position = position.move_toward(_target_position, pos_speed * delta)
	size = size.move_toward(_target_size, size_speed * delta)
	
	if position.is_equal_approx(_target_position) and size.is_equal_approx(_target_size):
		_ignore_next_resize_signal = false
		
		anchor_top_changed.emit(get_anchor_top())
		anchor_left_changed.emit(get_anchor_left())
		anchor_right_changed.emit(get_anchor_right())
		anchor_bottom_changed.emit(get_anchor_bottom())
		
		_set_virt_sizes_to_real()
		set_process(false)
	
	_set_anchors_to_current_size()
	_update_transform_label()


## Sets the UIPanel shown in this container
func set_panel(p_panel: UIPanel) -> void:
	if is_instance_valid(_panel):
		_panel_connections.disconnect_object(_panel)
		remove_child(_panel)
		_panel.delete()
	
	if is_instance_valid(p_panel) and p_panel._set_parent(self):
		_panel_connections.connect_object(p_panel)
		add_child(p_panel)
		move_child(p_panel, 0)
	else:
		p_panel = null
	
	_panel = p_panel
	panel_changed.emit(_panel)


## Sets the Z Index of this container
func set_container_z_index(p_z_index: int) -> void:
	_parent_desk.set_container_z_index(self, p_z_index)
	z_index_changed.emit(get_index())


## Sets the auto z index state
## If true, this container will be automaticaly moved to the front when its position or size is changed
func set_auto_z_index(p_auto_z_index: bool) -> void:
	_auto_z_index = p_auto_z_index
	auto_z_index_changed.emit(_auto_z_index)


## Sets the SIDE_TOP anchor as a 0-100 percent
func set_anchor_top(p_anchor: float) -> void:
	set_anchor(SIDE_TOP, p_anchor / 100, true, true)
	
	_set_virt_sizes_to_real()
	queue(_update_transform_label)
	anchor_top_changed.emit(get_anchor_top())


## Sets the SIDE_LEFT anchor as a 0-100 percent
func set_anchor_left(p_anchor: float) -> void:
	set_anchor(SIDE_LEFT, p_anchor / 100, true, true)
	
	_set_virt_sizes_to_real()
	queue(_update_transform_label)
	anchor_left_changed.emit(get_anchor_left())


## Sets the SIDE_RIGHT anchor as a 0-100 percent
func set_anchor_right(p_anchor: float) -> void:
	set_anchor(SIDE_RIGHT, p_anchor / 100, true, true)
	
	_set_virt_sizes_to_real()
	queue(_update_transform_label)
	anchor_right_changed.emit(get_anchor_right())


## Sets the SIDE_BOTTOM anchor as a 0-100 percent
func set_anchor_bottom(p_anchor: float) -> void:
	set_anchor(SIDE_BOTTOM, p_anchor / 100, true, true)
	
	_set_virt_sizes_to_real()
	queue(_update_transform_label)
	anchor_bottom_changed.emit(get_anchor_bottom())


## Sets the lock transformstate
## When enabled moving or resizing this container via the mouse is disabled
func set_lock_transform(p_lock_transform: bool) -> void:
	_lock_transform = p_lock_transform
	
	_transform_lock_icon.set_visible(_lock_transform)
	_transform_label.set_visible(not _lock_transform)
	
	lock_transform_changed.emit(_lock_transform)


## Returns the UIPanel shown in this container
func get_panel() -> UIPanel:
	return _panel


## Returns the Z index of this container
func get_container_z_index() -> int:
	return get_index()


## Returns the auto z index state
func get_auto_z_index() -> bool:
	return _auto_z_index


## Returns the top anchor of this container as a 0-100 percent
func get_anchor_top() -> float:
	return snappedf(get_anchor(SIDE_TOP) * 100, 0.01)


## Returns the left anchor of this container as a 0-100 percent
func get_anchor_left() -> float:
	return snappedf(get_anchor(SIDE_LEFT) * 100, 0.01)


## Returns the right anchor of this container as a 0-100 percent
func get_anchor_right() -> float:
	return snappedf(get_anchor(SIDE_RIGHT) * 100, 0.01)


## Returns the bottom anchor of this container as a 0-100 percent
func get_anchor_bottom() -> float:
	return snappedf(get_anchor(SIDE_BOTTOM) * 100, 0.01)


## Returns the lock transform state
func get_lock_transform() -> bool:
	return _lock_transform


## Returns true if this container is selected
func is_selected() -> bool:
	return _is_selected


## Sets the selection state of this item.
## Only to be called by UIDesk to handle set_container_selected
func _set_selected(p_is_selected: bool) -> void:
	_is_selected = p_is_selected
	
	var new_bg_color: Color = _orignal_background_color
	var new_border_color: Color = _orignal_border_color
	
	if _is_selected:
		new_bg_color = SELECTED_COLOR
		new_border_color = SELECTED_BORDER_COLOR
	
	Interface.fade_property(_background_stylebox, "bg_color", new_bg_color)
	Interface.fade_property(_background_stylebox, "border_color", new_border_color)


## Sets the selected state of this container, deselecting other containers in the parent
func _set_selected_with_deselect(p_selected: bool) -> void:
	if p_selected == _is_selected:
		return
	
	if not Input.is_key_pressed(KEY_SHIFT) and _parent_desk.get_num_selected(): 
		_parent_desk.deselect_all()
	
	_parent_desk.set_container_selected(self, p_selected)


## Sets the z index of this container
func _set_z_index(p_z_index: int) -> void:
	z_index_changed.emit(p_z_index) 


## Sets anchor ratio to the size.
## Allows the container to resize dynamically to fit the parent
func _set_anchors_to_current_size():
	var parent_rect = get_parent().get_rect()
	if parent_rect.size.x == 0 or parent_rect.size.y == 0:
		return
	
	var anchor_left_ratio = position.x / parent_rect.size.x
	var anchor_top_ratio = position.y / parent_rect.size.y
	var anchor_right_ratio = (position.x + size.x) / parent_rect.size.x
	var anchor_bottom_ratio = (position.y + size.y) / parent_rect.size.y
	
	set_anchor(SIDE_LEFT, anchor_left_ratio)
	set_anchor(SIDE_TOP, anchor_top_ratio)
	set_anchor(SIDE_RIGHT, anchor_right_ratio)
	set_anchor(SIDE_BOTTOM, anchor_bottom_ratio)


## Sets the virtual raw and targer sizes to the current real size of this container
func _set_virt_sizes_to_real() -> void:
	_set_raw_size_to_real()
	_target_position = position
	_target_size = size


## Sets the raw transform values to the real transform values
func _set_raw_size_to_real() -> void:
	_raw_position = position
	_raw_size = size


## Updates the TransformLabel to show the current position and size
func _update_transform_label() -> void:
	_transform_label.set_text(
		"L: %.1f R: %.1f\nT: %.1f B: %.1f" % [
			get_anchor_left(), 
			get_anchor_right(),
			get_anchor_top(), 
			get_anchor_bottom(),
		]
	)



## Sets the process state to true if a new transform is needed
## If p_is_gui_callback == true. GUI select actions will happen if transform is changed
func _process_transform_if_needed(p_is_gui_callback: bool = false) -> void:
	if (not position.is_equal_approx(_target_position)) or (not size.is_equal_approx(_target_size)):
		set_process(true)
		
		if p_is_gui_callback:
			_transform_changed_via_mouse_movement = true
			_set_selected_with_deselect(true)


## Changes the position of this container by a Vector2 realtive
## If p_is_gui_callback == true. GUI select actions will happen if transform is changed
func _update_position_by_realtive(p_realtive: Vector2, p_is_gui_callback: bool = false) -> void:
	if _lock_transform:
		return
	
	_raw_position += p_realtive
	_raw_position = _raw_position.abs()
	
	_target_position = _raw_position.snapped(_snapping_distance)
	_process_transform_if_needed(p_is_gui_callback)
	
	if _auto_z_index:
		_parent_desk.move_container_to_front(self)


## Changes the size of this container by a Vector2 realtive 
## If p_is_gui_callback == true. GUI select actions will happen if transform is changed
func _update_size_by_relative(p_relative: Vector2, p_is_gui_callback: bool = false) -> void:
	if _lock_transform:
		return
	
	_raw_size += p_relative
	_raw_size = _raw_size.abs()
	
	_target_size = _raw_size.snapped(_snapping_distance).clamp(_snapping_distance, Vector2.INF)
	_process_transform_if_needed(p_is_gui_callback)
	
	if _auto_z_index:
		_parent_desk.move_container_to_front(self)


## Handles a position change by a realtive factor from a GUI element
## TODO: If mutiple containers are selected. All will be moved by the same factor
func _handle_position_change_from_gui(p_relative: Vector2) -> void:
	_update_position_by_realtive(p_relative, true)


## Handles a size change by a realtive factor from a GUI element
## TODO: If mutiple containers are selected. All will be resized by the same factor
func _handle_size_change_from_gui(p_relative: Vector2) -> void:
	_update_size_by_relative(p_relative, true)


## Called when edit mode is changed on the parent UIDesk
func _on_parent_edit_mode_toggled(p_edit_mode: bool) -> void:
	Interface.set_visible_and_fade(_handles_container, p_edit_mode)


## Called when the snapping distance is changed on the parent UIDesk
func _on_parent_snapping_distance_changed(p_snapping_distance: Vector2) -> void:
	_snapping_distance = p_snapping_distance


## Called for all GUI inputs on the background panel
func _on_background_gui_input(p_event: InputEvent) -> void:
	if p_event is InputEventMouseButton:
		_handle_background_mouse_button(p_event)
	
	if p_event is InputEventMouseMotion:
		_handle_background_mouse_motion(p_event)


## Handles an InputEventMouseButton event on the background panel
func _handle_background_mouse_button(p_event: InputEventMouseButton):
	if _transform_changed_via_mouse_movement:
		_transform_changed_via_mouse_movement = false
		return
	
	match p_event.button_index:
		MOUSE_BUTTON_LEFT when p_event.is_released():
			_set_selected_with_deselect(not _is_selected)
			_set_raw_size_to_real()
			
		MOUSE_BUTTON_RIGHT when p_event.is_released(): 
			Popups.USettingsManager(self, get_settings())
			_set_raw_size_to_real()


## Handles an InputEventMouseMotion event on the background panel
func _handle_background_mouse_motion(p_event: InputEventMouseMotion) -> void:
	match p_event.button_mask:
		MOUSE_BUTTON_MASK_LEFT:
			_handle_position_change_from_gui(p_event.relative)
		MOUSE_BUTTON_MASK_RIGHT:
			_handle_size_change_from_gui(p_event.relative)


## Called for all GUI inputs on the handle
func _on_br_handle_gui_input(p_event: InputEvent) -> void:
	if p_event is InputEventMouseMotion and p_event.button_mask == MOUSE_BUTTON_MASK_LEFT:
		_handle_size_change_from_gui(p_event.relative)


## Called when the UIPanel requests a resize
func _on_panel_request_resize(p_by: Vector2) -> void:
	_handle_size_change_from_gui(p_by)


## Called when the UIPanel requests a move
func _on_panel_request_move(p_by: Vector2) -> void:
	_handle_position_change_from_gui(p_by)


## Called when this container is resized
func _on_resized() -> void:
	if _ignore_next_resize_signal:
		_ignore_next_resize_signal = false
		return
	
	_set_virt_sizes_to_real()


## Saves the state of this item for restoration later
func serialize(p_flags: Data.SerializationFlags = Data.SerializationFlags.NONE) -> Dictionary:
	return super.serialize(p_flags).merged({
		"serialized_panel": _panel.serialize(p_flags) if _panel else {},
		"z_index": get_index(),
		"auto_z_index": _auto_z_index,
		"anchor_top": get_anchor_top(),
		"anchor_left": get_anchor_left(),
		"anchor_right": get_anchor_right(),
		"anchor_bottom": get_anchor_bottom(),
		"lock_transform": get_lock_transform()
	})


## Deserializes data either read from disk or returned by serialize().
func deserialize(p_serialized_data: Dictionary, p_flags: Data.SerializationFlags = Data.SerializationFlags.NONE) -> void:
	super.deserialize(p_serialized_data, p_flags)
	
	var serialized_panel: Dictionary = type_convert(p_serialized_data.get("serialized_panel", []), TYPE_DICTIONARY)
	var panel_class: String = type_convert(serialized_panel.get("class_name", []), TYPE_STRING)
	var panel: UIPanel = UIDB.instance_panel(panel_class)
	
	if is_instance_valid(panel):
		set_panel(panel)
		
		if not panel.is_node_ready():
			await panel.ready
		
		panel.deserialize(serialized_panel, p_flags)
	
	var z_index: int = type_convert(p_serialized_data.get("z_index", get_index()), TYPE_INT)
	var auto_z_index: bool = type_convert(p_serialized_data.get("auto_z_index", _auto_z_index), TYPE_BOOL)
	var lock_transform: bool = type_convert(p_serialized_data.get("lock_transform", _lock_transform), TYPE_BOOL)
	
	set_container_z_index(z_index)
	set_auto_z_index(auto_z_index)
	set_lock_transform(lock_transform)
	
	set_anchor_top(type_convert(p_serialized_data.get("anchor_top", get_anchor_top()), TYPE_FLOAT))
	set_anchor_left(type_convert(p_serialized_data.get("anchor_left", get_anchor_left()), TYPE_FLOAT))
	set_anchor_right(type_convert(p_serialized_data.get("anchor_right", get_anchor_right()), TYPE_FLOAT))
	set_anchor_bottom(type_convert(p_serialized_data.get("anchor_bottom", get_anchor_bottom()), TYPE_FLOAT))
	
	set_offset(SIDE_TOP, 0)
	set_offset(SIDE_LEFT, 0)
	set_offset(SIDE_RIGHT, 0)
	set_offset(SIDE_BOTTOM, 0)
	
