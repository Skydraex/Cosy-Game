extends RefCounted
## Photo encoding for the gallery (SPEC v22): a capture becomes a compressed full image (WebP, at most FULL_W wide)
## plus a small thumbnail. Keeps co-op transfers light: a thumbnail is ~5-15 KB, a full photo ~60-250 KB.

const FULL_W := 1600
const THUMB_W := 320
const FULL_Q := 0.8
const THUMB_Q := 0.7
const FULL_MAX_BYTES := 450_000

## {full: PackedByteArray, thumb: PackedByteArray, w, h, ext} or {} on failure.
static func encode(src: Image) -> Dictionary:
	if src == null or src.is_empty(): return {}
	var img := src.duplicate() as Image
	if img.is_compressed(): img.decompress()
	if img.get_format() != Image.FORMAT_RGB8: img.convert(Image.FORMAT_RGB8)   # photos never need alpha
	if img.get_width() > FULL_W:
		img.resize(FULL_W, maxi(1, roundi(float(img.get_height()) * FULL_W / img.get_width())), Image.INTERPOLATE_LANCZOS)
	var q := FULL_Q
	var full := img.save_webp_to_buffer(true, q)
	while full.size() > FULL_MAX_BYTES and q > 0.45:
		q -= 0.12
		full = img.save_webp_to_buffer(true, q)
	var ext := "webp"
	if full.is_empty():
		full = img.save_jpg_to_buffer(0.85)
		ext = "jpg"
	var th := img.duplicate() as Image
	th.resize(THUMB_W, maxi(1, roundi(float(img.get_height()) * THUMB_W / img.get_width())), Image.INTERPOLATE_LANCZOS)
	var thumb := th.save_webp_to_buffer(true, THUMB_Q) if ext == "webp" else th.save_jpg_to_buffer(0.75)
	if full.is_empty() or thumb.is_empty(): return {}
	return {"full": full, "thumb": thumb, "w": img.get_width(), "h": img.get_height(), "ext": ext}

static func image_from(bytes: PackedByteArray) -> Image:
	if bytes.size() < 12: return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	# WebP files start with "RIFF....WEBP"; JPEG with FF D8
	if bytes[0] == 0x52 and bytes[1] == 0x49 and bytes[8] == 0x57: err = img.load_webp_from_buffer(bytes)
	elif bytes[0] == 0xFF and bytes[1] == 0xD8: err = img.load_jpg_from_buffer(bytes)
	elif bytes[0] == 0x89 and bytes[1] == 0x50: err = img.load_png_from_buffer(bytes)
	return img if err == OK else null

static func texture_from(bytes: PackedByteArray) -> Texture2D:
	var img := image_from(bytes)
	return ImageTexture.create_from_image(img) if img else null
