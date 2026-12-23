import Foundation
import Combine
import DockMagicKit

enum Kind: String, Codable, CaseIterable {
    case paragraphs = "Paragraphs", sentences = "Sentences", headlines = "Headlines"
    case names = "Names", emails = "Emails", addresses = "Addresses"
    var short: String {
        switch self {
        case .paragraphs: return "Text"
        case .sentences: return "Lines"
        case .headlines: return "Titles"
        case .addresses: return "Street"
        default: return rawValue
        }
    }
}
enum Flavor: String, Codable, CaseIterable {
    case latin = "Classic Latin", office = "Office English", nature = "Nature"
    var parts: [[String]] {
        switch self {
        case .latin: return [
            ["Lorem ipsum","Donec auctor","Nulla facilisi","Mauris porta","Cras tempus","Aenean vitae","Sed cursus","Integer tellus","Etiam luctus","Fusce feugiat"],
            ["dolor sit amet","semper nibh","justo vitae","velit sed arcu","nunc in urna","dui ut erat","nisi eu augue","ligula at ipsum"],
            ["consectetur adipiscing elit","quis porta magna","et mollis sapien","sed luctus purus","a commodo lectus","in finibus felis","non varius lorem","ut sodales ante"]]
        case .office: return [
            ["The project team","Our planning group","The front office","The review panel","Our design group","The support team","The editorial team","The research group","Our department","The working group"],
            ["will share","is preparing","has reviewed","will update","is checking","will publish","has requested","will discuss"],
            ["the meeting notes","the first draft","a revised timeline","the weekly report","the next set of changes","a shorter summary","the final schedule","the new guidelines"]]
        case .nature: return [
            ["A pale moon","A heron","The morning mist","A silver cloud","A lone hawk","The last light","A ribbon of fog","A small shadow","A swallow","The evening sun"],
            ["drifts over","appears above","passes beyond","hovers over","slips past","moves across","floats above","fades behind"],
            ["the still water","the willow trees","a distant ridge","the salt marsh","the quiet valley","the open meadow","the rocky shore","a stand of pines"]]
        }
    }
    var roots: [String] {
        switch self {
        case .latin: return ["Luma","Vero","Sola","Nelo","Alba","Lux","Vela","Pavo","Auri","Cera"]
        case .office: return ["Memo","Draft","Pencil","File","Ink","Paper","Desk","Pixel","Clip","Dot"]
        case .nature: return ["Moss","Brook","Reed","Pine","Fern","Rain","Snow","Leaf","Dew","Ash"]
        }
    }
}

private let surnames = [
    "Briarwick", "Vellmere", "Quillford", "Fennlow", "Tallowby",
    "Dappleton", "Elmsway", "Brindlewell", "Larkvale", "Thistlemar",
    "Wrenfell", "Mallowden", "Pindlebrook", "Asterly", "Hushcroft",
    "Willowick", "Cloverby", "Finchmoor", "Orlenwood", "Sorrelwyn"
]
private let streetEnds = ["haven", "wick", "crest", "mere", "grove", "ford", "brook"]
private let streetTypes = ["Lane", "Street", "Road", "Avenue", "Way", "Drive", "Court", "Place"]

struct Batch: Codable, Hashable {
    var kind: Kind = .paragraphs
    var flavor: Flavor = .latin
    var count = 2
    var seed = 0
    static func read(_ value: String) -> Batch {
        guard let b = try? JSONDecoder().decode(Self.self, from: Data(value.utf8)),
              (1...20).contains(b.count), (0..<1000000).contains(b.seed) else { return Batch() }
        return b
    }
    func saved() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    var items: [String] {
        let p = flavor.parts, roots = flavor.roots
        func sentence(_ i: Int) -> String {
            let a = p[0][i % 10], b = p[1][(i*3+i/10)%8], c = p[2][(i*5+i/8)%8]
            return a+" "+b+(flavor == .latin ? ", " : " ")+c+"."
        }
        return (0..<count).map { index in
            let i = seed + index
            let first = roots[i%10] + ["li","sy","kin","lo","bee"][(i/10)%5]
            let last = surnames[(i*7 + i/50) % surnames.count]
            switch kind {
            case .paragraphs: return (0..<3).map { sentence(i*3+$0) }.joined(separator: " ")
            case .sentences: return sentence(i)
            case .headlines:
                switch flavor {
                case .latin: return p[0][i%10].capitalized+" "+p[1][(i+i/10)%8].capitalized
                case .office: return ["Inside","A Guide to","Updates on","A Look at","Planning for"][(i+i/10)%5]+" "+p[2][i%8].capitalized
                case .nature: return p[0][i%10].capitalized+" Over "+p[2][(i+i/10)%8].capitalized
                }
            case .names: return first+" "+last
            case .emails: return (first+"."+last+"@example.invalid").lowercased()
            case .addresses: return "\(i%999+1) \(roots[i%10])\(streetEnds[(i*3)%streetEnds.count]) \(streetTypes[i%streetTypes.count]), Mockville, Nowhereland 00000"
            }
        }
    }
    var output: String { items.joined(separator: kind == .paragraphs ? "\n\n" : "\n") }
}

final class PressModel: ObservableObject {
    static let shared = PressModel()
    @Published var batch = Batch()
    @Published var ready = false
    @Published var copied = false
    @Published private(set) var cutStart: Date?
    private var finishCut: Task<Void,Never>?
    private(set) var runNumber = 0
    private func snip() {
        runNumber &+= 1
        finishCut?.cancel()
        cutStart = Date()
        finishCut = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.1))
            if !Task.isCancelled { cutStart = nil }
        }
    }
    private var subscription: AnyCancellable?
    private var saving: Task<Void,Never>?
    private var feedback: Task<Void,Never>?
    init() {
        subscription = DM.tileActions.filter { $0.widget == "filler-press" && $0.action == "copy" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.copy(fresh: true) }
        Task { @MainActor in
            batch = Batch.read((try? await DM.storageGet("press")) ?? "")
            ready = true
        }
    }
    func change(_ edit: (inout Batch)->Void) {
        guard ready else { return }
        feedback?.cancel()
        copied = false
        var next = batch
        edit(&next)
        batch = next
        snip()
        let previous = saving
        saving = Task { [next] in
            await previous?.value
            guard let value = try? next.saved() else { return }
            try? await DM.storageSet("press", value)
        }
    }
    func regenerate() {
        change { $0.seed = ($0.seed + Int.random(in: 2...4)*10 + Int.random(in: 1...9)) % 1000000 }
    }
    func copy(fresh: Bool) {
        guard ready else { return }
        if fresh { regenerate() } else { snip() }
        let output = batch.output
        feedback?.cancel()
        feedback = Task { @MainActor in
            do { try await DM.copy(output) } catch { return }
            guard !Task.isCancelled else { return }
            copied = true
            try? await Task.sleep(for: .seconds(1.4))
            if !Task.isCancelled { copied = false }
        }
    }
}
