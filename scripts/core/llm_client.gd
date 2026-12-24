class_name LlmClient
extends Node
## #141 : envoie une conversation au fournisseur LLM choisi dans le fichier de réglages et rend le texte.
## Espace parent seulement : jamais appelé pendant une tournée (ADR 0003).
## Usage : `var r: Dictionary = await client.chat([{"role": "user", "content": "…"}], "consigne")` → {ok, text, error}.

## Réponses du `mock` (tests) ; vide : `LlmConfig.MOCK_REPLY`.
var canned: Array = []
var config: Dictionary = {}


func _init() -> void:
	reload()


## Relit les réglages (hors dépôt) et la clé.
func reload() -> void:
	var env: Dictionary = {}
	for name: String in ["HOME", LlmConfig.SETTINGS_ENV]:
		env[name] = OS.get_environment(name)
	var text: String = _read(LlmConfig.settings_path(env))
	var key_env: String = LlmConfig.key_env_name(text)
	if key_env != "":
		env[key_env] = OS.get_environment(key_env)
	config = LlmConfig.parse(text, env, _read(LlmConfig.key_file_path(env)))


## Une clé utilisable est-elle configurée ? (Pour que l'écran parent le dise ; aucune requête n'est faite.)
func is_available() -> bool:
	return LlmConfig.is_usable(config)


func chat(messages: Array, system: String = "") -> Dictionary:
	if not is_available():
		return {"ok": false, "text": "", "error": "unavailable"}
	if config["provider"] == "mock":
		return {"ok": true, "text": LlmConfig.mock_reply(messages, canned), "error": ""}
	var req: Dictionary = LlmConfig.build_request(config, messages, system)
	var http := HTTPRequest.new()
	http.timeout = 60.0
	add_child(http)
	var err: int = http.request(req["url"], PackedStringArray(req["headers"]), HTTPClient.METHOD_POST, req["body"])
	if err != OK:
		http.queue_free()
		return {"ok": false, "text": "", "error": "request_failed"}
	var result: Array = await http.request_completed
	http.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "text": "", "error": "network"}
	return LlmConfig.parse_response(config, int(result[1]), (result[3] as PackedByteArray).get_string_from_utf8())


func _read(path: String) -> String:
	if path == "" or not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)
