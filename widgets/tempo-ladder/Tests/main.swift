import Foundation
import AVFoundation

func exerciseLadder() throws {
    let empty = try Notebook.read(nil)
    expect(empty.current == nil && empty.passages.isEmpty, "Fresh notebook is empty")
    var form = Draft()
    expect(form.warning([]) != nil, "A blank name cannot be saved")
    form.name = "  Variation 3  "
    expectEqual(form.title, "Variation 3")
    form.step = String(repeating: "9", count: 200)
    expect(form.settings == nil, "Huge pasted number rejected")
    form.step = "0"
    expect(form.settings == nil, "Zero step rejected")
    form.step = "4"
    form.start = "61.5"
    expect(form.settings == nil, "Fractional BPM rejected")
    form.start = "60"
    form.goal = "59"
    expect(form.settings == nil, "Goal below start rejected")
    form.goal = "67"
    form.beats = "-1"
    expect(form.settings == nil, "Negative meter rejected")
    form.beats = "17"
    expect(form.settings == nil, "Oversized meter rejected")
    form.beats = "3"
    expect(Settings(start: 20, goal: 300, step: 280, beats: 16).valid, "Inclusive upper and lower bounds")
    expect(!Settings(start: Int.max, goal: Int.min, step: Int.max, beats: Int.max).valid, "Extreme integers rejected safely")

    var book = empty
    book.commit(form)
    expectEqual(book.passages.count, 1)
    expect(form.warning(book.passages) != nil, "Duplicate name rejected")
    guard var p = book.current,
          let feb = PracticeDay.parse("2024-02-28"),
          let newYear = PracticeDay.parse("2025-01-01") else {
        expect(false, "Passage and test days created"); return
    }
    let leap = PracticeDay.offset(feb, 1)
    expectEqual(PracticeDay.key(leap), "2024-02-29")
    expectEqual(PracticeDay.key(PracticeDay.offset(leap, 1)), "2024-03-01")
    expectEqual(PracticeDay.key(PracticeDay.offset(newYear, -1)), "2024-12-31")
    expect(PracticeDay.parse("2025-02-29") == nil, "Invalid day rejected")
    let utc = TimeZone(secondsFromGMT: 0) ?? .gmt
    let midnight = newYear.addingTimeInterval(-43200)
    expectEqual(PracticeDay.key(PracticeDay.local(midnight, zone: utc)), "2025-01-01")
    expectEqual(PracticeDay.key(PracticeDay.local(midnight.addingTimeInterval(-1), zone: utc)), "2024-12-31")
    expectEqual(PracticeDay.key(PracticeDay.local(midnight, zone: TimeZone(secondsFromGMT: -18000) ?? utc)), "2024-12-31")

    expect(p.history.isEmpty, "No practice invented on setup")
    p.rate(clean: false, on: feb)
    expectEqual(p.tempo, 60)
    for _ in 0..<2 { p.rate(clean: true, on: feb) }
    expectEqual(p.streak, 2)
    expectEqual(p.tempo, 60)
    p.rate(clean: true, on: feb)
    expectEqual(p.tempo, 64)
    expectEqual(p.streak, 0)
    p.rate(clean: true, on: feb)
    p.rate(clean: false, on: feb)
    expectEqual(p.tempo, 60)
    expectEqual(p.streak, 0)
    expectEqual(p.history["2024-02-28"], 64)
    for _ in 0..<9 { p.rate(clean: true, on: leap) }
    expectEqual(p.tempo, 67)
    p.rate(clean: false, on: leap)
    expectEqual(p.tempo, 63)
    expectEqual(p.best, 67)
    expectEqual(p.history.count, 2)
    expectEqual(p.earlier(than: newYear), leap)
    p.rate(clean: true, on: newYear)
    book.replace(p)
    form.name = "Variation 4"
    book.commit(form)
    expectEqual(book.passages.count, 2)
    expectEqual(book.current?.streak, 0)
    book.draft = Draft(p)
    book.draft?.step = ""
    let saved = try book.encoded()
    let restored = try Notebook.read(saved)
    expectEqual(restored.passages, book.passages)
    expectEqual(restored.selected, book.selected)
    expectEqual(restored.draft?.step, "")
    expectEqual(restored.passages.first?.best, 67)
    expectEqual(restored.passages.first?.streak, 1)
    var edit = Draft(p)
    edit.start = "50"
    book.commit(edit)
    expectEqual(book.current?.tempo, 50)
    expectEqual(book.current?.history, p.history)
    expectEqual(book.current?.best, 67)
    let old = #"[{"name":"Etude","settings":{"start":44,"goal":124,"step":5,"beats":2},"tempo":74}]"#
    let upgraded = try Notebook.read(Data(old.utf8))
    expectEqual(upgraded.current?.tempo, 74)
    expectEqual(upgraded.current?.best, 74)
    expectEqual(upgraded.current?.streak, 0)
    let v1 = try Notebook.read(Data(("{\"passages\":" + old + "}").utf8))
    expectEqual(v1.version, 2)
    expectEqual(v1.current?.best, 74)
    expect((try? Notebook.read(Data("{".utf8))) == nil, "Damaged archive fails closed")
    expect((try? Notebook.read(Data(#"{"version":99,"passages":[]}"#.utf8))) == nil, "Future versions protected")

    expect(Rhythm(tempo: 0, beats: 3) == nil, "Impossible tempo cannot start")
    expect(Rhythm(tempo: 60, beats: Int.max) == nil, "Impossible meter cannot allocate a buffer")
    expectEqual(Rhythm(tempo: 20, beats: 16)?.length, 2304000)
    expectEqual(Rhythm(tempo: 300, beats: 1)?.length, 9600)
    guard let rhythm = Rhythm(tempo: 97, beats: 3), let bar = rhythm.buffer(),
          let samples = bar.floatChannelData?[0] else {
        expect(false, "Generated playable PCM"); return
    }
    expectEqual(Int(bar.frameLength), rhythm.length)
    expect(abs(Double(rhythm.length) - 48000.0 * 180 / 97) <= 0.5, "Bar accurate to nearest sample")
    for beat in 0...6 {
        let frame = Double(rhythm.frame(beat % 3) + (beat / 3) * rhythm.length)
        let edge = beat.isMultiple(of: 2) ? -1.0 : 1.0
        expect(abs(rhythm.swing(at: frame) - edge) < 0.00001, "Arm reverses at beat \(beat), including the odd bar boundary")
    }
    func peak(_ beat: Int) -> Float {
        let start = rhythm.frame(beat)
        return (0..<2600).reduce(Float.zero) { max($0, abs(samples[start + $1])) }
    }
    expect(peak(0) > 1.3 * peak(1), "Downbeat is louder")
    expectEqual(peak(1), peak(2))
    expectEqual(samples[rhythm.length-1], 0)
}
do { try exerciseLadder() }
catch { expect(false, "Unexpected fixture error \(error)") }
