@tool
extends EditorPlugin

class TtsExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "KotobaAndroidTts"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["res://addons/kotoba_android/kotoba-speech.aar"])

	func _get_android_manifest_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		return '<queries><intent><action android:name="android.intent.action.TTS_SERVICE" /></intent></queries>'


var _exporter: TtsExport


func _enter_tree() -> void:
	_exporter = TtsExport.new()
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
