import Foundation

struct Plans: Codable {
    static let titles = ["Switchback","Design 2","Design 3","Design 4","Design 5","Design 6","First bridge","High road","Rebound"]
    static let starter: [Piece] = [
        Piece(.lift,2.5,9.5),
        Piece(.ramp,6.5,4), Piece(.ramp,13,5.5),
        Piece(.spinner,18.5,6.5,2), Piece(.funnel,23.5,8.5),
        Piece(.curve,25,10.5), Piece(.ramp,26.5,4.5,22),
        Piece(.bumper,7,10.5), Piece(.bumper,13,9),
        Piece(.ramp,20,13,22), Piece(.ramp,14,14.5,22), Piece(.ramp,8,16,22),
        Piece(.marble,4.5,2), Piece(.marble,28.5,2.5)
    ]
    static func initial(_ index: Int) -> [Piece] {
        switch index {
        case 0: return starter
        case 6: return [Piece(.marble,5,2,fixed:true),Piece(.ramp,7,5,fixed:true),Piece(.cup,20,16,fixed:true)]
        case 7: return [Piece(.marble,5,16,fixed:true),Piece(.cup,16,7,fixed:true),Piece(.bumper,12,12,fixed:true)]
        case 8: return [Piece(.marble,27,2,fixed:true),Piece(.bumper,28,7,fixed:true),Piece(.spinner,16,10,2,fixed:true),Piece(.cup,9,16,fixed:true)]
        default: return []
        }
    }
    var index = 0
    var layouts = titles.indices.map(initial)
    var solved: Set<Int> = []
    var sound = true
    var challenge: Bool { index >= 6 }
    var parts: [Piece] {
        get { layouts[index] }
        set { layouts[index] = newValue }
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func decode(_ string: String) throws -> Plans {
        let p = try JSONDecoder().decode(Plans.self,from:Data(string.utf8))
        guard titles.indices.contains(p.index), p.layouts.count == titles.count,
              p.layouts.allSatisfy({ $0.count <= 64 && $0.allSatisfy { (0...32).contains($0.center.x) && (0...19).contains($0.center.y) && (0..<24).contains($0.turns) } })
        else { throw CocoaError(.coderReadCorrupt) }
        return p
    }
}
