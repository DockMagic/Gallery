import DockMagicKit
import SwiftUI

struct NoteReader: DockWidget {
    let id = "note-reader"
    let name = "Note Reader"
    let symbol = "music.note"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 490, height: 452),
                    min: CGSize(width: 424, height: 412), max: CGSize(width: 620, height: 552))
    }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var previewExamples: [String] { ["Timed", "Progress", "First progress", "Retry", "Correct", "Finished"] }
    func tile(_ c: TileContext) -> some View { NoteReaderTile(c: c) }
    func popup(_ c: PopupContext) -> some View { NoteReaderPopup(c: c) }
}

struct NoteReaderTile: View {
    let c: TileContext
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let sample = Pitch(clef:c.previewExample == "Timed" ? .bass : .treble,
                               step:c.previewExample == "Retry" ? -2 : c.previewExample == "Finished" ? 10 : 3)
            let pitch = c.isPreview ? sample : Pitch.daily(clock.date)
            let h = min(c.size.height,c.size.width*0.86)
            let pad = max(2,h*0.09)
            let r = max(3,h*0.135)
            ZStack {
                Paper()
                if c.isPressed { umber.opacity(0.22) }
                if c.isHovered { Color.white.opacity(0.28) }
                RoundedRectangle(cornerRadius:r*0.75)
                    .strokeBorder(c.isPopupOpen || c.isHovered ? wine : brass.opacity(0.78),
                                  lineWidth:c.isPopupOpen ? 2 : c.isHovered ? 1.5 : 0.75)
                    .padding(h*0.045)
                Canvas { g,s in
                    let a = min(s.height/7.65,s.width/6.4)
                    Engrave.staff(g,size:s,clef:pitch.clef,space:a,tile:true)
                    Engrave.note(g,pitch:pitch,x:s.width*0.5+1.04*a,mid:s.height/2,
                                 space:a,color:c.isPopupOpen ? moss : wine,tile:true)
                }.padding(.horizontal,pad*1.45).padding(.vertical,pad)
            }
            .frame(width:c.size.width-2,height:c.size.height-2)
            .clipShape(RoundedRectangle(cornerRadius:r))
            .overlay(RoundedRectangle(cornerRadius:r).strokeBorder(umber.opacity(0.5),lineWidth:0.6))
            .scaleEffect(c.isPressed ? 0.93 : 1)
            .animation(.easeOut(duration:0.15),value:c.isPressed)
            .tileValue("Note of the day, " + pitch.clef.rawValue + " clef, " + pitch.name)
        }
    }
}

