extends SceneTree
## CI asset recovery: turn extracted audio stubs back into source files.
## Run inside the extracted tree (.ci-extract) which has a minimal
## project.godot:  godot --headless --path .ci-extract -s ../tools/ci/recover_audio.gd
## MP3: write the stream bytes back to the original .mp3 path.
## WAV: dump the raw IMA-ADPCM data + metadata; decode_adpcm.py finishes it.
func _init() -> void:
	var ok := 0
	var fail := 0
	var stack: Array[String] = ["res://assets"]
	while not stack.is_empty():
		var dir_path: String = stack.pop_back()
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		dir.list_dir_begin()
		var name := dir.get_next()
		while name != "":
			var full := dir_path + "/" + name
			if dir.current_is_dir():
				stack.append(full)
			elif name.ends_with(".mp3.import") or name.ends_with(".wav.import"):
				var orig := full.trim_suffix(".import")
				var text := FileAccess.get_file_as_string(full)
				var re := RegEx.new()
				re.compile("path=\"(res://[^\"]+)\"")
				var m := re.search(text)
				if m == null:
					fail += 1
					print("FAIL no path in ", full)
				else:
					var res: Resource = ResourceLoader.load(m.get_string(1))
					if res is AudioStreamMP3:
						var f := FileAccess.open(orig, FileAccess.WRITE)
						f.store_buffer((res as AudioStreamMP3).data)
						f.close()
						DirAccess.remove_absolute(full)
						DirAccess.remove_absolute(m.get_string(1))
						ok += 1
					elif res is AudioStreamWAV:
						var r := res as AudioStreamWAV
						var f := FileAccess.open(orig + ".adpcm", FileAccess.WRITE)
						f.store_buffer(r.data)
						f.close()
						var meta := FileAccess.open(orig + ".adpcm.json", FileAccess.WRITE)
						meta.store_string(JSON.stringify({
							"format": r.format, "mix_rate": r.mix_rate,
							"stereo": r.stereo, "sample": m.get_string(1),
							"import": full}))
						meta.close()
						ok += 1
					else:
						fail += 1
						print("FAIL load ", full, " -> ", m.get_string(1), " got ", res)
			name = dir.get_next()
		dir.list_dir_end()
	print("audio recovered=", ok, " failed=", fail)
	quit(1 if fail > 0 else 0)
