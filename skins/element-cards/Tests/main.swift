for side in [false, true] {
    for length in 1...5 {
        for short in [CGFloat(32),45,60,90] {
            let long = short * CGFloat(length)
            let size = side ? CGSize(width: short, height: long) : CGSize(width: long, height: short)
            let m = CellMetrics(size, side: side)
            expect(m.groove - 0.8 >= m.band / 2, "Visible paint exceeds half the band after the keyline")
            expect(m.cut * 2 < short, "Corners leave a straight edge")
            expect(m.band >= 4 && m.band <= short * 0.17, "Band scales within margins")
            expect(m.band + m.groove < short * 0.30, "Clear face across the cell")
            expect(m.cut <= m.band, "Flood meets both ends of the band")
        }
    }
}
