extends Node
## Autoload InputHints (docs/01 « Contrôles », docs/04) : reconnaît la manette branchée (Xbox,
## Switch Pro, DualSense) et donne le nom du bouton de chaque action pour elle. Le clavier sert de
## secours : il devient l'appareil actif dès qu'on s'en sert, ou quand la dernière manette part.
##
## Godot lit ces trois manettes avec la même disposition (bouton du bas = `interact`, bouton du haut
## = `read_aloud`, stick gauche = marcher) : seul le nom imprimé sur le bouton change.

signal device_changed(profile: StringName)

const KEYBOARD: StringName = &"keyboard"
const XBOX: StringName = &"xbox"
const SWITCH_PRO: StringName = &"switch_pro"
const DUALSENSE: StringName = &"dualsense"
## Manette inconnue : elle marche (disposition standard), avec les noms Xbox.
const GENERIC: StringName = &"generic"

## Fabricants USB, quand le système les donne (`Input.get_joy_info`).
const VENDOR_MICROSOFT: int = 0x045E
const VENDOR_NINTENDO: int = 0x057E
const VENDOR_SONY: int = 0x054C

## Un stick qui dérive à peine ne prend pas la main au clavier.
const STICK_WAKE: float = 0.5

## Nom du bouton de chaque action, par manette, tel qu'il est imprimé (et lu à voix haute).
const GLYPHS: Dictionary = {
	XBOX: {&"move": "stick gauche", &"interact": "A", &"read_aloud": "Y", &"cancel": "B", &"bell": "X", &"map": "Vue", &"change_tool": "RB", &"pause": "Menu"},
	SWITCH_PRO: {&"move": "stick gauche", &"interact": "B", &"read_aloud": "X", &"cancel": "A", &"bell": "Y", &"map": "−", &"change_tool": "R", &"pause": "+"},
	DUALSENSE: {&"move": "stick gauche", &"interact": "Croix", &"read_aloud": "Triangle", &"cancel": "Rond", &"bell": "Carré", &"map": "Créer", &"change_tool": "R1", &"pause": "Options"},
	KEYBOARD: {&"move": "ZQSD / flèches", &"interact": "Espace", &"read_aloud": "R", &"cancel": "Échap", &"bell": "B", &"map": "Tab", &"change_tool": "E", &"pause": "Échap"},
}

## Profil de l'appareil dont l'enfant se sert en ce moment.
var profile: StringName = KEYBOARD
## Manette active, -1 au clavier.
var device: int = -1


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.is_empty():
		_use_joypad(pads[0])


## Reconnaît une manette d'après son nom et, s'il est connu, son fabricant USB.
static func profile_for(joy_name: String, vendor_id: int = 0) -> StringName:
	var name: String = joy_name.to_lower()
	if vendor_id == VENDOR_SONY or _has_any(name, ["dualsense", "dualshock", "playstation", "ps5", "ps4", "sony"]):
		return DUALSENSE
	if vendor_id == VENDOR_NINTENDO or _has_any(name, ["nintendo", "switch", "pro controller", "joy-con"]):
		return SWITCH_PRO
	if vendor_id == VENDOR_MICROSOFT or _has_any(name, ["xbox", "xinput", "microsoft"]):
		return XBOX
	return GENERIC


## Nom du bouton d'une action pour l'appareil actif (« A », « Croix », « Espace »…).
func glyph(action: StringName) -> String:
	return glyph_for(profile, action)


static func glyph_for(for_profile: StringName, action: StringName) -> String:
	var table: Dictionary = GLYPHS.get(XBOX if for_profile == GENERIC else for_profile, GLYPHS[KEYBOARD])
	if String(action).begins_with("move_"):
		action = &"move"
	return table.get(action, "")


func is_gamepad() -> bool:
	return profile != KEYBOARD


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_use_joypad(event.device)
	elif event is InputEventJoypadMotion and absf(event.axis_value) >= STICK_WAKE:
		_use_joypad(event.device)
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		_use_keyboard()


func _on_joy_connection_changed(joy: int, connected: bool) -> void:
	if connected:
		_use_joypad(joy)
	elif joy == device:
		var pads: Array[int] = Input.get_connected_joypads()
		pads.erase(joy)
		if pads.is_empty():
			_use_keyboard()
		else:
			_use_joypad(pads[0])


func _use_joypad(joy: int) -> void:
	var vendor: int = 0
	if joy in Input.get_connected_joypads():
		vendor = int(str(Input.get_joy_info(joy).get("vendor_id", "0")))
	_switch_to(profile_for(Input.get_joy_name(joy), vendor), joy)


func _use_keyboard() -> void:
	_switch_to(KEYBOARD, -1)


func _switch_to(new_profile: StringName, new_device: int) -> void:
	if new_profile == profile and new_device == device:
		return
	profile = new_profile
	device = new_device
	if new_device >= 0:
		print("Manette reconnue : %s (%s)" % [Input.get_joy_name(new_device), new_profile])
	device_changed.emit(new_profile)


static func _has_any(text: String, needles: Array[String]) -> bool:
	for needle: String in needles:
		if text.contains(needle):
			return true
	return false
