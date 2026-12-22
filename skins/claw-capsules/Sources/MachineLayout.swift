import SwiftUI
import DockMagicKit

struct MachineLayout {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let buttons: [CGRect]
    let dial: CGRect
    let chamber: CGRect
    let shelf: CGRect
    let windows: [CGRect]

    init(size: CGSize, side: Bool, tiles: [CGRect], divider: CGRect?, buttons: [CGRect], pin: CGRect?) {
        self.size = size
        self.side = side
        self.tiles = tiles
        self.buttons = buttons
        let panel = buttons.reduce(CGRect.null) { $0.union($1) }
        let right = size.width
        let bottom = size.height
        var glass: [CGRect] = []
        func window(_ f: CGRect) {
            guard f.size.width >= 11.5, f.size.height >= 11.5 else { return }
            glass.append(f)
        }
        if side {
            let h = min(36,tiles.map(\.minY).min() ?? divider?.minY ?? panel.minY)
            let left = pin?.minX ?? right/2
            let x = (pin?.maxX ?? right/2)+0.5
            let d = max(0,min(left-2,h-1))
            dial = CGRect(x:(left-d)/2, y:(h-d)/2, width:d,height:d)
            let w = max(0,right-x-1)
            chamber = CGRect(x:x,y:1,width:w,height:max(0,h-1.5))
            shelf = CGRect(x:x,y:h*0.51,width:w,height:h*0.47)
            let y = (divider?.maxY ?? tiles.map(\.maxY).max() ?? h)+1
            let base = max(0,bottom-y-3)
            if panel.isNull {
                window(CGRect(x:2,y:y,width:right-4,height:base))
            } else {
                window(CGRect(x:0.5,y:y,width:panel.minX-1,height:base))
                window(CGRect(x:panel.maxX+0.5,y:y,width:right-panel.maxX-1,height:base))
                // Narrow control rows may only leave room above or below the buttons.
                if glass.isEmpty {
                    let room = max(panel.minY-y,bottom-panel.maxY-1)
                    let top = room == panel.minY-y ? y : panel.maxY
                    if room >= 9 { glass.append(CGRect(x:5,y:top,width:right-10,height:room)) }
                }
            }
        } else {
            let last = tiles.map(\.maxX).max() ?? 0
            let start = max(divider?.maxX ?? 0,last)+1
            let end = panel.isNull ? start+(right-start)*0.55 : panel.minX
            let width = max(0,end-start-0.5)
            let d = min(width,bottom*0.45)
            dial = CGRect(x:start+(width-d)/2,y:1.5,width:d,height:d)
            let top = dial.maxY+1
            chamber = CGRect(x:start,y:top,width:width,height:max(0,bottom-top-1))
            // The collection shelf flares out underneath the end of the divider.
            let y = max(divider.map { $0.maxY+1.25 } ?? top, bottom-19)
            let x = max(last+3.5,start-13)
            shelf = CGRect(x:x,y:y,width:max(0,end-x-0.5),height:max(0,bottom-y-1))
            let after = panel.isNull ? end : panel.maxX
            window(CGRect(x:after+0.5,y:3,width:right-after-1.5,height:bottom-6))
            window(CGRect(x:1,y:4,width:(tiles.map(\.minX).min() ?? 0)-3,height:bottom-8))
        }
        let ordered = tiles.sorted { side ? $0.minY < $1.minY : $0.minX < $1.minX }
        for (a,b) in zip(ordered,ordered.dropFirst()) {
            let gap = side
                ? CGRect(x:4,y:a.maxY+1,width:right-8,height:b.minY-a.maxY-2)
                : CGRect(x:a.maxX+2.5,y:3,width:b.minX-a.maxX-5,height:bottom-6)
            if !(buttons+[divider,pin].compactMap { $0 }).contains(where: { $0.intersects(gap) }) {
                window(gap)
            }
        }
        windows = glass
    }

    init(_ c: SkinContext) {
        self.init(size:c.size,side:c.edge != .bottom,tiles:c.tiles,divider:c.separator,
                  buttons:[c.addButton,c.settingsButton].compactMap { $0 },pin:c.pinButton)
    }

    static func balls(in window: CGRect) -> [CGRect] {
        let vertical = window.height > window.width
        let length = max(window.height,window.width)
        let breadth = min(window.height,window.width)
        let count = max(1,Int((length/min(26,breadth+0.7)).rounded()))
        let pitch = length/CGFloat(count)
        let d = min(25,breadth-1.8,pitch-1.8)
        return (0..<count).map { i in
            let center = (CGFloat(i)+0.5)*pitch
            let x = vertical ? window.midX : window.minX+center
            let y = vertical ? window.minY+center : window.midY
            return CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
        }
    }
}
