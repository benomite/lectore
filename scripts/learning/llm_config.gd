class_name LlmConfig
extends RefCounted
## #141 : réglages du fournisseur LLM, mise en forme des requêtes et lecture des réponses.
## Logique pure (pas de réseau) : `LlmClient` envoie. Réglages hors dépôt et hors build (ADR 0003, docs/07).

const PROVIDERS: Array = ["anthropic", "openai", "mock"]
const DEFAULT_ENDPOINTS: Dictionary = {
	"anthropic": "https://api.anthropic.com/v1/messages",
	"openai": "https://api.openai.com/v1/chat/completions",
}
const DEFAULT_KEY_ENVS: Dictionary = {"anthropic": "ANTHROPIC_API_KEY", "openai": "OPENAI_API_KEY"}
const ANTHROPIC_VERSION: String = "2023-06-01"
const MAX_TOKENS: int = 1024
const SETTINGS_ENV: String = "LECTORE_LLM_SETTINGS"
const MOCK_REPLY: String = "Bonjour ! Voici une réponse d'essai."


## Où chercher le fichier de réglages (hors dépôt) : la variable `LECTORE_LLM_SETTINGS`, sinon `~/.config/lectore/llm.json`.
static func settings_path(env: Dictionary) -> String:
	var custom: String = str(env.get(SETTINGS_ENV, "")).strip_edges()
	if custom != "":
		return custom
	return str(env.get("HOME", "")).path_join(".config/lectore/llm.json")


## Où chercher la clé si la variable d'environnement est vide.
static func key_file_path(env: Dictionary) -> String:
	return str(env.get("HOME", "")).path_join(".config/lectore/llm.key")


## Le nom de la variable d'environnement qui porte la clé, d'après le texte des réglages.
static func key_env_name(settings_text: String) -> String:
	var raw: Dictionary = _raw(settings_text)
	var provider: String = str(raw.get("provider", "anthropic")).to_lower()
	return str(raw.get("api_key_env", DEFAULT_KEY_ENVS.get(provider, "")))


## Lit le texte JSON des réglages. `env` : variables d'environnement, `key_file_text` : contenu de `llm.key` ("" si absent).
## Sans réglages valides : fournisseur `anthropic`, pas de clé. Jamais d'erreur levée.
static func parse(settings_text: String, env: Dictionary, key_file_text: String = "") -> Dictionary:
	var raw: Dictionary = _raw(settings_text)
	var provider: String = str(raw.get("provider", "anthropic")).to_lower()
	if not PROVIDERS.has(provider):
		return {"provider": provider, "model": "", "endpoint": "", "api_key": "", "error": "unknown_provider"}
	var key_env: String = key_env_name(settings_text)
	var key: String = ""
	if key_env != "":
		key = str(env.get(key_env, "")).strip_edges()
	if key == "":
		key = key_file_text.strip_edges()
	return {
		"provider": provider,
		"model": str(raw.get("model", "")),
		"endpoint": str(raw.get("endpoint", DEFAULT_ENDPOINTS.get(provider, ""))),
		"api_key": key,
		"error": "",
	}


## Un fournisseur utilisable : `mock` toujours, les autres avec une clé, un modèle et un endpoint.
static func is_usable(config: Dictionary) -> bool:
	if str(config.get("error", "")) != "":
		return false
	if config.get("provider", "") == "mock":
		return true
	return str(config.get("api_key", "")) != "" and str(config.get("model", "")) != "" and str(config.get("endpoint", "")) != ""


## La requête HTTP à envoyer : {url, headers (Array), body (String JSON)}.
## `messages` : [{role: "user"|"assistant", content: String}]. `system` : consigne facultative.
static func build_request(config: Dictionary, messages: Array, system: String = "") -> Dictionary:
	var body: Dictionary
	var headers: Array = ["Content-Type: application/json"]
	if config.get("provider", "") == "anthropic":
		headers.append("x-api-key: %s" % config["api_key"])
		headers.append("anthropic-version: %s" % ANTHROPIC_VERSION)
		body = {"model": config["model"], "max_tokens": MAX_TOKENS, "messages": messages}
		if system != "":
			body["system"] = system
	else:
		headers.append("Authorization: Bearer %s" % config["api_key"])
		var all: Array = []
		if system != "":
			all.append({"role": "system", "content": system})
		all.append_array(messages)
		body = {"model": config["model"], "messages": all}
	return {"url": config["endpoint"], "headers": headers, "body": JSON.stringify(body)}


## Le texte de l'assistant : {ok, text, error}. Le message d'erreur ne contient jamais la clé.
static func parse_response(config: Dictionary, status: int, body_text: String) -> Dictionary:
	if status < 200 or status >= 300:
		return {"ok": false, "text": "", "error": "http_%d" % status}
	var data: Variant = _json(body_text)
	if not data is Dictionary:
		return {"ok": false, "text": "", "error": "bad_response"}
	var text: String = ""
	if config.get("provider", "") == "anthropic":
		var blocks: Variant = data.get("content", [])
		if blocks is Array:
			for block: Variant in blocks:
				if block is Dictionary and block.get("type", "") == "text":
					text += str(block.get("text", ""))
	else:
		var choices: Variant = data.get("choices", [])
		if choices is Array and not choices.is_empty() and choices[0] is Dictionary:
			var message: Variant = choices[0].get("message", {})
			if message is Dictionary:
				text = str(message.get("content", ""))
	if text == "":
		return {"ok": false, "text": "", "error": "bad_response"}
	return {"ok": true, "text": text, "error": ""}


## Réponse du `mock` : `canned` (liste) selon le nombre de messages de l'utilisateur, sinon `MOCK_REPLY`.
static func mock_reply(messages: Array, canned: Array = []) -> String:
	if canned.is_empty():
		return MOCK_REPLY
	var users: int = 0
	for m: Variant in messages:
		if m is Dictionary and m.get("role", "") == "user":
			users += 1
	return str(canned[maxi(users - 1, 0) % canned.size()])


static func _raw(settings_text: String) -> Dictionary:
	if settings_text.strip_edges() == "":
		return {}
	var data: Variant = _json(settings_text)
	if data is Dictionary:
		return data
	return {}


## JSON sans erreur moteur si le texte est invalide (null alors).
static func _json(text: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return null
	return parser.data
