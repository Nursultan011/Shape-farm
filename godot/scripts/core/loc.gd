extends Node
## Autoload «Loc»: языки интерфейса (русский, английский, испанский).
##
## В коде строки остаются русскими и служат ключами: Loc.t("Играть") вернёт перевод для
## текущего языка. Таблица переводов — scripts/core/loc_data.gd.
## Выбранный язык хранится в настройках профиля (Game.setting("lang")); пустая строка значит,
## что игрок ещё не выбирал язык — тогда main.gd покажет окно выбора.

signal language_changed(lang: String)

const DATA := preload("res://scripts/core/loc_data.gd")
const LANGS: Array[String] = ["ru", "en", "es"]
const NAMES := {"ru": "Русский", "en": "English", "es": "Español"}

var lang := "ru"       ## текущий язык интерфейса
var forced := ""       ## тесты: Loc.force("ru") фиксирует язык и отключает окно выбора


func _init() -> void:
	# Русский — тождественный перевод: иначе TranslationServer подставил бы запасную локаль.
	var ru := Translation.new()
	ru.locale = "ru"
	for i in 2:
		var tr := Translation.new()
		tr.locale = "en" if i == 0 else "es"
		for k in DATA.T.keys():
			tr.add_message(k, String(DATA.T[k][i]))
			if i == 0:
				ru.add_message(k, k)
		TranslationServer.add_translation(tr)
	TranslationServer.add_translation(ru)
	apply(device_lang())


## Язык устройства, если игра его поддерживает, иначе английский.
func device_lang() -> String:
	var l := OS.get_locale_language()
	return l if l in LANGS else "en"


## Включить язык code (неизвестный код — язык устройства). Возвращает true, если язык сменился.
func apply(code: String) -> bool:
	var next := forced if forced != "" else (code if code in LANGS else device_lang())
	var changed := next != lang
	lang = next
	TranslationServer.set_locale(lang)
	if changed:
		language_changed.emit(lang)
	return changed


func force(code: String) -> void:
	forced = code
	apply(code)


func t(s: String) -> String:
	if s == "":
		return s
	return String(TranslationServer.translate(s))
