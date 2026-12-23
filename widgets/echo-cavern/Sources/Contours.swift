import Foundation

// Each vertex represents a grid intersection, numbered across rows of side + 1.
// Join segments before stroking so turns share a single corner and junctions
// meet at exactly the same point, even when the cell width is fractional.
struct WallContours {
    private var links: [[Int]]

    init(side: Int) {
        let width = side + 1
        links = Array(repeating: [], count: width * width)
    }

    mutating func join(_ a: Int, _ b: Int) {
        links[a].append(b)
        links[b].append(a)
    }

    mutating func trace() -> [[Int]] {
        var lines: [[Int]] = []
        let junctions = links.indices.filter { links[$0].count != 2 && !links[$0].isEmpty }
        func walk(from first: Int) -> [Int] {
            var result = [first]
            var here = first
            while let next = links[here].popLast() {
                links[next].removeAll { $0 == here }
                result.append(next)
                here = next
                if here == first || links[here].count != 1 { break }
            }
            return result
        }
        for first in junctions {
            while !links[first].isEmpty { lines.append(walk(from:first)) }
        }
        // Closed loops have no endpoints.
        for first in links.indices where !links[first].isEmpty {
            lines.append(walk(from:first))
        }
        return lines
    }
}

extension Run {
    func litWalls(at time: Double) -> [[Int]] {
        guard !echoes.isEmpty else { return [] }
        let n = cave.side
        let stride = n+1
        var walls = WallContours(side:n)
        for i in cave.passages.indices {
            let column = i%n, row = i/n
            let x = Double(column), y = Double(row)
            let a = row*stride+column
            if cave.step(i,.west) == nil && lit(x-0.5,y,at:time) { walls.join(a,a+stride) }
            if cave.step(i,.north) == nil && lit(x,y-0.5,at:time) { walls.join(a,a+1) }
            if column == n-1 && lit(x+0.5,y,at:time) { walls.join(a+1,a+1+stride) }
            if row == n-1 && lit(x,y+0.5,at:time) { walls.join(a+stride,a+stride+1) }
        }
        return walls.trace()
    }
}
