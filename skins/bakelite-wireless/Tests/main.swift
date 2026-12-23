let up = Tuning.steps(heating: true)
let down = Tuning.steps(heating: false)
expect(down > up, "Longer cool-down")
for n in [up,down] {
    var previous = 0.0
    for frame in 0...n {
        let heat = Tuning.ease(Double(frame)/Double(n))
        let x = Tuning.needle(heat)
        expect(x > previous && x < 1, "Monotone travel inside the scale")
        previous = x
    }
    expect(abs(previous - 0.76) < 0.0001, "Settled needle")
}
for scale in [1.0,1.16,1.6] {
    for multiple in 1...5 {
        let span = (45 * Double(multiple) - 20) * scale
        let count = Tuning.divisions(span:span,scale:scale)
        expect(count % 4 == 0, "Major marks at both ends")
        expect((2...4).contains(span/Double(count)/scale), "Consistent pitch")
    }
}
