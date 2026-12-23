class_name MobileHints
extends Translation
## スマホ: 画面の文字の「［E］」「［左クリック］」などのキーの案内を、指のボタンの名前に置きかえる。
## Label・Button などは表示の前に翻訳を通るので、ここで一度にまとめて置きかえる（各画面は PC のまま）。

func _init() -> void:
	locale = TranslationServer.get_locale()

func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	var out := Mobile.hint_text(s)
	return StringName(out) if out != s else &""
