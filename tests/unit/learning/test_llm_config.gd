extends GutTest
## #141 : réglages LLM, requêtes des deux adaptateurs (sans réseau), mock, absence de secret dans le dépôt/build.

const ANTHROPIC_SETTINGS: String = '{"provider": "anthropic", "model": "claude-x", "api_key_env": "MY_KEY"}'
const OPENAI_SETTINGS: String = '{"provider": "openai", "model": "gpt-x", "endpoint": "https://api.cheap.example/v1/chat/completions", "api_key_env": "CHEAP_KEY"}'
const MESSAGES: Array = [{"role": "user", "content": "Salut"}]


func test_parse_anthropic_with_key_from_env() -> void:
	var c: Dictionary = LlmConfig.parse(ANTHROPIC_SETTINGS, {"MY_KEY": " sk-1 "})
	assert_eq(c["provider"], "anthropic")
	assert_eq(c["model"], "claude-x")
	assert_eq(c["api_key"], "sk-1")
	assert_eq(c["endpoint"], LlmConfig.DEFAULT_ENDPOINTS["anthropic"])
	assert_true(LlmConfig.is_usable(c))


func test_key_falls_back_to_key_file() -> void:
	var c: Dictionary = LlmConfig.parse(ANTHROPIC_SETTINGS, {}, "sk-file\n")
	assert_eq(c["api_key"], "sk-file")


func test_key_env_name_defaults_per_provider() -> void:
	assert_eq(LlmConfig.key_env_name(""), "ANTHROPIC_API_KEY")
	assert_eq(LlmConfig.key_env_name('{"provider": "openai"}'), "OPENAI_API_KEY")
	assert_eq(LlmConfig.key_env_name(OPENAI_SETTINGS), "CHEAP_KEY")


func test_no_key_is_not_available() -> void:
	assert_false(LlmConfig.is_usable(LlmConfig.parse(ANTHROPIC_SETTINGS, {})))
	assert_false(LlmConfig.is_usable(LlmConfig.parse("", {})))
	assert_false(LlmConfig.is_usable(LlmConfig.parse("pas du json", {})))


func test_unknown_provider_is_not_available() -> void:
	assert_false(LlmConfig.is_usable(LlmConfig.parse('{"provider": "zzz"}', {"ANTHROPIC_API_KEY": "k"})))


func test_mock_needs_no_key() -> void:
	assert_true(LlmConfig.is_usable(LlmConfig.parse('{"provider": "mock"}', {})))


func test_settings_path_is_outside_the_repo() -> void:
	assert_eq(LlmConfig.settings_path({"HOME": "/home/p"}), "/home/p/.config/lectore/llm.json")
	assert_eq(LlmConfig.settings_path({"LECTORE_LLM_SETTINGS": "/x/y.json", "HOME": "/h"}), "/x/y.json")
	assert_eq(LlmConfig.key_file_path({"HOME": "/home/p"}), "/home/p/.config/lectore/llm.key")


func test_anthropic_request_shape() -> void:
	var c: Dictionary = LlmConfig.parse(ANTHROPIC_SETTINGS, {"MY_KEY": "sk-1"})
	var r: Dictionary = LlmConfig.build_request(c, MESSAGES, "Sois bref")
	assert_eq(r["url"], "https://api.anthropic.com/v1/messages")
	assert_true(r["headers"].has("x-api-key: sk-1"))
	assert_true(r["headers"].has("anthropic-version: 2023-06-01"))
	var body: Dictionary = JSON.parse_string(r["body"])
	assert_eq(body["model"], "claude-x")
	assert_eq(body["system"], "Sois bref")
	assert_eq(body["messages"][0]["content"], "Salut")
	assert_true(body.has("max_tokens"))


func test_openai_request_shape_with_custom_endpoint() -> void:
	var c: Dictionary = LlmConfig.parse(OPENAI_SETTINGS, {"CHEAP_KEY": "k2"})
	var r: Dictionary = LlmConfig.build_request(c, MESSAGES, "Sois bref")
	assert_eq(r["url"], "https://api.cheap.example/v1/chat/completions")
	assert_true(r["headers"].has("Authorization: Bearer k2"))
	var body: Dictionary = JSON.parse_string(r["body"])
	assert_eq(body["messages"][0], {"role": "system", "content": "Sois bref"})
	assert_eq(body["messages"][1]["content"], "Salut")
	assert_false(body.has("system"))


func test_parse_anthropic_response() -> void:
	var c: Dictionary = LlmConfig.parse(ANTHROPIC_SETTINGS, {"MY_KEY": "k"})
	var body: String = '{"content": [{"type": "text", "text": "Bon"}, {"type": "text", "text": "jour"}]}'
	assert_eq(LlmConfig.parse_response(c, 200, body), {"ok": true, "text": "Bonjour", "error": ""})


func test_parse_openai_response() -> void:
	var c: Dictionary = LlmConfig.parse(OPENAI_SETTINGS, {"CHEAP_KEY": "k"})
	var body: String = '{"choices": [{"message": {"role": "assistant", "content": "Coucou"}}]}'
	assert_eq(LlmConfig.parse_response(c, 200, body)["text"], "Coucou")


func test_http_error_and_garbage_fail_without_leaking_key() -> void:
	var c: Dictionary = LlmConfig.parse(ANTHROPIC_SETTINGS, {"MY_KEY": "sk-secret"})
	var r: Dictionary = LlmConfig.parse_response(c, 401, '{"error": "bad key sk-secret"}')
	assert_false(r["ok"])
	assert_eq(r["error"], "http_401")
	assert_false(LlmConfig.parse_response(c, 200, "nope")["ok"])
	assert_false(LlmConfig.parse_response(c, 200, '{"content": []}')["ok"])


func test_mock_reply_default_and_canned_cycle() -> void:
	assert_eq(LlmConfig.mock_reply(MESSAGES), LlmConfig.MOCK_REPLY)
	var two: Array = [{"role": "user", "content": "a"}, {"role": "assistant", "content": "x"}, {"role": "user", "content": "b"}]
	assert_eq(LlmConfig.mock_reply(MESSAGES, ["un", "deux"]), "un")
	assert_eq(LlmConfig.mock_reply(two, ["un", "deux"]), "deux")


func test_client_mock_and_unavailable_send_nothing() -> void:
	var client := LlmClient.new()
	add_child_autofree(client)
	client.config = LlmConfig.parse('{"provider": "mock"}', {})
	client.canned = ["Salut le parent"]
	assert_true(client.is_available())
	var r: Dictionary = await client.chat(MESSAGES)
	assert_eq(r["text"], "Salut le parent")
	client.config = LlmConfig.parse(ANTHROPIC_SETTINGS, {})
	assert_false(client.is_available())
	r = await client.chat(MESSAGES)
	assert_eq(r, {"ok": false, "text": "", "error": "unavailable"})
	assert_eq(client.get_child_count(), 0, "aucune requête HTTP créée sans clé")


func test_no_secret_or_settings_in_repo_or_build() -> void:
	var presets: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	assert_true(presets.contains("*.key"), "les .key sont exclues du build")
	assert_true(presets.contains(".env*"))
	var ignore: String = FileAccess.get_file_as_string("res://.gitignore")
	assert_true(ignore.contains("*.key"))
	assert_false(FileAccess.file_exists("res://llm.json"))
	assert_false(FileAccess.file_exists("res://llm.key"))
	for f: String in ["res://scripts/learning/llm_config.gd", "res://scripts/core/llm_client.gd"]:
		assert_false(FileAccess.get_file_as_string(f).contains("sk-ant-"), f)
