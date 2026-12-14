import XCTest
@testable import MilitasdrawCore

final class FreehandTests: XCTestCase {
    private func outline(_ kind: ElementKind) -> [Point] {
        (0...120).map { i in
            let angle = Double(i) * 2 * .pi / 120
            let x = cos(angle), y = sin(angle)
            let divisor: Double
            switch kind {
            case .rectangle: divisor = max(abs(x), abs(y))
            case .diamond: divisor = abs(x) + abs(y)
            default: divisor = 1
            }
            let noise = 1 + 0.015 * sin(angle * 13)
            return Point(200 + 100 * x / divisor * noise, 300 + 60 * y / divisor * noise)
        }
    }
    func testRecognizesNoisyOutlinesInBothDirections() {
        for kind: ElementKind in [.rectangle, .ellipse, .diamond] {
            for reverse in [false, true] {
                let points = reverse ? Array(outline(kind).reversed()) : outline(kind)
                var ink = Element(kind: .pen, start: points[0], end: points.last!, points: points, color: "FF0000", width: 4)
                let id = ink.id, bounds = ink.bounds
                ink.recognizeFreehandShape()
                XCTAssertEqual(ink.kind, kind)
                XCTAssertEqual(ink.id, id)
                XCTAssertEqual(ink.bounds, bounds)
                XCTAssertEqual(ink.color, "FF0000")
                XCTAssertEqual(ink.width, 4)
                XCTAssertTrue(ink.points.isEmpty)
            }
        }
    }
    func testPreservesOpenTinyAndRetracedStrokes() {
        let circle = outline(.ellipse)
        let strokes = [Array(circle.prefix(90)), circle.map { Point($0.x / 100, $0.y / 100) },
                       circle + circle, (0...100).map { Point(Double($0), 0) },
                       [Point(0, 0)], circle + Array(circle.reversed())]
        for points in strokes {
            var ink = Element(kind: .pen, start: points[0], end: points.last!, points: points)
            let original = ink
            ink.recognizeFreehandShape()
            XCTAssertEqual(ink, original)
        }
    }

    func testResizingInkScalesEverySampleAroundTheOppositeCorner() {
        let points = [Point(30, 20), Point(10, 40), Point(20, 10), Point(50, 30)]
        var ink = Element(kind: .pen, start: points[0], end: points[3], points: points)
        ink.resize(corner: .bottomLeft, dx: -40, dy: 30)
        XCTAssertEqual(ink.points, [Point(10, 30), Point(-30, 70), Point(-10, 10), Point(50, 50)])
        XCTAssertEqual(ink.start, ink.points.first)
        XCTAssertEqual(ink.end, ink.points.last)
        XCTAssertEqual(ink.bounds, CGRect(x: -30, y: 10, width: 80, height: 60))
    }

    func testResizingFlatStrokeAcrossFixedCornerKeepsItFlat() {
        let points = [Point(4, 12), Point(4, 20), Point(4, 28)]
        var ink = Element(kind: .pen, start: points[0], end: points[2], points: points)
        ink.resize(corner: .bottomRight, dx: 10, dy: -32)
        XCTAssertEqual(ink.points, [Point(4, 12), Point(4, 4), Point(4, -4)])
    }
    func testRectangleWithSlopingBottomAndLeadInFromReportedExample() {
        let vertices = [Point(69, 46), Point(73, 60), Point(73, 171), Point(120, 171),
                        Point(155, 174), Point(210, 183), Point(290, 201), Point(370, 218),
                        Point(375, 80), Point(355, 78), Point(73, 78)]
        let stroke = zip(vertices, vertices.dropFirst()).flatMap { a, b in
            (0..<20).map { i in
                let t = Double(i) / 20
                return Point(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
            }
        } + [vertices.last!]
        for reversed in [false, true] {
            let points = reversed ? Array(stroke.reversed()) : stroke
            var ink = Element(kind: .pen, start: points[0], end: points.last!, points: points)
            ink.recognizeFreehandShape()
            XCTAssertEqual(ink.kind, .rectangle)
        }
    }

    func testRoughShapesWithSmallClosureGapsAcrossSizesAndDirections() {
        for kind: ElementKind in [.rectangle, .ellipse, .diamond] {
            let rough = outline(kind).enumerated().map { i, point in
                let angle = Double(i) * 2 * .pi / 120
                return Point(point.x + 8 * sin(3 * angle), point.y + 6 * sin(2 * angle))
            }
            for scale in [0.4, 1.0, 3.0] {
                for reverse in [false, true] {
                    let stroke = Array(rough.dropLast(9)).map { Point($0.x * scale - 400, $0.y * scale - 500) }
                    let points = reverse ? Array(stroke.reversed()) : stroke
                    var ink = Element(kind: .pen, start: points[0], end: points.last!, points: points)
                    ink.recognizeFreehandShape()
                    XCTAssertEqual(ink.kind, kind, "Expected \(kind) at scale \(scale), reversed: \(reverse)")
                }
            }
        }
    }

    func testConversionSupportsUndoAndPersistence() throws {
        let points = outline(.diamond)
        var ink = Element(kind: .pen, start: points[0], end: points.last!, points: points)
        let before = Drawing()
        ink.recognizeFreehandShape()
        let after = Drawing(elements: [ink])
        var history = History()
        history.record(before, after: after)
        XCTAssertEqual(history.undo(after), before)
        XCTAssertEqual(history.redo(before), after)
        XCTAssertEqual(try JSONDecoder().decode(Drawing.self, from: JSONEncoder().encode(after)), after)
    }
}
