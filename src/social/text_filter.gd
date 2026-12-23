class_name TextFilter
extends RefCounted
## Moderation filter for player-written text (SPEC v22): bios, character names, outfit names, gallery captions.
## Pure and static: the same rules can run on the host (co-op) or a future server on every bio/caption update.
##
##   var r := TextFilter.check(text, "bio")        # contexts: "bio" | "name" | "outfit" | "caption"
##   r.ok -> bool, r.reason -> String code, r.message -> gentle player-facing text, r.text -> cleaned text to store
##
## Reason codes: ok, empty, too_long, too_many_lines, invalid, slur, personal_phone, personal_email, personal_link,
##   personal_handle, personal_address, personal_postcode, personal_name, personal_location, personal_age,
##   spam_repeat, spam_caps.
## Pipeline: clean (control/zero-width chars, whitespace) -> length -> blocked terms on a normalised copy (case, accents,
##   Unicode look-alikes, leetspeak, spacing/punctuation inserted between letters, stretched letters) -> personal info
##   (digits kept as digits) -> spam.
## Data (blocked terms, allowed look-alike words, first names, place words): res://src/social/data/text_filter.json.
## Opts (Dictionary): own_name (the character's own name is never a "real name"), skip_caps (bool).

const DATA_PATH := "res://src/social/data/text_filter.json"
const LIMITS := {"bio": 300, "name": 20, "outfit": 24, "caption": 80}
const MAX_LINES := {"bio": 6, "name": 1, "outfit": 1, "caption": 2}
const CONTEXT_NOUN := {"bio": "Bios", "name": "Names", "outfit": "Outfit names", "caption": "Captions"}

const MESSAGES := {
	"empty": "Write something first.",
	"too_long": "%s can be up to %d characters.",
	"too_many_lines": "That's a lot of lines! Try fewer line breaks.",
	"invalid": "That uses characters we can't show.",
	"slur": "That includes words we don't allow in Hearthvale. Please keep it kind.",
	"personal_phone": "%s can't include personal details like phone numbers.",
	"personal_email": "%s can't include personal details like email addresses.",
	"personal_link": "%s can't include links or website addresses.",
	"personal_handle": "%s can't include social media handles or contact details.",
	"personal_address": "%s can't include personal details like addresses.",
	"personal_postcode": "%s can't include personal details like postcodes or zip codes.",
	"personal_name": "%s can't include real names. Your character name is perfect!",
	"personal_location": "%s can't say where you live in real life. Keep it to the valley!",
	"personal_age": "%s can't include your age or other personal details.",
	"spam_repeat": "That looks a bit repetitive. Try writing it a little differently.",
	"spam_caps": "Easy on the capitals! Try mostly lowercase.",
}

# --- look-alikes -> ascii (applied after lowercasing). Cyrillic / Greek / IPA / symbols commonly used to dodge filters.
const HOMOGLYPHS := {
	"а": "a", "в": "b", "е": "e", "ё": "e", "к": "k", "м": "m", "н": "h", "о": "o", "р": "p", "с": "c", "т": "t",
	"у": "y", "х": "x", "і": "i", "ї": "i", "ј": "j", "ѕ": "s", "ԁ": "d", "ɡ": "g", "ԛ": "q", "ԝ": "w", "һ": "h",
	"ӏ": "l", "п": "n", "г": "r", "ц": "u", "ь": "b", "з": "3", "ч": "4", "α": "a", "β": "b", "ε": "e", "η": "n",
	"ι": "i", "κ": "k", "ν": "v", "ο": "o", "ρ": "p", "τ": "t", "υ": "u", "χ": "x", "γ": "y", "ω": "w", "σ": "o",
	"ς": "s", "μ": "u", "ł": "l", "ø": "o", "đ": "d", "ħ": "h", "ı": "i", "ß": "ss", "æ": "ae", "œ": "oe", "þ": "p",
	"à": "a", "á": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ā": "a", "ă": "a", "ą": "a", "ç": "c", "ć": "c",
	"č": "c", "ď": "d", "è": "e", "é": "e", "ê": "e", "ë": "e", "ē": "e", "ė": "e", "ę": "e", "ě": "e", "ğ": "g",
	"ģ": "g", "ì": "i", "í": "i", "î": "i", "ï": "i", "ī": "i", "į": "i", "ķ": "k", "ĺ": "l", "ļ": "l", "ľ": "l",
	"ñ": "n", "ń": "n", "ņ": "n", "ň": "n", "ò": "o", "ó": "o", "ô": "o", "õ": "o", "ö": "o", "ō": "o", "ő": "o",
	"ŕ": "r", "ř": "r", "ś": "s", "š": "s", "ş": "s", "ș": "s", "ť": "t", "ţ": "t", "ț": "t", "ù": "u", "ú": "u",
	"û": "u", "ü": "u", "ū": "u", "ů": "u", "ű": "u", "ų": "u", "ý": "y", "ÿ": "y", "ź": "z", "ż": "z", "ž": "z",
	"¡": "i", "¢": "c", "€": "e", "£": "l", "¥": "y", "§": "s", "©": "c", "®": "r", "µ": "u", "×": "x",
}
# --- leetspeak (digit/symbol -> letter), used only for the blocked-terms pass. "1" is tried as both i and l.
const LEET := {"0": "o", "1": "i", "2": "z", "3": "e", "4": "a", "5": "s", "6": "g", "7": "t", "8": "b", "9": "g",
	"@": "a", "$": "s", "!": "i", "|": "l", "+": "t", "(": "c", "<": "c", "{": "c", "[": "c"}
const STRIP_CHARS := [0x200B, 0x200C, 0x200D, 0x2060, 0xFEFF, 0x00AD, 0x180E, 0x034F]
const SUFFIXES := "(s|es|z|ed|er|ers|ing|in|y|ie|ies|ish)?"

static var _loaded := false
static var _terms: Array = []        # [{re_word: RegEx, re_any: RegEx or null}]
static var _phrases: Array = []      # [RegEx] over the normalised space-joined text
static var _allow: Dictionary = {}
static var _first_names: Dictionary = {}
static var _place_ok: Dictionary = {}
static var _extra: Array = []        # test hook: innocuous extra terms
static var _re: Dictionary = {}

# ================================================================== public API
static func check(text: String, context: String = "bio", opts: Dictionary = {}) -> Dictionary:
	_ensure()
	var cleaned := clean(text, context)
	if cleaned.strip_edges() == "":
		return _res(false, "empty", context, cleaned)
	var limit: int = int(opts.get("max_len", LIMITS.get(context, 300)))
	if cleaned.length() > limit:
		return _res(false, "too_long", context, cleaned, limit)
	if cleaned.count("\n") + 1 > int(MAX_LINES.get(context, 6)):
		return _res(false, "too_many_lines", context, cleaned)
	if has_blocked_term(cleaned):
		return _res(false, "slur", context, cleaned)
	var why := personal_info(cleaned, opts)
	if why != "":
		return _res(false, why, context, cleaned)
	why = spam(cleaned, context, opts)
	if why != "":
		return _res(false, why, context, cleaned)
	return _res(true, "ok", context, cleaned)

## Convenience: "" when fine, otherwise the gentle message.
static func message_for(text: String, context: String = "bio", opts: Dictionary = {}) -> String:
	var r := check(text, context, opts)
	return "" if r.ok else String(r.message)

static func is_ok(text: String, context: String = "bio", opts: Dictionary = {}) -> bool:
	return bool(check(text, context, opts).ok)

## Removes control and invisible characters, trims each line, collapses runs of spaces and blank lines.
static func clean(text: String, context: String = "bio") -> String:
	var out := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c in STRIP_CHARS: continue
		if c == 0x0D: continue
		if c == 0x09: c = 0x20
		if c < 0x20 and c != 0x0A: continue
		if c >= 0x7F and c < 0xA0: continue
		if c >= 0x202A and c <= 0x202E: continue     # bidi overrides
		if c >= 0x2066 and c <= 0x2069: continue
		out += String.chr(c)
	if int(MAX_LINES.get(context, 6)) <= 1:
		out = out.replace("\n", " ")
	var lines := out.split("\n")
	var kept := PackedStringArray()
	var blank := 0
	for l in lines:
		var s := _rx("  +").sub(l.strip_edges(), " ", true)
		if s == "":
			blank += 1
			if blank > 1 or kept.is_empty(): continue
		else:
			blank = 0
		kept.append(s)
	return "\n".join(kept).strip_edges()

## Lowercase + look-alikes + accents (no leetspeak). Used for display-independent comparisons.
static func fold(text: String) -> String:
	var t := text.to_lower()
	var out := ""
	for i in t.length():
		var c := t.unicode_at(i)
		var ch := String.chr(c)
		if c >= 0xFF01 and c <= 0xFF5E:                      # fullwidth forms
			ch = String.chr(c - 0xFEE0).to_lower()
		elif c >= 0x1D400 and c <= 0x1D6A3:                  # mathematical alphanumerics (bold, italic, script...)
			var k := (c - 0x1D400) % 52
			ch = String.chr((0x61 + k - 26) if k >= 26 else (0x61 + k))
		elif c >= 0x1D7CE and c <= 0x1D7FF:                  # mathematical digits
			ch = String.chr(0x30 + (c - 0x1D7CE) % 10)
		elif c >= 0x24B6 and c <= 0x24CF:                    # circled capitals
			ch = String.chr(0x61 + c - 0x24B6)
		elif c >= 0x24D0 and c <= 0x24E9:                    # circled small
			ch = String.chr(0x61 + c - 0x24D0)
		elif c >= 0x1F130 and c <= 0x1F189:                  # squared / negative squared / circled latin
			ch = String.chr(0x61 + (c - 0x1F130) % 26)
		elif c >= 0x0300 and c <= 0x036F:                    # combining accents
			continue
		elif HOMOGLYPHS.has(ch):
			ch = HOMOGLYPHS[ch]
		out += ch
	return out

## Blocked terms (slurs / hate). Tries the text with "1" as i and as l.
static func has_blocked_term(text: String) -> bool:
	_ensure()
	var f := fold(text)
	if f.find("卐") >= 0 or f.find("卍") >= 0: return true
	if _rx("(?<![0-9])14\\s*[/.\\-]?\\s*88(?![0-9])").search(f): return true
	for one in ["i", "l"]:
		var tokens := _tokens(f, one)
		if _match_tokens(tokens): return true
	return false

## Personal-info reason code, or "".
static func personal_info(text: String, opts: Dictionary = {}) -> String:
	_ensure()
	var t := fold(text)          # lowercase + look-alikes; digits kept as digits
	var raw := text              # case kept (for capitalised-name / address rules)
	if _rx("(https?\\s*:\\s*/\\s*/|www\\s*\\.)").search(t): return "personal_link"
	if _rx("[a-z0-9._%+-]+\\s*(@|\\(at\\)|\\[at\\])\\s*[a-z0-9-]+\\s*(\\.|\\(dot\\)|\\[dot\\]|\\s+dot\\s+)\\s*[a-z]{2,}").search(t) \
			or _rx("[a-z0-9._%+-]{2,}\\s+at\\s+[a-z0-9-]+\\s+dot\\s+[a-z]{2,}").search(t):
		return "personal_email"
	var tld := "(com|net|org|io|gg|co|uk|tv|me|ly|xyz|app|dev|info|biz|de|fr|ru|us|ca|au|link|site|online|shop|store|live|fm|to|ie|nl|es|it|be|ch|se|no|pl|jp|cn|in|br|club|art|blog|page|gl|sh)"
	if _rx("(?<![a-z0-9])[a-z0-9][a-z0-9-]{1,}\\.%s(?![a-z0-9])" % tld).search(t) \
			or _rx("[a-z0-9-]{2,}\\s*(\\(dot\\)|\\[dot\\]|\\s+dot\\s+)\\s*%s(?![a-z])" % tld).search(t):
		return "personal_link"
	if _rx("(?<![a-z0-9_])@[a-z0-9_.]{2,}").search(t) \
			or _rx("(?<![a-z0-9])[a-z0-9_.]{2,32}#[0-9]{4}(?![0-9])").search(t) \
			or _rx("(?<![a-z])(discord|insta|instagram|ig|snap|snapchat|tiktok|twitter|twitch|telegram|whatsapp|kik|youtube|yt|steam|psn|xbox|xbl|fb|facebook|reddit|roblox|bnet|battlenet|bluesky|bsky)\\s*(id|name|tag|user|username|handle)?\\s*[:=]\\s*\\S+").search(t) \
			or _rx("(?<![a-z])(add|follow|find|dm|message|msg|hmu|text|call|contact|ring|whatsapp|snap|sub to|subscribe to)\\s+me\\s+(on|at|@|via)(?![a-z])").search(t) \
			or _rx("(?<![a-z])(my|our)\\s+(discord|insta|instagram|snap|snapchat|tiktok|twitter|twitch|telegram|whatsapp|kik|youtube|steam|psn|xbox|facebook|reddit|roblox|number|phone|mobile|cell|email|e-mail)\\s+(is|=|:|-)").search(t):
		return "personal_handle"
	if _is_phone(t): return "personal_phone"
	if _rx("(?<![a-z])(zip|zipcode|zip code|postcode|post code|postal code)(?![a-z])").search(t) \
			or _rx("(?<![a-z0-9])[a-z]{1,2}[0-9][a-z0-9]?\\s?[0-9](?!st|nd|rd|th)[a-z]{2}(?![a-z0-9])").search(t) \
			or _rx("(?<![a-z0-9])[a-z][0-9][a-z]\\s?[0-9][a-z][0-9](?![a-z0-9])").search(t) \
			or _rx("(?<![0-9])[0-9]{5}-[0-9]{4}(?![0-9])").search(t) \
			or _rx("(?<![A-Za-z])[A-Z]{2}\\s+[0-9]{5}(?![0-9])").search(raw):
		return "personal_postcode"
	if _is_address(t, raw): return "personal_address"
	if _rx("(?<![a-z])(i'?m|i am|im)\\s+[0-9]{1,2}\\s*(years|year|yrs|yr|yo|y/o|y\\.o\\.?)(?![a-z])").search(t) \
			or _rx("(?<![a-z])(age|aged|my age is)\\s*[:=-]?\\s*[0-9]{1,2}(?![0-9])").search(t) \
			or _rx("(?<![a-z])[0-9]{1,2}\\s*(yo|y/o)(?![a-z])").search(t) \
			or _rx("(?<![a-z])(my birthday is|born on|born in (19|20)[0-9]{2}|dob\\s*[:=])").search(t):
		return "personal_age"
	if _is_real_name(t, raw, String(opts.get("own_name", ""))): return "personal_name"
	if _is_location(t): return "personal_location"
	return ""

## Spam reason code, or "".
static func spam(text: String, context: String = "bio", opts: Dictionary = {}) -> String:
	var t := fold(text)
	if _rx("([a-z])\\1{6,}").search(t): return "spam_repeat"                 # 7+ of one letter
	if _rx("([^a-z0-9\\s])\\1{9,}").search(t): return "spam_repeat"          # 10+ of one symbol
	if _rx("([0-9])\\1{11,}").search(t): return "spam_repeat"
	if _rx("(?<![a-z])([a-z0-9']+)(\\W+\\1(?![a-z0-9'])){4,}").search(t): return "spam_repeat"  # same word 5x in a row
	if _rx("([a-z]{2,3})\\1{7,}").search(t): return "spam_repeat"            # "lolololololololol"
	if context != "name" and not opts.get("skip_caps", false):
		var letters := 0
		var caps := 0
		for i in text.length():
			var ch := text[i]
			if ch.to_lower() != ch.to_upper():
				letters += 1
				if ch == ch.to_upper(): caps += 1
		if letters >= 20 and float(caps) / float(letters) >= 0.75: return "spam_caps"
	return ""

## Test hook: extra innocuous terms matched exactly like the data list ("any" mode). Pass [] to clear.
static func set_extra_terms(terms: Array) -> void:
	_ensure()
	_extra = []
	for w in terms:
		_extra.append(_compile_term(String(w).to_lower(), true))

## Decoded blocked terms (tests build obfuscated samples from these; never shown to players).
static func data_terms() -> Array:
	_ensure()
	var d := _read_data()
	var out := []
	for e in d.get("terms", []):
		out.append({"t": _rot13(String(e.get("t", ""))), "m": String(e.get("m", "word"))})
	return out

static func data_phrases() -> Array:
	var out := []
	for p in _read_data().get("phrases", []): out.append(_rot13(String(p)))
	return out

static func reload() -> void:
	_loaded = false
	_ensure()

# ================================================================== internals
static func _res(ok: bool, reason: String, context: String, cleaned: String, limit: int = 0) -> Dictionary:
	var msg := ""
	if not ok:
		var tmpl: String = MESSAGES.get(reason, "That can't be used.")
		var noun: String = CONTEXT_NOUN.get(context, "That")
		if reason == "too_long": msg = tmpl % [noun, limit]
		elif tmpl.find("%s") >= 0: msg = tmpl % noun
		else: msg = tmpl
	return {"ok": ok, "reason": reason, "message": msg, "text": cleaned}

static func _rx(pattern: String) -> RegEx:
	var r: RegEx = _re.get(pattern)
	if r == null:
		r = RegEx.create_from_string(pattern)
		_re[pattern] = r
	return r

static func _read_data() -> Dictionary:
	if not FileAccess.file_exists(DATA_PATH): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return d if d is Dictionary else {}

static func _ensure() -> void:
	if _loaded: return
	_loaded = true
	_terms = []
	_phrases = []
	var d := _read_data()
	for e in d.get("terms", []):
		_terms.append(_compile_term(_rot13(String(e.get("t", ""))).to_lower(), String(e.get("m", "word")) == "any"))
	for p in d.get("phrases", []):
		var words := _rot13(String(p)).to_lower().split(" ", false)
		var parts := PackedStringArray()
		for w in words: parts.append(_letters_pattern(w))
		# phrase over tokens: words separated by spaces; also matched run-together
		_phrases.append(RegEx.create_from_string("(?<![a-z])" + " ?".join(parts) + "(?![a-z])"))
	_allow = {}
	for w in d.get("allow", []): _allow[String(w).to_lower()] = true
	_first_names = {}
	for w in d.get("first_names", []): _first_names[String(w).to_lower()] = true
	_place_ok = {}
	for w in d.get("place_words_ok", []): _place_ok[String(w).to_lower()] = true

## "abba" -> "a+b+b+a+" (stretched letters still match, but a doubled letter stays required).
static func _letters_pattern(w: String) -> String:
	var s := ""
	for ch in w:
		if ch >= "a" and ch <= "z": s += ch + "+"
		elif ch >= "0" and ch <= "9": s += ch + "+"
	return s

static func _compile_term(w: String, anywhere: bool) -> Dictionary:
	var p := _letters_pattern(w)
	return {"w": w, "word": RegEx.create_from_string("^" + p + SUFFIXES + "$"),
		"any": RegEx.create_from_string(p) if anywhere else null}

static func _rot13(s: String) -> String:
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x61 and c <= 0x7A: c = 0x61 + (c - 0x61 + 13) % 26
		elif c >= 0x41 and c <= 0x5A: c = 0x41 + (c - 0x41 + 13) % 26
		out += String.chr(c)
	return out

## Folded text -> tokens of letters after leetspeak. Separators: anything that isn't a letter or a leet symbol.
static func _tokens(f: String, one_as: String) -> PackedStringArray:
	var cur := ""
	var out := PackedStringArray()
	for ch in f:
		var c := ch
		if c == "1": c = one_as
		elif LEET.has(c): c = LEET[c]
		if c >= "a" and c <= "z":
			cur += c
		else:
			if cur != "": out.append(cur)
			cur = ""
	if cur != "": out.append(cur)
	return out

static func _match_tokens(tokens: PackedStringArray) -> bool:
	if tokens.is_empty(): return false
	var all_terms := _terms + _extra
	# 1. whole words (with common endings), skipping allow-listed look-alikes
	for tk in tokens:
		if _allow.has(tk): continue
		for e in all_terms:
			if (e.word as RegEx).search(tk): return true
	# 2. letters spread over single-letter tokens ("b r a m b l e" / "b.r.a.m"): every window of a run joined back up
	var run := PackedStringArray()
	for i in tokens.size() + 1:
		if i < tokens.size() and tokens[i].length() == 1:
			run.append(tokens[i])
			continue
		if run.size() >= 3 and _match_spread(run, all_terms): return true
		run = PackedStringArray()
	# 3. run-together text (spaces/punctuation inserted inside a word): only unambiguous "any" terms
	var joined := ""
	for tk in tokens:
		if _allow.has(tk): joined += "|"
		else: joined += tk
	for e in all_terms:
		if e.any != null:
			for part in joined.split("|", false):
				if (e.any as RegEx).search(part): return true
	# 4. phrases over the spaced token text
	var spaced := " ".join(tokens)
	for re in _phrases:
		if (re as RegEx).search(spaced): return true
	return false

static func _match_spread(run: PackedStringArray, all_terms: Array) -> bool:
	for a in run.size():
		var joined := ""
		for b in range(a, mini(run.size(), a + 24)):
			joined += run[b]
			if joined.length() < 3: continue
			for e in all_terms:
				if (e.word as RegEx).search(joined): return true
				if e.any != null and (e.any as RegEx).search(joined): return true
	return false

static func _is_phone(t: String) -> bool:
	# spelled-out digits ("five five five ...")
	var words := "(zero|oh|one|two|three|four|five|six|seven|eight|nine)"
	if _rx("(?<![a-z])%s([\\s,.-]+%s){6,}(?![a-z])" % [words, words]).search(t): return true
	for m in _rx("[+(]?[0-9][0-9\\s().-]{5,}[0-9]").search_all(t):
		var s: String = m.get_string()
		var digits := 0
		for ch in s:
			if ch >= "0" and ch <= "9": digits += 1
		if digits >= 9 and digits <= 15:
			# a plain big number with no separators and no + / leading 0 is more likely coins than a phone
			if s.is_valid_int() and not s.begins_with("0") and digits < 10: continue
			return true
		if digits >= 7 and _rx("(?<![0-9])(\\(?[0-9]{3}\\)?[\\s.-]?[0-9]{3}[\\s.-][0-9]{4}|[0-9]{3}[\\s.-][0-9]{4})(?![0-9])").search(s):
			return true
	return false

static func _is_address(t: String, raw: String) -> bool:
	if _rx("(?<![a-z])(my (home )?address|my house is on|my home address)(?![a-z])").search(t): return true
	var stop := "(?!(?:the|a|an|my|of|by|on|to|in|at|and|or|for|with|from|down|up|near|our|your|this|that)\\b)"
	var strong := "(road|rd|street|str|lane|ln|avenue|ave|boulevard|blvd|crescent|cres|terrace|highway|hwy)"
	if _rx("(?<![0-9a-z])[0-9]{1,5}[a-z]?,?\\s+%s[a-z']+(\\s+%s[a-z']+)?\\s+%s\\.?(?![a-z])" % [stop, stop, strong]).search(t):
		return true
	var weak := "(Way|Close|Drive|Court|Place|Grove|Row|Park|Hill|Walk|Square|Gardens|Mews|Parade|Rise|View|Street|Road|Lane|Avenue|St|Rd|Ln|Ave)"
	if _rx("(?<![0-9A-Za-z])[0-9]{1,5}[a-zA-Z]?,?\\s+([A-Z][A-Za-z'-]+\\s+){1,3}%s\\.?(?![A-Za-z])" % weak).search(raw):
		return true
	return false

static func _is_real_name(t: String, raw: String, own: String) -> bool:
	var own_words := {}
	for w in fold(own).split(" ", false): own_words[w] = true
	if _rx("(?<![a-z])(my real name|real name is|irl name|name irl|my name irl|my full name|my surname|my last name)(?![a-z])").search(t): return true
	var m := _rx("(?<![a-z])(my name is|my name's|name\\s*:)\\s+([a-z'-]+)(\\s+([a-z'-]+))?").search(t)
	if m:
		var first := m.get_string(2)
		if not own_words.has(first) and not _place_ok.has(first): return true
	# "I'm <First> <Last>" / "this is <First> <Last>" where First is a common real first name and Last is capitalised
	var rm := _rx("(?<![A-Za-z])(?:[Ii]'?m|I am|[Tt]his is|[Ii]t'?s|[Hh]i,? [Ii]'?m|[Cc]all me)\\s+([A-Z][a-z'-]+)\\s+([A-Z][a-z'-]+)").search(raw)
	if rm:
		var a := rm.get_string(1).to_lower()
		var b := rm.get_string(2).to_lower()
		if _first_names.has(a) and not (own_words.has(a) and own_words.has(b)): return true
	return false

static func _is_location(t: String) -> bool:
	var m := _rx("(?<![a-z])(i live in|i live near|i live at|i'?m from|im from|i am from|i'?m based in|im based in|i am based in|based in|located in|living in|my hometown is|my town is|my city is|i grew up in)\\s+([a-z'-]+)").search(t)
	if m == null: return false
	var nxt := m.get_string(2)
	return not _place_ok.has(nxt)
