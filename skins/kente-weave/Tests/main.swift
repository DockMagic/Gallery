for width in [32.0,48,58,96] {
    for span in [30.0,75,130,410,872,2100] {
        let n = Loom.count(span,width)
        let block = span / Double(n)
        expect(n > 0 && block >= min(span,width*0.74),"whole motifs")
        expect(abs(block*Double(n)-span)<0.001,"no leftover strip")
    }
}
for tick in 0...416 {
    let t = Double(tick)/8
    let pass = Loom.pass(t)
    expect((0...1).contains(pass),"weft travel")
    expect(abs(Loom.pass(t+5.2)-pass)<0.00001,"return pass")
    expect(abs(Loom.pass(t+0.125)-pass)<0.076,"smooth travel")
    for i in 0...16 {
        expect(abs(Loom.drift(t,i))<=2.2,"fringe stays inside hem")
        expect(abs(Loom.drift(t+0.125,i)-Loom.drift(t,i))<0.35,"gentle drift")
    }
}
expect(Loom.pass(0)==0 && Loom.pass(2.6)==1,"both ends reached")
func luminance(_ channels: [Double]) -> Double {
    zip(channels,[0.2126,0.7152,0.0722]).reduce(0) {
        $0 + $1.1 * pow(($1.0+0.055)/1.055,2.4)
    }
}
// Lightest seam under a panel, including the fine surface yarn.
let base = zip([1.0,0.95,0.8],[0.047,0.036,0.065]).map { light,dark in
    (light*0.24 + dark*0.76)*0.88 + light*0.12
}
for color in [[1.0,0.95,0.8],[1.0,0.86,0.65]] {
    let contrast = (luminance(color)+0.05)/(luminance(base)+0.05)
    print(contrast)
    expect(contrast >= 4.5,"cream on woven panel")
}
// Brightest moving part of each interior thread on a darkened seam.
let shadow = zip(base,[0.047,0.036,0.065]).map { $0*0.44 + $1*0.56 }
for (dye,alpha) in [([0.02,0.69,0.39],0.40),([0.94,0.16,0.11],0.61),([0.09,0.42,0.96],0.61)] {
    let coverage = 1 - 0.86*(1-alpha)
    let yarn = zip(shadow,dye).map { $0*(1-coverage) + $1*coverage }
    let ratio = (luminance([1,0.86,0.65])+0.05)/(luminance(yarn)+0.05)
    print(ratio)
    expect(ratio >= 4.5,"secondary labels over moving yarn")
}
