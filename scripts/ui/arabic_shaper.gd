extends Node
class_name ArabicShaper

static func prepare_rtl(text: String) -> String:
	return "\u200F" + text
