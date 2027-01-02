import Foundation
import NaturalLanguage

/// Detect phrases rather than assigning one language to a title and artist.
/// Keep adjoining kanji and kana together (e.g. 感情グラス). A space or
/// punctuation can separate a Chinese phrase from a Japanese one.
struct SpeechRun: Equatable {
	var text: String
	let language: String

	private enum Script: Equatable {
		case han, japanese, korean, latin
		case other(UInt32)
		init?(_ character: Character)
		{
			guard let scalar = character.unicodeScalars.first,
				character.isLetter
			else {
				return nil
			}
			switch scalar.value {
			case 0x3040 ... 0x30FF, 0x31F0 ... 0x31FF,
				0xFF66 ... 0xFF9F:
				self = .japanese
			case 0x3400 ... 0x9FFF, 0xF900 ... 0xFAFF,
				0x20000 ... 0x323AF:
				self = .han
			case 0x1100 ... 0x11FF, 0x3130 ... 0x318F,
				0xAC00 ... 0xD7AF:
				self = .korean
			case 0x41 ... 0x024F, 0x1E00 ... 0x1EFF,
				0xFF21 ... 0xFF5A:
				self = .latin
			default:
				self = .other(scalar.value >> 8)
			}
		}

		func language(for phrase: String) -> String
		{
			switch self {
			case .japanese:
				return "ja-JP"
			case .korean:
				return "ko-KR"
			case .han:
				let detected =
					NLLanguageRecognizer.dominantLanguage(
						for: phrase)
				if detected == .japanese {
					return "ja-JP"
				}
				// Short shared phrases such as 你好 are often classified as
				// traditional regardless of locale. Prefer mainland Mandarin
				// unless the run actually uses traditional forms.
				if detected == .traditionalChinese,
					let simplified =
						phrase.applyingTransform(
							StringTransform(
								"Hant-Hans"),
							reverse: false),
					simplified != phrase {
					return "zh-TW"
				}
				return "zh-CN"
			case .latin:
				let letters = phrase.filter(\.isLetter)
				guard
					letters.count > 5
						|| letters.contains(where: {
							!$0.isASCII
						})
				else {
					return "en-US"
				}
				let recognizer = NLLanguageRecognizer()
				recognizer.processString(phrase)
				if let best = recognizer.languageHypotheses(
					withMaximum: 1
				).first,
					best.value >= 0.72,
					best.key != .english,
					best.key != .undetermined {
					return best.key.rawValue
				}
				return "en-US"
			case .other(let block):
				let fallback: String
				switch block {
				case 0x03:
					fallback = "el-GR"
				case 0x04:
					fallback = "ru-RU"
				case 0x05:
					fallback = "he-IL"
				case 0x06:
					fallback = "ar-SA"
				case 0x09:
					fallback = "hi-IN"
				case 0x0E:
					fallback = "th-TH"
				default:
					fallback = "en-US"
				}
				let recognizer = NLLanguageRecognizer()
				recognizer.processString(phrase)
				guard
					let best =
						recognizer.languageHypotheses(
							withMaximum: 1
						).first,
					best.key != .undetermined,
					best.value >= 0.7
				else {
					return fallback
				}
				return best.key.rawValue
			}
		}
	}

	static func split(_ string: String) -> [Self]
	{
		var result: [Self] = []
		var script: Script?
		var phrase = ""
		var separated = false
		func append()
		{
			guard !phrase.isEmpty else {
				return
			}
			let language =
				script?.language(for: phrase) ?? result.last?
				.language ?? "zh-CN"
			if result.last?.language == language {
				result[result.count - 1].text += phrase
			} else {
				result.append(
					Self(text: phrase, language: language))
			}
			phrase = ""
			script = nil
		}
		for character in string {
			guard let next = Script(character) else {
				phrase.append(character)
				if ",，、;；|/—–:：!?！？()（）【】「」".contains(character) {
					if script != nil || !result.isEmpty {
						append()
					}
				}
				separated =
					character.isWhitespace
					|| character.isPunctuation
				continue
			}
			if let current = script, current != next {
				switch (current, next) {
				case (.han, .japanese), (.japanese, .han):
					if separated {
						append()
					} else {
						script = .japanese
					}
				case (.han, .korean), (.korean, .han):
					if separated {
						append()
					} else {
						script = .korean
					}
				default:
					append()
				}
			}
			if script == nil {
				script = next
			}
			phrase.append(character)
			separated = false
		}
		append()
		return result
	}
}
