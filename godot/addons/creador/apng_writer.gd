extends RefCounted
# M54g (ficha ruta/pasos/M54g_giro_animado.md): escritor mínimo de APNG (PNG animado), sin interfaz. Reempaqueta los PNG
# que hace Godot: el IDAT del primer fotograma queda como IDAT y los de los demás pasan a fdAT. Bucle infinito.
# Uso:
#   var bytes := ApngWriter.encode(fotogramas, 150)   # Array[Image] del mismo tamaño; ms por fotograma; vacío si falla
#   var crc := ApngWriter.crc32(bytes_del_fragmento)  # CRC32 de la norma PNG (tabla propia: Godot no lo trae)

const SIGNATURE := [137, 80, 78, 71, 13, 10, 26, 10]
static var _table := PackedInt64Array()


static func encode(frames: Array[Image], delay_ms: int) -> PackedByteArray:
	var out := PackedByteArray()
	if frames.is_empty():
		return out
	var size := frames[0].get_size()
	var sequence := 0
	for i in frames.size():
		if frames[i] == null or frames[i].get_size() != size:
			return PackedByteArray()
		var image: Image = frames[i].duplicate()
		image.convert(Image.FORMAT_RGBA8)
		var chunks := _chunks(image.save_png_to_buffer())
		if chunks.is_empty() or chunks[0][0] != "IHDR":
			return PackedByteArray()
		if i == 0:
			out.append_array(PackedByteArray(SIGNATURE))
			_put(out, "IHDR", chunks[0][1])
			_put(out, "acTL", _u32(frames.size()) + _u32(0))  # num_frames, num_plays (0 = sin fin)
			for chunk: Array in chunks.slice(1):
				if chunk[0] not in ["IDAT", "IEND"]:
					_put(out, chunk[0], chunk[1])  # sRGB y demás auxiliares del primero, antes de los datos
		var control := _u32(sequence) + _u32(size.x) + _u32(size.y) + _u32(0) + _u32(0)
		control += _u16(delay_ms) + _u16(1000) + PackedByteArray([0, 0])  # retardo en ms; dispose 0, blend 0 (SOURCE)
		_put(out, "fcTL", control)
		sequence += 1
		for chunk: Array in chunks:
			if chunk[0] != "IDAT":
				continue
			if i == 0:
				_put(out, "IDAT", chunk[1])
			else:
				_put(out, "fdAT", _u32(sequence) + chunk[1])
				sequence += 1
	_put(out, "IEND", PackedByteArray())
	return out


## Los fragmentos de un PNG: [tipo, datos]. Vacío si no empieza con la firma.
static func _chunks(png: PackedByteArray) -> Array:
	var chunks := []
	if png.size() < 8 or png.slice(0, 8) != PackedByteArray(SIGNATURE):
		return chunks
	var at := 8
	while at + 12 <= png.size():
		var length := (png[at] << 24) | (png[at + 1] << 16) | (png[at + 2] << 8) | png[at + 3]
		chunks.append([png.slice(at + 4, at + 8).get_string_from_ascii(), png.slice(at + 8, at + 8 + length)])
		at += 12 + length
	return chunks


static func _put(out: PackedByteArray, type: String, data: PackedByteArray) -> void:
	var body := type.to_ascii_buffer() + data
	out.append_array(_u32(data.size()))
	out.append_array(body)
	out.append_array(_u32(crc32(body)))


## CRC32 de la norma PNG (polinomio 0xEDB88320), sobre el tipo y los datos del fragmento.
static func crc32(bytes: PackedByteArray) -> int:
	if _table.is_empty():
		_table.resize(256)
		for n in 256:
			var c := n
			for k in 8:
				c = (0xEDB88320 ^ (c >> 1)) if c & 1 else (c >> 1)
			_table[n] = c
	var crc := 0xFFFFFFFF
	for byte in bytes:
		crc = _table[(crc ^ byte) & 0xFF] ^ (crc >> 8)
	return crc ^ 0xFFFFFFFF


static func _u32(value: int) -> PackedByteArray:
	return PackedByteArray([(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF])


static func _u16(value: int) -> PackedByteArray:
	return PackedByteArray([(value >> 8) & 0xFF, value & 0xFF])
