import SwiftUI
import DockMagicKit
@MainActor func check() {
for edge in [DockEdge.right,.left,.bottom] {
for count in [0,1,6,24] {
let side = edge != .bottom
let length = CGFloat(count)*53+88
let size = side ? CGSize(width:70.81579,height:length) : CGSize(width:length,height:70.81579)
let tiles = (0..<count).map { i -> CGRect in
 let pos = 24+CGFloat(i)*53
 return side ? CGRect(x:4,y:pos,width:62.81579,height:46.81579) : CGRect(x:pos,y:4,width:46.81579,height:62.81579)
}
let c = SkinContext(size:size,edge:edge,tiles:tiles,hoveredIndex:count == 1 ? 2 : (count == 6 ? 1 : nil))
expect(!c.isPreview,"live branch")
let renderer = ImageRenderer(content:MudClothSkin().background(c))
renderer.scale = 2
guard let im = renderer.cgImage, let data = im.dataProvider?.data, let bytes = CFDataGetBytePtr(data) else {expect(false,"render");continue}
var opaque=0, dark=0
for y in stride(from:0,to:im.height,by:2) {
 for x in stride(from:0,to:im.width,by:2) {
 let idx = y*im.bytesPerRow+x*4
 if bytes[idx+3]>200 {opaque+=1;if max(bytes[idx],bytes[idx+1],bytes[idx+2])<120 {dark+=1}}
 }
}
print(edge,count,opaque,dark)
expect(Double(opaque)>0.95*size.width*size.height,"cloth")
expect(dark>=count*40,"paint")
}
}
}
MainActor.assumeIsolated {check()}
for i in 0...10 {
 let x = CGFloat(i)/10
 expect(MudTiming.phase(0,x)==0,"start")
 expect(MudTiming.phase(1,x)>0.999,"dry")
}
expect(MudTiming.phase(0.51,0.5)>0.4 && MudTiming.phase(0.51,0.5)<0.6,"wet centre")
for side in [true,false] {
 for width in 45...225 {
 let l = CGFloat(width+2)
 let column = MudFrame.column(l,side)
 let span = l-2*column-1
 expect(span/CGFloat(MudFrame.groups(span)) >= 24,"whole motifs")
 expect(column-1 <= 4,"return depth")
 }
 for margin in 4...10 {
 let m = CGFloat(margin)
 let depth = MudFrame.depth(m,side)
 expect(depth+1 <= m+(side ? 4.5 : 1.5),"outer inset plus paint fits")
 }
}
for base:CGFloat in [0.025,0.0475,0.07] {
 var prev = MudTiming.pigment(1,base)
 expect([prev.0,prev.1,prev.2].map{Int(($0*255).rounded())} == [90,47,20],"wet mud RGB")
 for i in 1...100 {
 let next = MudTiming.pigment(1-CGFloat(i)/100,base)
 expect(next.0 < prev.0 && next.1 < prev.1 && next.2 < prev.2,"darkens")
 prev = next
 }
 expect(prev.0 < 0.08 && prev.1 < 0.05 && prev.2 < 0.03,"dry black")
}
expect(!MudFrame.valid(.null),"ignore null slots")
expect(!MudFrame.valid(.infinite),"ignore unbounded slots")
expect(MudFrame.dimension(.nan)==0,"reject invalid size")

