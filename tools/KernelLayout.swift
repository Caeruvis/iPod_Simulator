// Apply whitespace edits using Swift syntax nodes, leaving strings and comments intact.
import Foundation
import SwiftParser
import SwiftSyntax

struct Edit {
	let start: Int
	let end: Int
	let replacement: [UInt8]
}

final class Layout: SyntaxVisitor {
	let source: [UInt8]
	let braces_only: Bool
	var edits: [Edit] = []

	init(source: [UInt8], braces_only: Bool)
	{
		self.source = source
		self.braces_only = braces_only
		super.init(viewMode: .sourceAccurate)
	}

	func whitespace(_ start: Int, _ end: Int, _ replacement: String)
	{
		guard start <= end,
			source[start ..< end].allSatisfy({
				[9, 10, 13, 32].contains($0)
			})
		else {
			return
		}
		if Array(source[start ..< end]) != Array(replacement.utf8) {
			edits.append(
				Edit(
					start: start, end: end,
					replacement: Array(replacement.utf8)))
		}
	}

	func move_brace(
		_ body: CodeBlockSyntax?, declaration: some SyntaxProtocol
	)
	{
		guard braces_only, let body,
			let previous = body.leftBrace.previousToken(
				viewMode: .sourceAccurate)
		else {
			return
		}
		let start = declaration.positionAfterSkippingLeadingTrivia
			.utf8Offset
		let line_start =
			source[..<start].lastIndex(of: 10).map { $0 + 1 } ?? 0
		let indent = source[line_start ..< start].prefix {
			$0 == 9 || $0 == 32
		}
		whitespace(
			previous.endPositionBeforeTrailingTrivia.utf8Offset,
			body.leftBrace.positionAfterSkippingLeadingTrivia
				.utf8Offset,
			"\n" + String(decoding: indent, as: UTF8.self))
	}

	override func visit(_ node: FunctionDeclSyntax)
		-> SyntaxVisitorContinueKind
	{
		move_brace(node.body, declaration: node)
		return .visitChildren
	}

	override func visit(_ node: InitializerDeclSyntax)
		-> SyntaxVisitorContinueKind
	{
		move_brace(node.body, declaration: node)
		return .visitChildren
	}

	override func visit(_ node: DeinitializerDeclSyntax)
		-> SyntaxVisitorContinueKind
	{
		move_brace(node.body, declaration: node)
		return .visitChildren
	}

	override func visit(_ node: CodeBlockSyntax)
		-> SyntaxVisitorContinueKind
	{
		if braces_only, let parent = node.parent,
			![
				SyntaxKind.functionDecl, .initializerDecl,
				.deinitializerDecl
			].contains(parent.kind),
			let previous = node.leftBrace.previousToken(
				viewMode: .sourceAccurate) {
			whitespace(
				previous.endPositionBeforeTrailingTrivia
					.utf8Offset,
				node.leftBrace
					.positionAfterSkippingLeadingTrivia
					.utf8Offset, " ")
		}
		if !braces_only, let first = node.statements.first,
			let last = node.statements.last {
			let begin = node.leftBrace
				.endPositionBeforeTrailingTrivia.utf8Offset
			let end = first.positionAfterSkippingLeadingTrivia
				.utf8Offset
			if !source[begin ..< end].contains(10) {
				whitespace(begin, end, "\n")
			}
			let close = node.rightBrace
				.positionAfterSkippingLeadingTrivia.utf8Offset
			let last_end = last.endPositionBeforeTrailingTrivia
				.utf8Offset
			if !source[last_end ..< close].contains(10) {
				whitespace(last_end, close, "\n")
			}
		}
		return .visitChildren
	}

	override func visit(_ node: SwitchExprSyntax)
		-> SyntaxVisitorContinueKind
	{
		if braces_only,
			let previous = node.leftBrace.previousToken(
				viewMode: .sourceAccurate) {
			whitespace(
				previous.endPositionBeforeTrailingTrivia
					.utf8Offset,
				node.leftBrace
					.positionAfterSkippingLeadingTrivia
					.utf8Offset, " ")
		}
		return .visitChildren
	}

	override func visit(_ node: SwitchCaseSyntax)
		-> SyntaxVisitorContinueKind
	{
		if !braces_only, let first = node.statements.first {
			let begin = node.label.endPositionBeforeTrailingTrivia
				.utf8Offset
			let end = first.positionAfterSkippingLeadingTrivia
				.utf8Offset
			if !source[begin ..< end].contains(10) {
				whitespace(begin, end, "\n")
			}
		}
		return .visitChildren
	}
}

let braces_only = CommandLine.arguments.contains("--braces")
for path in CommandLine.arguments.dropFirst().filter({ !$0.hasPrefix("--") }) {
	var source = [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
	let tree = Parser.parse(source: String(decoding: source, as: UTF8.self))
	guard !tree.hasError else {
		FileHandle.standardError.write(
			Data("Invalid Swift syntax: \(path)\n".utf8))
		exit(1)
	}
	let layout = Layout(source: source, braces_only: braces_only)
	layout.walk(tree)
	for edit in layout.edits.sorted(by: { $0.start > $1.start }) {
		source.replaceSubrange(
			edit.start ..< edit.end, with: edit.replacement)
	}
	try Data(source).write(to: URL(fileURLWithPath: path))
}
