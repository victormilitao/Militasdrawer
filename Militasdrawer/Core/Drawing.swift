import Foundation
import CoreGraphics

enum ElementKind: String, Codable, CaseIterable { case rectangle, ellipse, diamond, arrow, pen, text }
enum ArrowEndpoint { case start, end }
enum ResizeCorner: CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
    func point(in bounds: CGRect) -> Point {
        Point(self == .topLeft || self == .bottomLeft ? bounds.minX : bounds.maxX,
              self == .topLeft || self == .topRight ? bounds.minY : bounds.maxY)
    }
    var opposite: ResizeCorner {
        switch self {
        case .topLeft: .bottomRight
        case .topRight: .bottomLeft
        case .bottomLeft: .topRight
        case .bottomRight: .topLeft
        }
    }
}
struct Point: Codable, Equatable {
    var x: Double; var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    var cg: CGPoint { CGPoint(x: x, y: y) }
    func moved(_ dx: Double, _ dy: Double) -> Point { Point(x + dx, y + dy) }
}
struct Element: Codable, Equatable, Identifiable {
    var id = UUID()
    var kind: ElementKind
    var start: Point
    var end: Point
    var points: [Point] = []
    var text = ""
    var color = "27364B"
    var width: Double = 2.5
    var source: UUID?
    var target: UUID?
    var bounds: CGRect {
        let ps = kind == .pen && !points.isEmpty ? points : [start, end]
        let xs = ps.map(\.x), ys = ps.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }
    var isShape: Bool { [.rectangle, .ellipse, .diamond].contains(kind) }
    var hasResizeCorners: Bool { isShape || kind == .pen }
    mutating func resize(corner: ResizeCorner, dx: Double, dy: Double) {
        guard hasResizeCorners else { return }
        let box = bounds
        let fixed = corner.opposite.point(in: box)
        let handle = corner.point(in: box)
        if kind == .pen {
            let scaleX = box.width == 0 ? 1 : 1 + dx / (handle.x - fixed.x)
            let scaleY = box.height == 0 ? 1 : 1 + dy / (handle.y - fixed.y)
            func scaled(_ p: Point) -> Point {
                Point(fixed.x + (p.x - fixed.x) * scaleX, fixed.y + (p.y - fixed.y) * scaleY)
            }
            start = scaled(start)
            end = scaled(end)
            points = points.map(scaled)
        } else {
            start = fixed
            end = handle.moved(dx, dy)
        }
    }
    mutating func move(dx: Double, dy: Double) {
        start = start.moved(dx, dy); end = end.moved(dx, dy)
        points = points.map { $0.moved(dx, dy) }
    }
    func anchor(toward p: Point) -> Point {
        let b = bounds, cx = b.midX, cy = b.midY
        let dx = p.x - cx, dy = p.y - cy
        let rx = max(b.width / 2, 1), ry = max(b.height / 2, 1)
        guard abs(dx) + abs(dy) > 0.001 else { return Point(cx, cy) }
        let divisor: Double
        switch kind {
        case .ellipse: divisor = sqrt(pow(dx / rx, 2) + pow(dy / ry, 2))
        case .diamond: divisor = abs(dx) / rx + abs(dy) / ry
        default: divisor = max(abs(dx) / rx, abs(dy) / ry)
        }
        return Point(cx + dx / divisor, cy + dy / divisor)
    }
}
struct Drawing: Codable, Equatable {
    var version = 1
    var elements: [Element] = []
    func selectionBounds(for element: Element) -> CGRect {
        guard element.kind == .arrow else { return element.bounds }
        let (a, b) = endpoints(for: element)
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
    }
    func elements(enclosedBy area: CGRect) -> Set<UUID> {
        Set(elements.filter { element in
            let b = selectionBounds(for: element)
            return area.minX <= b.minX && area.maxX >= b.maxX && area.minY <= b.minY && area.maxY >= b.maxY
        }.map(\.id))
    }
    /// Copy one object, freezing connected arrows at their visible endpoints.
    mutating func duplicate(_ id: UUID) -> UUID? {
        guard var copy = elements.first(where: { $0.id == id }) else { return nil }
        if copy.kind == .arrow {
            let ends = endpoints(for: copy)
            copy.start = ends.0; copy.end = ends.1
            copy.source = nil; copy.target = nil
        }
        copy.id = UUID()
        elements.append(copy)
        return copy.id
    }
    mutating func moveSelection(_ ids: Set<UUID>, dx: Double, dy: Double) {
        let original = self
        for i in elements.indices where ids.contains(elements[i].id) {
            if elements[i].kind == .arrow {
                let ends = original.endpoints(for: elements[i])
                elements[i].start = ends.0
                elements[i].end = ends.1
                if let source = elements[i].source, !ids.contains(source) { elements[i].source = nil }
                if let target = elements[i].target, !ids.contains(target) { elements[i].target = nil }
            }
            elements[i].move(dx: dx, dy: dy)
        }
    }
    mutating func reconnectArrow(_ id: UUID, endpoint: ArrowEndpoint, at point: Point, shapeID: UUID?) {
        guard let i = elements.firstIndex(where: { $0.id == id && $0.kind == .arrow }) else { return }
        let ends = endpoints(for: elements[i])
        let connection = elements.first { $0.id == shapeID && $0.isShape }?.id
        elements[i].start = ends.0
        elements[i].end = ends.1
        switch endpoint {
        case .start:
            elements[i].start = point
            elements[i].source = connection
        case .end:
            elements[i].end = point
            elements[i].target = connection
        }
    }
    func endpoints(for e: Element) -> (Point, Point) {
        let source = elements.first { $0.id == e.source && $0.isShape }
        let target = elements.first { $0.id == e.target && $0.isShape }
        let a = source.map { Point($0.bounds.midX, $0.bounds.midY) } ?? e.start
        let b = target.map { Point($0.bounds.midX, $0.bounds.midY) } ?? e.end
        return (source?.anchor(toward: b) ?? a, target?.anchor(toward: a) ?? b)
    }
    mutating func remove(_ id: UUID) {
        // Freeze connected endpoints before deleting the shape.
        for i in elements.indices where elements[i].source == id || elements[i].target == id {
            let (a, b) = endpoints(for: elements[i])
            elements[i].start = a; elements[i].end = b
            if elements[i].source == id { elements[i].source = nil }
            if elements[i].target == id { elements[i].target = nil }
        }
        elements.removeAll { $0.id == id }
    }
}
struct History {
    private(set) var past: [Drawing] = []
    private(set) var future: [Drawing] = []
    mutating func record(_ before: Drawing, after: Drawing) {
        guard before != after else { return }
        past.append(before); if past.count > 100 { past.removeFirst() }; future.removeAll()
    }
    mutating func undo(_ current: Drawing) -> Drawing {
        guard let previous = past.popLast() else { return current }
        future.append(current); return previous
    }
    mutating func redo(_ current: Drawing) -> Drawing {
        guard let next = future.popLast() else { return current }
        past.append(current); return next
    }
}

struct SavedDrawing: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var updatedAt = Date()
    var drawing = Drawing()
}

struct DrawingArchive: Codable {
    var version = 1
    var drawings: [SavedDrawing] = []
    var activeID: UUID?

    var recent: [SavedDrawing] { drawings.sorted { $0.updatedAt > $1.updatedAt } }
    var active: SavedDrawing? { drawings.first { $0.id == activeID } }

    mutating func create(drawing: Drawing = Drawing(), name: String? = nil) {
        let entry = SavedDrawing(name: name ?? "Untitled \(drawings.count + 1)", drawing: drawing)
        drawings.append(entry)
        activeID = entry.id
    }

    mutating func update(_ drawing: Drawing, at date: Date = Date()) {
        guard let index = drawings.firstIndex(where: { $0.id == activeID }), drawings[index].drawing != drawing else { return }
        drawings[index].drawing = drawing
        drawings[index].updatedAt = date
    }

    mutating func delete(_ id: UUID) {
        drawings.removeAll { $0.id == id }
        if activeID == id { activeID = recent.first?.id }
    }

    func validate() throws {
        guard version == 1,
              Set(drawings.map(\.id)).count == drawings.count,
              drawings.allSatisfy({ $0.drawing.version == 1 }),
              (drawings.isEmpty ? activeID == nil : active != nil) else {
            throw CocoaError(.fileReadCorruptFile)
        }
    }
}

extension Element {
    /// Recognize a single closed outline; uncertain or open strokes remain editable ink.
    mutating func recognizeFreehandShape() {
        guard kind == .pen, points.count >= 8,
              points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return }
        func distance(_ a: Point, _ b: Point) -> Double { hypot(a.x - b.x, a.y - b.y) }
        var outline = points
        let totalLength = zip(points, points.dropFirst()).reduce(0.0) { $0 + distance($1.0, $1.1) }
        // A short lead-in or overshoot should not enlarge the fitted shape.
        // Trim only when the other endpoint actually meets that part of the stroke.
        let closureTolerance = min(bounds.width, bounds.height) * 0.12
        if distance(points[0], points.last!) > closureTolerance {
            var bestDistance = closureTolerance
            var first = 0, last = points.count - 1
            var walked = 0.0
            for i in 1..<points.count {
                walked += distance(points[i - 1], points[i])
                if walked > totalLength * 0.15 { break }
                let gap = distance(points[i], points.last!)
                if gap < bestDistance { bestDistance = gap; first = i }
            }
            walked = 0
            for i in stride(from: points.count - 2, through: 0, by: -1) {
                walked += distance(points[i], points[i + 1])
                if walked > totalLength * 0.15 { break }
                let gap = distance(points[0], points[i])
                if gap < bestDistance { bestDistance = gap; first = 0; last = i }
            }
            outline = Array(points[first...last])
        }
        let box = Element(kind: .pen, start: outline[0], end: outline.last!, points: outline).bounds
        guard box.width >= 12, box.height >= 12 else { return }
        let normalized = outline.map { Point(($0.x - box.midX) / (box.width / 2),
                                            ($0.y - box.midY) / (box.height / 2)) }
        guard distance(normalized[0], normalized.last!) < 0.7 else { return }
        // Uniform arc-length samples avoid giving pauses and slow corners extra weight.
        var lengths = [0.0]
        for i in 1..<normalized.count {
            lengths.append(lengths.last! + distance(normalized[i - 1], normalized[i]))
        }
        let length = lengths.last!
        guard length >= 4.5, length <= 10 else { return }
        var samples: [Point] = []
        var segment = 1
        for i in 0..<96 {
            let target = length * Double(i) / 95
            while segment < lengths.count - 1 && lengths[segment] < target { segment += 1 }
            let a = normalized[segment - 1], b = normalized[segment]
            let fraction = (target - lengths[segment - 1]) / max(0.000001, lengths[segment] - lengths[segment - 1])
            samples.append(Point(a.x + (b.x - a.x) * fraction, a.y + (b.y - a.y) * fraction))
        }
        // Require one trip around the center, without substantial backtracking.
        var turning = 0.0, travel = 0.0
        for i in 1..<samples.count {
            var delta = atan2(samples[i].y, samples[i].x) - atan2(samples[i - 1].y, samples[i - 1].x)
            if delta > .pi { delta -= 2 * .pi }
            if delta < -.pi { delta += 2 * .pi }
            turning += delta; travel += abs(delta)
        }
        guard abs(turning) > 5.4, travel < 8 else { return }
        let candidates: [ElementKind] = [.rectangle, .ellipse, .diamond]
        let scores = candidates.map { kind -> (ElementKind, Double) in
            let errors = samples.map { point -> Double in
                let x = abs(point.x), y = abs(point.y)
                switch kind {
                case .rectangle: return abs(max(x, y) - 1)
                case .diamond: return abs(x + y - 1) / sqrt(2)
                default: return abs(hypot(x, y) - 1)
                }
            }
            return (kind, sqrt(errors.reduce(0) { $0 + $1 * $1 } / Double(errors.count)))
        }.sorted { $0.1 < $1.1 }
        // Favor the closest supported shape for rough, almost-closed outlines.
        // Closure and winding checks above still exclude open strokes and scribbles.
        guard scores[0].1 < 0.22, scores[1].1 - scores[0].1 > 0.01 else { return }
        kind = scores[0].0
        start = Point(box.minX, box.minY)
        end = Point(box.maxX, box.maxY)
        points = []
    }
}
