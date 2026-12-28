extends GutTest
## Les scènes d'aperçu que l'outil de capture rend : le retour au bureau avec une vraie récompense,
## et le bureau de poste aquarelle avec ses décorations. Elles doivent montrer le travail fini,
## animations menées à leur fin, pour que la revue en voie quelque chose.

const RETURN_PREVIEW: PackedScene = preload("res://scenes/ui/round_return_preview.tscn")
const DECOR_PREVIEW: PackedScene = preload("res://scenes/world/post_office_decor_preview.tscn")


func test_return_preview_shows_the_reward_big_with_the_stamp_landed() -> void:
	var preview: Node = RETURN_PREVIEW.instantiate()
	add_child_autofree(preview)
	await wait_process_frames(3)
	var screen: RoundReturn = preview.get_child(0) as RoundReturn
	assert_not_null(screen, "l'écran de retour est dans l'aperçu")
	assert_eq(screen.reward_name_text(), "Une plante pour le guichet", "le nom de la vraie récompense")
	assert_eq(screen.reward_id, "plante_guichet")
	var reward_box: Control = screen.get_node("%Reward") as Control
	assert_eq(reward_box.scale, Vector2.ONE, "la récompense est à sa taille finale")
	var stamps: HBoxContainer = screen.get_node("%Stamps") as HBoxContainer
	var landed: Control = stamps.get_child(screen.filled_slots() - 1) as Control
	assert_eq(landed.scale, Vector2.ONE, "le tampon est posé")


func test_decor_preview_places_both_decorations_at_the_post_office() -> void:
	var preview: Node = DECOR_PREVIEW.instantiate()
	add_child_autofree(preview)
	await wait_process_frames(2)
	var decor: PostOfficeDecor = preview.find_child("Decor", true, false) as PostOfficeDecor
	assert_not_null(decor, "le décor est posé sur le bureau")
	assert_eq(decor.shown, ["plante_guichet", "drapeau_poste"] as Array[String])


func test_lesson_previews_show_a_person_with_its_example_and_the_reminder() -> void:
	var lesson: Node = (load("res://scenes/ui/lesson_preview.tscn") as PackedScene).instantiate()
	add_child_autofree(lesson)
	var reminder: Node = (load("res://scenes/ui/lesson_reminder_preview.tscn") as PackedScene).instantiate()
	add_child_autofree(reminder)
	await wait_process_frames(2)
	var full_card: LessonCard = lesson.find_children("*", "LessonCard", true, false)[0] as LessonCard
	assert_eq(full_card.heading_text(), "Le verbe être")
	assert_eq(full_card.line_labels().size(), 4, "quatre personnes déjà montrées, la quatrième est « nous sommes »")
	assert_eq(full_card.example_text(), "Zoé et moi, nous sommes à la poste.")
	var reminder_card: LessonCard = reminder.find_children("*", "LessonCard", true, false)[0] as LessonCard
	assert_between(reminder_card.line_labels().size(), 2, 3)
