# Copyright (c) Liam Sherwin. All rights reserved.
# This file is part of the Spectrum Lighting Engine.
# Licensed under the GPL v3.0 or later. See the LICENSE.md file for details.

class_name UIDesk extends UIPanel
## UIDesk display Panels in a customisable arrangement, that resized with the window


## Emitted when containers are added to this desk
signal containers_added(containers: Array)

## Emitted when containers are removed from this desk
signal containers_removed(containers: Array)

## Emitted when the snapping distance is changed. Vector2.ZERO when snapping is disabled.
## Snapping distance is realtive to the size of the desk. And a fraction of GridSize2
signal snapping_distance_changed(snapping_distance: Vector2)

## Emitted when the GridSize is changed
signal grid_size_changed(grid_size: GridSize)

## Emitted when snapping is enabled or disabled
signal snapping_enabled(snapping_enabled: bool)


## Enum for GridSize
enum GridSize {
	SMALL = 26,
	MEDIUM = 10,
	LARGE = 6
}


## Stores the PackedScene for creating UIDeskItemContainers
const CONTAINER_PACKED_SCENE: PackedScene = preload("uid://cebqk3au5iwx0")


## The DeletePanel Button
@onready var _delete_panel_button: Button = %DeleteContainer

## The DuplicatePanel Button
@onready var _duplicate_panel_button: Button = %DuplicateContainer

## The EditContainer Button
@onready var _edit_container_button: Button = %EditContainer

## The SelectBox node
@onready var _select_box: SelectBox = %SelectBox

## The container used for holding the panels
@onready var _container_node: DrawGrid = %ItemContainer

## The Panel used for the aera indicator
@onready var _area_indicator: Panel = %AeraIndicator


## Stapping enabled state
var _snapping_enabled: bool = true

## Stores snapping distance in pixels
var _snapping_distance: Vector2 = Vector2(80, 80)

## The current GridSize
var _grid_size: GridSize = GridSize.MEDIUM

## Set to store all UIDeskItemContainers in this UIDesk
var _containers: Set = Set.new(TYPE_OBJECT)

## Set to store all selected UIDeskItemContainers 
var _selected_containers: Set = Set.new(TYPE_OBJECT)

## The position of the most recently deleted container
## Stored so a newley added container shows in its place
var _just_deleted_pos: Vector2 = Vector2.ZERO

## The size of the most recently deleted panel
## Stored to a newley added contained shows in its place
var _just_deleted_size: Vector2 = Vector2(100, 100)

## Target position for the AeraIndicator to be animated towards
var _aera_indicator_target: Rect2 = Rect2()

## True if mouse selection was just used
## Stored so the following mouse button UP event can be handled differently
var _used_mouse_select: bool = false

## SignalGroup for all UIDeskItemContainers
var _container_connections: SignalGroup = SignalGroup.new([
	_on_container_delete_requested
])
 
## init
func _init(p_uuid: String = UUID.v4(), ...p_args: Array[Variant]) -> void:
	super._init(p_uuid, p_args)
	_set_class_name("UIDesk")
	
	_settings.register_setting("GridSize", Data.Type.ENUM, set_grid_size, get_grid_size, [grid_size_changed]).set_enum_dict(GridSize)
	_settings.register_setting("SnappingEnabled", Data.Type.BOOL, set_snapping_enabled, get_snapping_enabled, [snapping_enabled])
	
	_settings.add_child_manager("Containers", ChildManager.new(
		self,
		create_container,
		add_container,
		add_containers,
		remove_container,
		remove_containers,
		duplicate_contaner,
		duplicate_containers,
		get_containers,
		containers_added,
		containers_removed,
		UIBase,
		UIDeskItemContainer,
		ChildManager.ChildType.EXCLUSIVE
	))


## process
func _process(delta: float) -> void:
	var pos_speed: float = max(_area_indicator.position.distance_to(_aera_indicator_target.position) / ThemeManager.Constants.Times.DeskAreaMoveTime, 0.1)
	var size_speed: float = max(_area_indicator.size.distance_to(_aera_indicator_target.size) / ThemeManager.Constants.Times.DeskAreaMoveTime, 0.1)
	
	_area_indicator.position = _area_indicator.position.move_toward(_aera_indicator_target.position, pos_speed * delta)
	_area_indicator.size = _area_indicator.size.move_toward(_aera_indicator_target.size, size_speed * delta)
	
	if _area_indicator.position == _aera_indicator_target.position and _area_indicator.size == _aera_indicator_target.size:
		set_process(false)


## Adds and returns a new container
## _p_class is currrntly ignored, and only added for ChildManager compatibility
func create_container(_p_class: String = "") -> UIDeskItemContainer:
	var new_container: UIDeskItemContainer = CONTAINER_PACKED_SCENE.instantiate()
	
	if add_container(new_container):
		return new_container
	else:
		return null


## Adds a pre-existing container, returns true if it was added
func add_container(p_container: UIDeskItemContainer, p_no_signal: bool = false) -> bool:
	if _containers.has(p_container) or not p_container._set_parent(self):
		return false
	
	_container_connections.connect_object(p_container, true)
	
	_containers.add(p_container)
	_container_node.add_child(p_container)
	
	p_container.hide()
	Interface.show_and_fade(p_container)
	
	if not p_no_signal:
		containers_added.emit([p_container])
	
	return true


## Adds mutiple pre-existing containers
func add_containers(p_containers: Array, p_no_signal: bool = false) -> void:
	var just_added_containers: Array
	
	for container: Variant in p_containers:
		if container is UIDeskItemContainer:
			if add_container(container, true):
				just_added_containers.append(container)
	
	if not p_no_signal:
		containers_added.emit(just_added_containers)


## Removes the given container from this desk, returns true if it was removed
func remove_container(p_container: UIDeskItemContainer, p_no_signal: bool = false) -> bool:
	if not _containers.has(p_container):
		return false
	
	_container_connections.disconnect_object(p_container, true)
	set_container_selected(p_container, false)
	
	_just_deleted_pos = p_container.get_position()
	_just_deleted_size = p_container.get_size()
	
	_container_node.remove_child(p_container)
	_containers.remove(p_container)
	
	p_container._set_parent(null)
	p_container.queue_free()
	
	if not p_no_signal:
		containers_removed.emit([p_container])
	
	if not p_container.is_delete_requested():
		p_container.delete()
	
	return true


## Removes mutiple pre-existing containers
func remove_containers(p_containers: Array, p_no_signal: bool = false) -> void:
	var just_removed_containers: Array
	
	for container: Variant in p_containers:
		if container is UIDeskItemContainer:
			if remove_container(container, true):
				just_removed_containers.append(container)
	
	if not p_no_signal:
		containers_removed.emit(just_removed_containers)


## Duplicated and adds a copy of the given container
func duplicate_contaner(p_container: UIDeskItemContainer, p_no_signal: bool = false) -> UIDeskItemContainer:
	var new_container: UIDeskItemContainer = create_container()
	
	(func ():
		if not new_container.is_node_ready():
			await new_container.ready
			
		new_container.deserialize(p_container.serialize(Data.SerializationFlags.NO_UUID))
	).call_deferred()
	
	return new_container


## Duplicates and adds a copy of the given containers
func duplicate_containers(p_containers: Array, p_no_signal: bool = false) -> void:
	var just_added_containers: Array
	
	for container: UIDeskItemContainer in p_containers:
		if container is UIDeskItemContainer:
			just_added_containers.append(duplicate_contaner(container, true))
	
	if not p_no_signal:
		containers_added.emit(just_added_containers)


## Deselects all the panels in this desk
func deselect_all() -> void:
	if not _selected_containers.size():
		return
	
	for container: UIDeskItemContainer in _selected_containers.get_as_array():
		container._set_selected(false)
	
	_selected_containers.clear()
	queue(_update_buttons)


## Moves the given container to the front
func move_container_to_front(p_container: UIDeskItemContainer) -> void:
	set_container_z_index(p_container, _containers.size())


## Selects an individual panel
func set_container_selected(p_container: UIDeskItemContainer, p_selected: bool) -> void:
	if not _containers.has(p_container):
		return
	
	p_container._set_selected(p_selected)
	_selected_containers.remove(p_container)
	
	if p_selected:
		_selected_containers.add(p_container)
	
	queue(_update_buttons)


## Sets the z index of the given container
func set_container_z_index(p_container: UIDeskItemContainer, p_z_index: int) -> void:
	if not _containers.has(p_container):
		return
	
	p_z_index = clampi(p_z_index, 0, _container_node.get_child_count() - 1)
	var switching_with: UIDeskItemContainer = _container_node.get_child(p_z_index)
	
	_container_node.move_child(p_container, p_z_index)
	switching_with._set_z_index(switching_with.get_index())


## Sets the GridSize
func set_grid_size(p_grid_size: GridSize) -> void:
	if p_grid_size == _grid_size or p_grid_size <= 0:
		return
	
	_grid_size = p_grid_size
	_update_snapping_size()
	
	grid_size_changed.emit(_grid_size)


## Sets whether snapping is enabled in this desk
func set_snapping_enabled(p_enabled: bool) -> void:
	_snapping_enabled = p_enabled
	_container_node.set_show_grid(_snapping_enabled)
	
	snapping_distance_changed.emit(_snapping_distance if _snapping_enabled else Vector2.ZERO)
	snapping_enabled.emit(_snapping_enabled)


## Returns the GridSize
func get_grid_size() -> GridSize:
	return _grid_size


## Returns the snapping enabled state
func get_snapping_enabled() -> bool:
	return _snapping_enabled


## Returns the snapping distance in pixels
func get_snapping_distance() -> Vector2:
	return _snapping_distance


## Returns all containers in this desk
func get_containers() -> Array[UIDeskItemContainer]:
	var result: Array[UIDeskItemContainer]
	result.assign(_containers.get_as_array())
	
	return result


## Returns all selected containers
func get_selected() -> Array[UIDeskItemContainer]:
	var result: Array[UIDeskItemContainer]
	result.assign(_selected_containers.get_as_array())
	
	return result


## Returns the number of selected items
func get_num_selected() -> int:
	return _selected_containers.size()


## Gets the area of a preset zone from a position
func get_preset_area_size(p_position: Vector2) -> Rect2i:
	var width: int = _container_node.size.x
	var height: int = _container_node.size.y
	
	var third_w: int = width / 3
	var third_h: int = height / 3
	var half_w: int = width / 2
	var half_h: int = height / 2
	
	var location: Vector2i = Vector2i(
		int(clamp(floor(p_position.x / third_w), 0, 2)),
		int(clamp(floor(p_position.y / third_h), 0, 2))
	)

	match location:
		Vector2i(0, 0):
			return Rect2i(0, 0, half_w, half_h) # top-left
		Vector2i(2, 0):
			return Rect2i(half_w, 0, half_w, half_h) # top-right
		Vector2i(0, 2):
			return Rect2i(0, half_h, half_w, half_h) # bottom-left
		Vector2i(2, 2):
			return Rect2i(half_w, half_h, half_w, half_h) # bottom-right
		
		Vector2i(1, 0):
			return Rect2i(0, 0, width, half_h) # top
		Vector2i(1, 2):
			return Rect2i(0, half_h, width, half_h) # bottom
		Vector2i(0, 1):
			return Rect2i(0, 0, half_w, height) # left
		Vector2i(2, 1):
			return Rect2i(half_w, 0, half_w, height) # right
		
		_:
			return Rect2i(0, 0, width, height) # full


## Returns true if any containers are selected
func is_any_selected() -> bool:
	return bool(_selected_containers.size())


## Updates the snapping size to match the container size
func _update_snapping_size() -> void:
	_snapping_distance = _container_node.size / _grid_size
	
	_container_node.set_grid_size(_snapping_distance)
	_select_box.snapping_distance = _snapping_distance
	
	snapping_distance_changed.emit(_snapping_distance)


## Updates disabled state of menue bar buttons
func _update_buttons() -> void:
	var has_selection: bool = is_any_selected()
	
	_delete_panel_button.set_disabled(not has_selection)
	_duplicate_panel_button.set_disabled(not has_selection)
	_edit_container_button.set_disabled(not has_selection)


## Updates the position of the aera indicator
func _update_aera_indicator(p_position: Vector2) -> void:
	_aera_indicator_target = get_preset_area_size(p_position)
	set_process(true)


## Called when delete_requsted is called in a child container
func _on_container_delete_requested(p_container: UIDeskItemContainer) -> void:
	remove_container(p_container)


## Called when the container receives an input event. Handles selection and object picker display.
func _on_container_gui_input(p_event: InputEvent) -> void:
	if p_event is InputEventMouseButton:
		match p_event.button_index:
			MOUSE_BUTTON_LEFT when p_event.is_pressed() and _edit_mode:
				deselect_all()
			MOUSE_BUTTON_LEFT when p_event.is_released():
				_handle_mouse_button_left_up(p_event)
	
	if p_event is InputEventMouseMotion:
		_update_aera_indicator(p_event.position)


## Handles a InputEventMouseButton is_released event
func _handle_mouse_button_left_up(p_event: InputEventMouseButton) -> void:
	if _used_mouse_select:
		_used_mouse_select = false
	else:
		var area_rect: Rect2i = get_preset_area_size(p_event.position)
		
		Popups.PanelSelector(self).then(func (p_panel_class: String):
			var new_container: UIDeskItemContainer = create_container()
		
			new_container.set_panel(UIDB.instance_panel(p_panel_class))
			new_container.set_position(area_rect.position)
			new_container.set_size(area_rect.size)
		)


## Called when the select box starts
func _on_select_box_pressed() -> void:
	_used_mouse_select = true
	Interface.fade_and_hide(_area_indicator)


## Called when the selection is released in the select box
func _on_select_box_released() -> void:
	var rect: Rect2 = _select_box.get_selection()
	
	Popups.PanelSelector(self).then(func (p_panel_class: String):
		var new_container: UIDeskItemContainer = create_container()
		
		new_container.set_panel(UIDB.instance_panel(p_panel_class))
		new_container.set_position(rect.position.snapped(_snapping_distance))
		new_container.set_size(rect.size.snapped(_snapping_distance))
	)
	
	Interface.show_and_fade(_area_indicator)


## Called when the mouse enters the container
func _on_container_mouse_entered() -> void:
	if not _select_box.is_selecting():
		Interface.show_and_fade(_area_indicator)
		_update_aera_indicator(_container_node.get_local_mouse_position())


## Called when the mouse exits the container
func _on_container_mouse_exited() -> void:
	Interface.fade_and_hide(_area_indicator)


## Called when the container is resized
func _on_container_resized() -> void:
	_update_snapping_size()


## Called when the AddContainer button is pressed
func _on_add_container_pressed() -> void:
	var new_container: UIDeskItemContainer = create_container()
	
	Popups.PanelSelector(self).then(func (p_panel_class: String):
		new_container.set_panel(UIDB.instance_panel(p_panel_class))
	)


## Called when the DeleteContainer button is pressed
func _on_delete_container_pressed() -> void:
	if not _selected_containers.size():
		return
	
	remove_containers(_selected_containers.get_as_array())


## Called when the DuplicateContainer button is pressed
func _on_duplicate_container_pressed() -> void:
	if not _selected_containers.size():
		return
	
	duplicate_containers(_selected_containers.get_as_array())


## called when the EditContainer button is pressed
func _on_edit_container_pressed() -> void:
	if not _selected_containers.size():
		return
	
	Popups.USettingsManager(self, _selected_containers.get_at(0).get_settings())


## Returns a dictionary containing all panels, their positions, sizes, and settings
func serialize(p_flags: Data.SerializationFlags = Data.SerializationFlags.NONE) -> Dictionary:
	var serialized_containers: Array = _containers.get_as_array().map(
		func (p_container: UIDeskItemContainer):
			return p_container.serialize(p_flags)
	)
	
	return super.serialize(p_flags).merged({
		"items": serialized_containers,
		"grid_size": _grid_size,
		"snapping_enabled": _snapping_enabled
	})


## Loads all items in this desk from a saved dictionary
func deserialize(p_serialized_data: Dictionary, p_flags: Data.SerializationFlags = Data.SerializationFlags.NONE) -> void:
	super.deserialize(p_serialized_data, p_flags)
	
	var serialized_containers: Array = type_convert(p_serialized_data.get("items", []), TYPE_ARRAY)
	
	for serialized_container: Variant in serialized_containers:
		if not serialized_container is Dictionary:
			continue
		
		create_container().deserialize(serialized_container)
	
	var grid_size: int = type_convert(p_serialized_data.get("grid_size", _grid_size), TYPE_INT)
	var snapping_enabled: bool = type_convert(p_serialized_data.get("snapping_enabled", _snapping_enabled), TYPE_BOOL)
	
	set_grid_size(grid_size as GridSize)
	set_snapping_enabled(snapping_enabled)
