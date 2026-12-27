import SwiftUI

extension ShellFinish {
	/// All three shells use the project's original silver swatch.
	var caseColor: Color { self == .silver ? Color(.silver) : color }

	/// The rolled aluminum edges and the thin, polished keys are shared by Shuffle and nano.
	var caseSurface: LinearGradient {
		LinearGradient(
			stops: [
				.init(color: .gray, location: 0),
				.init(color: caseColor, location: 0.08),
				.init(color: caseColor, location: 0.92),
				.init(color: .gray, location: 1)
			], startPoint: .leading, endPoint: .trailing)
	}

	var keySurface: LinearGradient {
		LinearGradient(
			stops: [
				.init(color: caseColor, location: 0),
				.init(color: .white, location: 0.48),
				.init(color: .white, location: 0.52),
				.init(color: caseColor, location: 1)
			], startPoint: .leading, endPoint: .trailing)
	}
}
