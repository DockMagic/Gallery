import Foundation
for note in 0..<3 {
    let start = Double(note)*0.14
    expect(Phrase.depth(start,note) == 0, "staggered attack")
    expect(Phrase.depth(start+0.2,note) == 1, "fully depressed")
    expect(Phrase.depth(start+0.5,note) > 0, "gradual release")
    expect(Phrase.depth(1,note) == 0, "all released")
}
expect(Phrase.sweep(3)! > 0.5, "crosses centre")
expect(Phrase.sweep(6) == nil && Phrase.sweep(20) == nil, "quiet interval")
expect(Phrase.sweep(21) == 0, "next pass")
for width in [60.0,65,120,275,1388,2400] {
    let row = Manual(rect:CGRect(x:4,y:0,width:width,height:9))
    expect(abs(row.pitch-8) < 1,"whole keys")
    for x in [4.0,4+(width-60)/2,4+width-60] {
        let tile = CGRect(x:x,y:0,width:60,height:60)
        let notes = row.chord(tile)
        expect(notes.count == 3 && notes.last! - notes.first! == 4,"three notes under tile")
    }
}
func luminance(_ rgb: Int) -> Double {
    func channel(_ shift: Int) -> Double {
        let c = Double((rgb >> shift) & 255)/255
        return c <= 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for text in [Finish.ivory,Finish.secondary] {
    for background in [0x111216,0x49494e,0x655449] {
        expect((luminance(text)+0.05)/(luminance(background)+0.05) >= 4.5,"contrast on lacquer and warm highlight")
    }
}
