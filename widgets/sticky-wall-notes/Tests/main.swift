import Foundation
import AppKit

var wall = Wall()
expect(wall.boards.count == 1 && wall.board.visible.isEmpty, "First launch has one blank board")
let a = UUID(), b = UUID(), c = UUID()
wall.board.add(a)
wall.board.add(b)
wall.board.add(c)
wall.board.change(a) { $0.text = "   Café  trip\nTrees 🌲"; $0.color = .peach }
wall.board.change(b) { $0.text = "Sunset" }
wall.board.togglePin(a)
wall.board.togglePin(b)
wall.board.raise(a)
expect(wall.board.pinned?.id == b && wall.board.notes.last?.id == a, "Z order independent of latest pin")
wall.board.togglePin(b)
expectEqual(wall.board.pinned?.snippet ?? "", "Café trip Trees 🌲")
wall.board.toggleLink(a,a)
wall.board.toggleLink(a,UUID())
expect(wall.board.links.isEmpty, "No self or dangling connections")
wall.board.toggleLink(b,a)
wall.board.toggleLink(a,b)
expect(wall.board.links.isEmpty,"Reverse order removes thread")
wall.board.toggleLink(a,b)
wall.board.change(a) { $0.discarded = true }
expect(wall.board.pinned == nil && wall.board.visible.count == 2 && wall.binCount == 1,"Deleted pins and counts")
wall.newBoard()
wall.board.name = "Garden"
wall.board.add(UUID())
expect(wall.results("cafe",inBin:true,currentOnly:false).first?.1.id == a,"Case and accent independent bin search")
expect(wall.results("sun",inBin:false,currentOnly:true).isEmpty,"Current board scope")
expect(wall.results("SUN",inBin:false,currentOnly:false).count == 1,"Search all boards")
expect(wall.results("garden",inBin:false,currentOnly:false).count == 1,"Board name search")
do {
    let data = try wall.encoded()
    let saved = try Wall.read(data)
    expect(saved == wall,"Round trip names, links, deletion, colors, positions, pin, active board and stack")
    let blank = try Wall.read(nil)
    expect(blank.board.visible.isEmpty,"Missing data is a fresh launch")
    var invalid = wall
    invalid.current = 400
    for bad in ["", "bad", "{}", try invalid.encoded()] {
        expect((try? Wall.read(bad)) == nil, "Unreadable data is never treated as an empty board")
    }
} catch { expect(false,"Decode failed") }
wall.restore(a,to:0)
expect(wall.board.notes.last?.id == a && wall.board.pinned?.id == a && wall.board.links.count == 1 && wall.binCount == 0,"Restore to original board and reconnect")
wall.board.change(a) { $0.discarded = true }
wall.emptyBin()
expect(wall.board.notes.count == 2 && wall.board.links.isEmpty && wall.boards[1].notes.count == 1,"Clear bin prunes orphan links only")

for s in [CGSize(width:590,height:396), CGSize(width:700,height:476), CGSize(width:700,height:556)] {
    let space = BoardSpace(size:s)
    var note = wall.board.notes[0]
    let start = space.center(note)
    space.move(&note,by:CGSize(width:3,height:2))
    expect(abs(space.center(note).x-start.x-3) < 0.001 && abs(space.center(note).y-start.y-2) < 0.001,"Exact drag offset")
    for k in [-1.0,1.0] {
        space.move(&note,by:CGSize(width:k*10000,height:k*10000))
        expect(note.x == (k+1)/2 && note.y == (k+1)/2,"Clamp all edges")
        let r = CGFloat.pi/18
        let halfW = (space.width*cos(r)+space.height*sin(r))*0.523
        let halfH = (space.width*sin(r)+space.height*cos(r))*0.523
        let p = space.center(note)
        expect(p.x>halfW && s.width-p.x>halfW && p.y>halfH && s.height-p.y>halfH,"Lifted and swung corners stay inside")
    }
}
let sizes = [(35,23),(49,31),(81,67),(95,75),(58,32),(67,37),(101,54),(105,55),(120,65),(223,120)]
var tilesOK = true
for (w,h) in sizes {
    let size = CGSize(width:w,height:h)
    for n in [0,1,6,11,99,100,999,1234] {
        var board = Board(name:"My board")
        board.notes = Array(repeating:Memo(text:"AnExtraordinarilyLongWordWithNoSpaces",color:.mint,x:0.5,y:0.5,tilt:0,pin:1),count:n)
        let tile = TileType(size:size,board:board)
        let usable = size.width-2*tile.pad
        let countWidth = TileType.width(tile.count,tile.numberSize,.heavy)
        let labelWidth = tile.showLabel ? 2+TileType.width(tile.label,tile.labelSize,.bold) : 0
        if countWidth+labelWidth > usable || tile.numberSize < 11 || (tile.full && (tile.line.isEmpty || TileType.width(tile.line,tile.lineSize,.semibold)>usable || tile.lineSize<10)) {
            print("Check",w,h,n,tile)
            tilesOK = false
        }
    }
}
expect(tilesOK,"Counts and long pin previews fit all Dock sizes")

let field = BoardSpace(size: CGSize(width:700,height:476))
let note = Wall.sample.board.notes[0]
let drag = Pull(note.id,delta:CGSize(width:42,height:23),velocity:940)
let lifted = Placement(note,field,drag,false)
let resting = Placement(note,field,nil,false)
let reduced = Placement(note,field,drag,true)
expect(lifted.scale > 1 && lifted.angle == note.tilt+5, "Lift and cap a fast swing")
expect(resting.scale == 1 && resting.angle == note.tilt, "Settle when released")
expect(reduced.scale == 1 && reduced.angle == note.tilt && reduced.center == lifted.center,"Reduced motion retains movement")
expect(Pull(note.id,delta:.zero,velocity:-270).swing == -2,"Swing follows direction")
expect(Placement(note,field,Pull(UUID(),delta:.zero,velocity:300),false).scale == 1,"Only the grabbed note lifts")
expect(TileType.fit("Lake cabin Friday",width:72,font:11) == "Lake cabin","Pinned excerpt stops at a word boundary")
