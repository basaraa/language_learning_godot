extends RefCounted

const SYLLABLES := {
	"a":"あ","i":"い","u":"う","e":"え","o":"お",
	"ka":"か","ki":"き","ku":"く","ke":"け","ko":"こ",
	"sa":"さ","shi":"し","si":"し","su":"す","se":"せ","so":"そ",
	"ta":"た","chi":"ち","ti":"ち","tsu":"つ","tu":"つ","te":"て","to":"と",
	"na":"な","ni":"に","nu":"ぬ","ne":"ね","no":"の",
	"ha":"は","hi":"ひ","fu":"ふ","hu":"ふ","he":"へ","ho":"ほ",
	"ma":"ま","mi":"み","mu":"む","me":"め","mo":"も",
	"ya":"や","yu":"ゆ","yo":"よ","ra":"ら","ri":"り","ru":"る","re":"れ","ro":"ろ",
	"wa":"わ","wi":"うぃ","we":"うぇ","wo":"を","n":"ん",
	"ga":"が","gi":"ぎ","gu":"ぐ","ge":"げ","go":"ご",
	"za":"ざ","ji":"じ","zi":"じ","zu":"ず","ze":"ぜ","zo":"ぞ",
	"da":"だ","di":"ぢ","du":"づ","de":"で","do":"ど",
	"ba":"ば","bi":"び","bu":"ぶ","be":"べ","bo":"ぼ",
	"pa":"ぱ","pi":"ぴ","pu":"ぷ","pe":"ぺ","po":"ぽ",
	"kya":"きゃ","kyu":"きゅ","kyo":"きょ","gya":"ぎゃ","gyu":"ぎゅ","gyo":"ぎょ",
	"sha":"しゃ","shu":"しゅ","sho":"しょ","sya":"しゃ","syu":"しゅ","syo":"しょ",
	"ja":"じゃ","ju":"じゅ","jo":"じょ","jya":"じゃ","jyu":"じゅ","jyo":"じょ",
	"cha":"ちゃ","chu":"ちゅ","cho":"ちょ","tya":"ちゃ","tyu":"ちゅ","tyo":"ちょ",
	"nya":"にゃ","nyu":"にゅ","nyo":"にょ","hya":"ひゃ","hyu":"ひゅ","hyo":"ひょ",
	"mya":"みゃ","myu":"みゅ","myo":"みょ","rya":"りゃ","ryu":"りゅ","ryo":"りょ",
	"bya":"びゃ","byu":"びゅ","byo":"びょ","pya":"ぴゃ","pyu":"ぴゅ","pyo":"ぴょ",
	"fa":"ふぁ","fi":"ふぃ","fe":"ふぇ","fo":"ふぉ","fyu":"ふゅ",
	"she":"しぇ","je":"じぇ","che":"ちぇ","tsa":"つぁ","tsi":"つぃ","tse":"つぇ","tso":"つぉ",
	"va":"ゔぁ","vi":"ゔぃ","vu":"ゔ","ve":"ゔぇ","vo":"ゔぉ",
}
const SPELLINGS := {
	"konnichiwa":"こんにちは", "konbanwa":"こんばんは", "konnichiha":"こんにちは",
	"ohayoo":"おはよう", "sayonara":"さようなら", "arigato":"ありがとう",
}
static var word_pattern: RegEx = RegEx.create_from_string("[A-Za-zāīūēōâîûêô]+(?:['’][A-Za-zāīūēōâîûêô]+)*")


static func hiragana(text: String, particles: bool = true) -> String:
	var result := ""
	var offset := 0
	for token in word_pattern.search_all(text):
		var start := token.get_start()
		result += text.substr(offset, start - offset)
		offset = token.get_end()
		var value := token.get_string()
		var lower := value.to_lower()
		var surrounded := start > 0 and text[start - 1] == " " and offset < text.length() and text[offset] == " "
		if particles and surrounded and lower in ["wa", "o", "e"]:
			result += {"wa":"は","o":"を","e":"へ"}[lower]
		elif value in ["X", "Y", "Z", "A", "B", "CD", "DVD", "JR", "JLPT", "NHK", "TV", "PC"]:
			result += value
		else:
			result += _syllables(value)
	result += text.substr(offset)
	var converted := ""
	for character in result:
		var code := character.unicode_at(0)
		converted += String.chr(code - 96) if code >= 0x30a1 and code <= 0x30f6 else character
	return converted


static func _syllables(original: String) -> String:
	var source := original.to_lower()
	for pair in ["āaa", "īii", "ūuu", "ēee", "ōou", "âaa", "îii", "ûuu", "êee", "ôou"]:
		source = source.replace(pair.left(1), pair.substr(1))
	if SPELLINGS.has(source):
		return SPELLINGS[source]
	var result := ""
	var index := 0
	while index < source.length():
		var character := source[index]
		var next := source.substr(index + 1, 1)
		if character == "n" and next in ["'", "’"]:
			result += "ん"
			index += 2
			continue
		if not next.is_empty() and character in "bcdfghjkpqrstvwxyz" and (next == character or source.substr(index, 3) == "tch"):
			result += "っ"
			index += 1
			continue
		var length := mini(3, source.length() - index)
		while length > 0 and not SYLLABLES.has(source.substr(index, length)):
			length -= 1
		if length == 0:
			return original
		result += SYLLABLES[source.substr(index, length)]
		index += length
	return result


static func normalize(value: String) -> String:
	var result := value.to_lower().strip_edges()
	for punctuation in [" ", "　", "。", "、", ".", ",", "?", "？", "!", "！", "・", "(", ")", "'", "’"]:
		result = result.replace(punctuation, "")
	return result
