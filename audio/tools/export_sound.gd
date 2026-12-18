extends SceneTree

func _init() -> void:
	var root := "res://audio/.toolchain/"
	var count := 0
	for file in DirAccess.get_files_at(root):
		if not file.ends_with(".ogg"):
			continue
		var bytes := FileAccess.get_file_as_bytes(root + file)
		var clip := AudioStreamOggVorbis.load_from_buffer(bytes)
		if clip == null or clip.get_length() <= 0.02:
			printerr("Невалиден звук ", file)
			quit(1)
			return
		clip.loop = file.begins_with("music") or file.begins_with("amb_")
		var result := ResourceSaver.save(clip, "res://audio/sounds/" + file.get_basename() + ".res")
		if result != OK:
			printerr("Грешка при запис ", file)
			quit(1)
			return
		count += 1
	print("Звукови ресурси ", count)
	quit()
