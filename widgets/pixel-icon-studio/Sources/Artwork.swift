import SwiftUI
import CoreGraphics
import ImageIO
import Combine
import DockMagicKit

extension Color {
    init(rgb: Int) {
        self.init(.sRGB, red: Double(rgb >> 16 & 255) / 255,
                  green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

enum Instrument: String, CaseIterable {
    case pencil = "Pencil", fill = "Fill", line = "Line", erase = "Eraser", pick = "Picker"
    var symbol: String {
        switch self {
        case .pencil: return "pencil"
        case .fill: return "paintbrush.fill"
        case .line: return "line.diagonal"
        case .erase: return "eraser.fill"
        case .pick: return "eyedropper"
        }
    }
}

struct Sheet: Codable, Equatable {
    static let blank = [UInt8](repeating: 0, count: 256)
    static let limit = 24
    // Zero is transparent. Editing a swatch recolors the entire animation.
    var colors = [0, 0x15182B, 0x56617C, 0xA6B6CB, 0xFFFAE9,
                  0xC13C54, 0xFF6354, 0xFFA338, 0xFFE066,
                  0x257966, 0x46D898, 0x43DBE0, 0x4395FF,
                  0x5B46BC, 0xA787FF, 0xFF82AB, 0xFFD5A1]
    var frames = [blank]
    var current = 0
    var fps = 4
    var onion = true
    var grid = true
    var name = "Drawing 1"
    var valid: Bool {
        (1...Self.limit).contains(frames.count) && frames.indices.contains(current)
        && (1...12).contains(fps) && colors.count == 17
        && colors.allSatisfy { (0...0xFFFFFF).contains($0) }
        && frames.allSatisfy { $0.count == 256 && $0.allSatisfy { $0 <= 16 } }
    }
    var empty: Bool { frames.allSatisfy { $0 == Self.blank } }
    var still: [UInt8] { frames[current] }
    var animated: Bool { frames.dropFirst().contains { $0 != frames[0] } }
    func index(at seconds: Double) -> Int {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        let duration = Double(frames.count) / Double(fps)
        let step = Int(seconds.truncatingRemainder(dividingBy: duration) * Double(fps) + 0.000001)
        return step % frames.count
    }
    mutating func insert(copy: Bool) {
        guard frames.count < Self.limit else { return }
        frames.insert(copy ? still : Self.blank, at: current + 1)
        current += 1
    }
    mutating func remove() {
        if frames.count == 1 { frames[0] = Self.blank }
        else { frames.remove(at: current); current = min(current, frames.count - 1) }
    }
    static func cell(_ p: CGPoint, side: CGFloat) -> Int? {
        guard side > 0, p.x >= 0, p.y >= 0, p.x < side, p.y < side else { return nil }
        return min(15, Int(p.y * 16 / side)) * 16 + min(15, Int(p.x * 16 / side))
    }
    static func stroke(_ pixels: inout [UInt8], _ from: Int, _ to: Int, _ ink: UInt8, mirror: Bool, fill: Bool) {
        guard pixels.indices.contains(from), pixels.indices.contains(to) else { return }
        func reflect(_ i: Int) -> Int { i + 15 - 2 * (i % 16) }
        if fill {
            let base = pixels[from]
            guard base != ink else { return }
            var queue = [from]
            var region = [Int]()
            while let i = queue.popLast() {
                guard pixels[i] == base else { continue }
                pixels[i] = ink
                if mirror { region.append(i) }
                if i % 16 > 0 { queue.append(i - 1) }
                if i % 16 < 15 { queue.append(i + 1) }
                if i >= 16 { queue.append(i - 16) }
                if i < 240 { queue.append(i + 16) }
            }
            for i in region { pixels[reflect(i)] = ink }
        } else {
            let dx = to % 16 - from % 16, dy = to / 16 - from / 16
            let steps = max(abs(dx), abs(dy))
            for n in 0...steps {
                let t = Double(n) / Double(max(1, steps))
                let x = Int((Double(from % 16) + t * Double(dx)).rounded())
                let y = Int((Double(from / 16) + t * Double(dy)).rounded())
                let i = y * 16 + x
                pixels[i] = ink
                if mirror { pixels[reflect(i)] = ink }
            }
        }
    }
    static func parseHex(_ text: String) -> Int? {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.first == "#" { value.removeFirst() }
        guard value.count == 6, value.allSatisfy({ $0.isHexDigit }) else { return nil }
        return Int(value, radix: 16)
    }
    func png(scale: Int) -> Data? {
        guard (1...32).contains(scale) else { return nil }
        let side = 16 * scale
        var rgba = Data(capacity: side * side * 4)
        let frame = still
        for y in 0..<side {
            for x in 0..<side {
                let index = Int(frame[y / scale * 16 + x / scale])
                let rgb = colors[index]
                rgba.append(UInt8(rgb >> 16))
                rgba.append(UInt8(rgb >> 8 & 255))
                rgba.append(UInt8(rgb & 255))
                rgba.append(index == 0 ? 0 : 255)
            }
        }
        let png = NSMutableData()
        guard let source = CGDataProvider(data: rgba as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                  bytesPerRow: side*4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                  provider: source, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
              let writer = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(writer,image,nil)
        return CGImageDestinationFinalize(writer) ? png as Data : nil
    }
}

struct Album: Codable, Equatable {
    static let limit = 64
    var items = [Sheet]()
    var selected = 0
    var serial = 1
    var active: Sheet {
        get { items.isEmpty ? Sheet(name: "Drawing \(serial)") : items[selected] }
        set {
            if items.isEmpty { items.append(newValue); serial += 1 }
            else { items[selected] = newValue }
        }
    }
    mutating func select(_ index: Int) {
        guard items.indices.contains(index) else { return }
        selected = index
    }
    mutating func add(kitten: Bool) {
        guard items.count < Self.limit else { return }
        items.append(kitten ? Sheet.kitten : Sheet(name: "Drawing \(serial)"))
        selected = items.count - 1
        serial += 1
    }
    mutating func delete(_ index: Int) {
        guard items.indices.contains(index) else { return }
        items.remove(at: index)
        selected = max(0, min(items.count - 1, selected - (index < selected ? 1 : 0)))
    }
    static func read(_ data: Data) throws -> Album {
        let album = try JSONDecoder().decode(Album.self, from: data)
        guard album.items.count <= limit, album.items.allSatisfy({ $0.valid }),
              (0..<max(1,album.items.count)).contains(album.selected),
              (1...1_000_000_000).contains(album.serial) else { throw CocoaError(.fileReadCorruptFile) }
        return album
    }
}

@MainActor
final class Studio: ObservableObject {
    static let shared = Studio()
    enum Phase { case loading, ready, failed }
    @Published var phase = Phase.loading
    @Published var album = Album()
    @Published var saveError = false
    private(set) var past = [Sheet]()
    private(set) var future = [Sheet]()
    private var saving = false
    private var dirty = false
    private var started = false
    private let preview: Bool
    private static let key = "studio-v1.json"
    private let read: () async throws -> Data?

    init(preview: Bool = false, read: (() async throws -> Data?)? = nil) {
        self.preview = preview
        self.read = read ?? { try await DM.dataGet(Studio.key) }
    }
    static func display(_ c: PopupContext) -> Studio {
        if !c.isPreview { return shared }
        let s = Studio(preview: true)
        s.phase = .ready
        if c.previewState == .loading { s.phase = .loading }
        else if c.previewState == .failed { s.phase = .failed }
        else if c.previewState != .empty {
            s.album.add(kitten: true)
            // Show a long strip and the previous pose in the frames example.
            if c.previewExample == "Frames" {
                s.album.active.current = 6
                s.album.active.frames += [Sheet.blank, Sheet.blank, Sheet.blank]
            }
        }
        return s
    }
    // The Dock can replace the tile while a read is pending. The model owns
    // the task so neither a view disappearing nor another copy restarts it.
    @discardableResult
    func start(retry: Bool = false) -> Task<Void, Never>? {
        guard !preview, !started || (retry && phase == .failed) else { return nil }
        started = true
        if phase == .failed { phase = .loading }
        return Task {
            do {
                if let bytes = try await read() {
                    album = try await Task.detached(priority: .userInitiated) {
                        try Album.read(bytes)
                    }.value
                }
                phase = .ready
            } catch {
                phase = .failed
            }
        }
    }
    func change(_ edit: (inout Sheet) -> Void, record: Bool = true) {
        guard phase == .ready else { return }
        let original = album.active
        var result = original
        edit(&result)
        guard result.frames.indices.contains(result.current), result != original else { return }
        if record {
            if past.count >= 80 { past.removeFirst() }
            past.append(original)
            future.removeAll()
        }
        album.active = result
        save()
    }
    func undo(redo: Bool = false) {
        guard let restored = redo ? future.popLast() : past.popLast() else { return }
        let old = album.active
        if redo { past.append(old) } else { future.append(old) }
        var next = restored
        next.fps = old.fps
        next.grid = old.grid
        next.onion = old.onion
        next.name = old.name
        album.active = next
        save()
    }
    func organize(_ edit: (inout Album) -> Void) {
        guard phase == .ready else { return }
        past.removeAll()
        future.removeAll()
        var updated = album
        edit(&updated)
        guard updated.items.isEmpty ? updated.selected == 0 : updated.items.indices.contains(updated.selected) else { return }
        album = updated
        save()
    }
    // Serialize writes and fold changes made during a write into the next snapshot.
    func save() {
        guard phase == .ready, !preview else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            defer { saving = false }
            while dirty {
                dirty = false
                do {
                    let snapshot = album
                    let bytes = try await Task.detached(priority: .utility) {
                        try JSONEncoder().encode(snapshot)
                    }.value
                    try await DM.dataSet(Self.key, bytes)
                    if saveError { saveError = false }
                } catch {
                    if !saveError { saveError = true }
                }
            }
        }
    }
}
