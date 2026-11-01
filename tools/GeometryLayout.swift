// Return outer GeometryReader calls so they can use Swift formatting independently.
import Foundation
import SwiftParser
import SwiftSyntax

final class GeometryRegions: SyntaxVisitor {
    var regions: [[String: Int]] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard node.calledExpression.trimmedDescription == "GeometryReader" else {
            return .visitChildren
        }
        regions.append([
            "start": node.positionAfterSkippingLeadingTrivia.utf8Offset,
            "end": node.endPositionBeforeTrailingTrivia.utf8Offset
        ])
        return .skipChildren
    }
}

for path in CommandLine.arguments.dropFirst() {
    let source = try String(contentsOfFile: path, encoding: .utf8)
    let tree = Parser.parse(source: source)
    let visitor = GeometryRegions(viewMode: .sourceAccurate)
    visitor.walk(tree)
    let output: [String: Any] = ["path": path, "regions": visitor.regions]
    let data = try JSONSerialization.data(withJSONObject: output, options: [.sortedKeys])
    print(String(decoding: data, as: UTF8.self))
}
