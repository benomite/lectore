class_name RoundReturn
extends Control
## Le retour au bureau de poste (docs/01 « Boucle de jeu ») : un tampon de plus sur la carte de
## tournée et une récompense, toujours, quel que soit le nombre d'erreurs. Tout est écrit sur
## des WordLabel (lus par le bouton de lecture) et dit à voix haute à l'ouverture.

signal closed
## Le tampon vient de se poser sur la carte (le carillon part à ce moment).
signal stamp_landed

const REWARD_PICTURE_PATH: String = "res://assets/art/objets/reward_%s_v1.png"
const REWARD_NAME_FONT_SIZE: int = 60
const SCAN_RESOLUTION: int = 64
const OPAQUE_ALPHA: float = 0.3
const PAPER_WHITE_LEVEL: float = 0.93
const CROP_MARGIN_RATIO: float = 0.03

## Cases d'une carte de tournée ; la onzième tournée commence une carte neuve.
const CARD_SLOTS: int = 10
const STAMP_SIZE: Vector2 = Vector2(64, 64)
const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech
## Délai avant que `Continuer` réponde : un appui de trop ne ferme pas l'écran sans qu'on l'ait vu.
var min_show_s: float = 1.5
## Tampons sur la carte (la tournée qui finit comprise).
var stamps: int = 0
var reward_text: String = ""
var notable_text: String = ""
var reward_id: String = ""
## Fois où le carillon du tampon a joué (les tests le comptent).
var chimes_played: int = 0
## La lettre d'histoire du tour (StoryLetter.letter_for) ; vide quand le tour n'en apporte pas.
var story: Dictionary = {}
var _lines: Dictionary = {}

var _opened_ms: int = 0
var _chime: AudioStreamPlayer

@onready var _summary: VBoxContainer = %Summary
@onready var _letter: VBoxContainer = %Letter
@onready var _letter_title: WordLabel = %LetterTitle
@onready var _letter_author: WordLabel = %LetterAuthor
@onready var _letter_text: WordLabel = %LetterText
@onready var _letter_words: HBoxContainer = %LetterWords
@onready var _title: WordLabel = %Title
@onready var _stamp_row: HBoxContainer = %Stamps
@onready var _stamp_line: WordLabel = %StampLine
@onready var _reward_line: WordLabel = %RewardLine
@onready var _notable_line: WordLabel = %NotableLine
@onready var _notable_icon: TextureRect = %NotableIcon
@onready var _growth_box: VBoxContainer = %Growth
@onready var _continue: WordLabel = %Continue
@onready var _backdrop: ColorRect = %Backdrop
@onready var _reward_box: HBoxContainer = %Reward
@onready var _reward_icon: TextureRect = %Icon
@onready var _reward_name: WordLabel = %RewardName


func _ready() -> void:
	_backdrop.color = Color(Palette.PAPER, 0.96)
	_continue.focus_mode = Control.FOCUS_ALL
	_continue.mouse_filter = Control.MOUSE_FILTER_STOP
	_continue.gui_input.connect(_on_continue_input)
	_reward_name.set_font_size(REWARD_NAME_FONT_SIZE)
	_chime = AudioStreamPlayer.new()
	_chime.stream = Chime.make()
	add_child(_chime)
	# Ouvert seul (sans tournée), l'écran montre un tampon et une récompense d'exemple.
	if SampleWeek.is_standalone(self):
		_open_sample.call_deferred()


func _open_sample() -> void:
	if stamps == 0:
		open(SampleWeek.round_summary(), SampleWeek.round_lines())


## Montre le retour. `summary` vient de SessionDirector.finish_round(), `lines` de data/round.json.
func open(summary: Dictionary, lines: Dictionary) -> void:
	stamps = maxi(1, int(summary.get("stamps", 1)))
	var reward: Dictionary = summary.get("reward", {})
	reward_text = str(reward.get("text", ""))
	reward_id = str(reward.get("id", ""))
	_lines = lines
	story = summary.get("story", {})
	_letter.visible = false
	_summary.visible = true
	_title.text = str(lines.get("return_title", ""))
	_stamp_line.text = str(lines.get("stamp_one", "")) if stamps == 1 \
		else str(lines.get("stamp_many", "")).replace("{n}", str(stamps))
	_reward_line.text = str(lines.get("reward", "{reward}")).replace("{reward}", reward_text)
	_reward_line.visible = reward_text != ""
	var notable: Dictionary = summary.get("notable", {}) if (summary.get("party", []) as Array).is_empty() else {}
	notable_text = str(notable.get("text", ""))
	_notable_line.text = str(lines.get("notable", "{notable}")).replace("{notable}", notable_text)
	_notable_line.visible = notable_text != ""
	_fill_picture(_notable_icon, str(notable.get("id", "")))
	_continue.text = str(lines.get("continue", ""))
	var announcements: PackedStringArray = _fill_growth(summary.get("growth", []))
	_fill_reward()
	_fill_card()
	visible = true
	_opened_ms = Time.get_ticks_msec()
	_say(" ".join(PackedStringArray([_title.text, _stamp_line.text, _reward_line.text if _reward_line.visible else "", _notable_line.text if _notable_line.visible else "", " ".join(announcements)])).strip_edges())
	if is_inside_tree():
		_continue.grab_focus()


func _say(spoken: String) -> void:
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", spoken)
	speaker.call(spoken)


## Vrai quand la page de la lettre d'histoire est à l'écran.
func is_showing_letter() -> bool:
	return _letter.visible


func letter_text() -> String:
	return _letter_text.text if _letter.visible else ""


func letter_author_text() -> String:
	return _letter_author.text if _letter.visible else ""


## Les mots de la lettre écrits avec leurs syllabes colorées, dans l'ordre.
func letter_word_labels() -> Array[WordLabel]:
	var out: Array[WordLabel] = []
	for child: Node in _letter_words.get_children():
		out.append(child as WordLabel)
	return out


func _show_letter() -> void:
	_summary.visible = false
	_letter.visible = true
	_letter_title.text = str(_lines.get("letter_title", ""))
	_letter_author.text = str(story.get("author", ""))
	_letter_text.text = str(story.get("text", ""))
	for child: Node in _letter_words.get_children():
		_letter_words.remove_child(child)
		child.free()
	for entry: Variant in story.get("helped", []):
		var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
		_letter_words.add_child(label)
		label.text = str((entry as Dictionary)["text"])
		label.syllables = PackedStringArray((entry as Dictionary).get("syllables", []))
		label.colored_syllables = true
	_opened_ms = Time.get_ticks_msec()
	_say(_letter_text.text)


## Tampons pleins sur la carte en cours.
func filled_slots() -> int:
	return ((stamps - 1) % CARD_SLOTS) + 1


func notable_line_text() -> String:
	return _notable_line.text if _notable_line.visible else ""


func title_text() -> String:
	return _title.text


func stamp_text() -> String:
	return _stamp_line.text


func reward_line_text() -> String:
	return _reward_line.text if _reward_line.visible else ""


## Le nom de la récompense, écrit en grand sur son étiquette nette ; "" sans récompense.
func reward_name_text() -> String:
	return _reward_name.text if _reward_box.visible else ""


## Une ligne par étape de croissance débloquée par la tournée (sa phrase d'annonce), sur une
## étiquette nette lue par le bouton de lecture. Rend les phrases, dans l'ordre ; rien sans étape.
func _fill_growth(steps: Array) -> PackedStringArray:
	for child: Node in _growth_box.get_children():
		_growth_box.remove_child(child)
		child.free()
	var out := PackedStringArray()
	for step: Variant in steps:
		var text: String = str((step as Dictionary).get("text", "")) if step is Dictionary else ""
		if text == "":
			continue
		var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
		_growth_box.add_child(label)
		label.text = text
		out.append(text)
	_growth_box.visible = not out.is_empty()
	return out


## Les phrases d'annonce affichées, dans l'ordre ; vide quand la tournée ne débloque rien.
func growth_texts() -> PackedStringArray:
	var out := PackedStringArray()
	if not _growth_box.visible:
		return out
	for child: Node in _growth_box.get_children():
		out.append((child as WordLabel).text)
	return out


## La récompense est montrée en grand : sa peinture et son nom.
func _fill_reward() -> void:
	_reward_box.visible = reward_text != ""
	if not _reward_box.visible:
		return
	_reward_name.text = reward_text.left(1).to_upper() + reward_text.substr(1)
	_fill_picture(_reward_icon, reward_id)
	if is_inside_tree():
		# Elle arrive après le tampon : petite explosion de taille, puis elle se pose.
		_reward_box.pivot_offset = _reward_box.get_combined_minimum_size() / 2.0
		_reward_box.scale = Vector2.ZERO
		var tween: Tween = create_tween()
		tween.tween_interval(0.9)
		tween.tween_property(_reward_box, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fill_picture(icon: TextureRect, id: String) -> void:
	var path: String = REWARD_PICTURE_PATH % id
	var painting: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	icon.texture = _cropped_to_object(painting) if painting != null else null
	icon.visible = icon.texture != null and id != ""
	if icon.texture == null and id != "":
		push_warning("RoundReturn : pas de peinture pour « %s » (%s)" % [id, path])


## La peinture recadrée sur l'objet : les peintures laissent une grande marge blanche, l'objet
## remplit ainsi sa case au lieu d'y paraître petit.
func _cropped_to_object(painting: Texture2D) -> Texture2D:
	var full: Vector2 = painting.get_size()
	var scan: Image = painting.get_image()
	scan.convert(Image.FORMAT_RGBA8)
	scan.resize(SCAN_RESOLUTION, SCAN_RESOLUTION, Image.INTERPOLATE_BILINEAR)
	var first := Vector2i(SCAN_RESOLUTION, SCAN_RESOLUTION)
	var last := Vector2i(-1, -1)
	for y: int in SCAN_RESOLUTION:
		for x: int in SCAN_RESOLUTION:
			var pixel: Color = scan.get_pixel(x, y)
			if pixel.a > OPAQUE_ALPHA and minf(pixel.r, minf(pixel.g, pixel.b)) < PAPER_WHITE_LEVEL:
				first = Vector2i(mini(first.x, x), mini(first.y, y))
				last = Vector2i(maxi(last.x, x), maxi(last.y, y))
	if last.x < 0:
		return painting
	var cell: Vector2 = full / float(SCAN_RESOLUTION)
	var region := Rect2(Vector2(first) * cell, Vector2(last - first + Vector2i.ONE) * cell)
	region = region.grow(full.x * CROP_MARGIN_RATIO).intersection(Rect2(Vector2.ZERO, full))
	var cropped := AtlasTexture.new()
	cropped.atlas = painting
	cropped.region = region
	return cropped


## L'enfant continue (bouton d'action sur `Continuer`, clic, ou test).
func close() -> void:
	if not visible or (Time.get_ticks_msec() - _opened_ms) < min_show_s * 1000.0:
		return
	if not story.is_empty() and not _letter.visible:
		_show_letter()
		return
	visible = false
	closed.emit()


func _fill_card() -> void:
	for child: Node in _stamp_row.get_children():
		child.free()
	var filled: int = filled_slots()
	for i: int in CARD_SLOTS:
		var slot := Panel.new()
		slot.custom_minimum_size = STAMP_SIZE
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(int(STAMP_SIZE.x / 2.0))
		style.set_border_width_all(3)
		style.border_color = Palette.SEPIA
		style.bg_color = Palette.TERRACOTTA if i < filled else Color(Palette.PAPER, 0.0)
		slot.add_theme_stylebox_override(&"panel", style)
		_stamp_row.add_child(slot)
		if i == filled - 1:
			_thump(slot)


## Le nouveau tampon tombe sur la carte : il arrive gros puis se pose.
func _thump(slot: Control) -> void:
	if not is_inside_tree():
		return
	slot.pivot_offset = STAMP_SIZE / 2.0
	slot.scale = Vector2.ONE * 2.2
	var tween: Tween = create_tween()
	tween.tween_interval(0.4)
	tween.tween_property(slot, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_land_stamp)


func _land_stamp() -> void:
	chimes_played += 1
	_chime.play()
	stamp_landed.emit()


func _on_continue_input(event: InputEvent) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		_continue.accept_event()
		close()


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
