import DockMagicKit
import AppKit
import ImageIO
import SwiftUI

enum Drawing {
    static func texture(_ name: String) -> CGImage? {
        guard let data = DMResources.data(name+".png"),
              let src = CGImageSourceCreateWithData(data as CFData,nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src,0,[kCGImageSourceShouldCacheImmediately:true] as CFDictionary)
    }
    static let scatter = texture("Scatter")
    static let bed = texture("Bed")
    static let rocks = Stone.sizes.indices.map { texture("River\($0)") }
    static let tray = CGRect(x:0,y:0,width:600,height:400)

    static func raster(_ scale: Double, draw: (CGContext) -> Void) -> CGImage? {
        guard let ctx = CGContext(data:nil,width:Int(600*scale),height:Int(400*scale),
                                  bitsPerComponent:8,bytesPerRow:0,
                                  space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                  bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x:0,y:400*scale)
        ctx.scaleBy(x:scale,y:-scale)
        draw(ctx)
        return ctx.makeImage()
    }
    static func place(_ image: CGImage?, in rect: CGRect, on ctx: CGContext) {
        guard let image else { return }
        ctx.saveGState()
        ctx.translateBy(x:rect.minX,y:rect.maxY)
        ctx.scaleBy(x:1,y:-1)
        ctx.draw(image,in:CGRect(origin:.zero,size:rect.size))
        ctx.restoreGState()
    }

    static func path(_ stroke: Stroke, _ stones: [Stone]) -> CGPath {
        let result = CGMutablePath()
        for track in stroke.tracks(around:stones) {
            // Merge short straight runs, retaining bends to within a fraction of a point.
            var vertices: [CGPoint] = []
            var anchor = track[0]
            vertices.append(anchor.cg)
            for i in 1..<(track.count-1) {
                let a = track[i]-anchor, b = track[i+1]-track[i]
                if a.length > 17 || abs(a.x*b.y-a.y*b.x) > 0.10*(a.length+b.length) || a.x*b.x+a.y*b.y < 0 {
                    anchor = track[i]
                    vertices.append(anchor.cg)
                }
            }
            vertices.append(track[track.count-1].cg)
            result.addLines(between:vertices)
            if stroke.closed { result.closeSubpath() }
        }
        return result
    }

    static func furrows(_ path: CGPath, on ctx: CGContext) {
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        // Raised lip, sunlit shoulder, shaded wall, then reflected light in the cut.
        func contour(_ width: Double,_ offset: Double,_ light: Bool,_ opacity: Double) {
            ctx.saveGState()
            ctx.translateBy(x:offset*0.64,y:offset*0.84)
            ctx.setLineWidth(width)
            if light { ctx.setStrokeColor(red:1,green:0.985,blue:0.89,alpha:opacity) }
            else { ctx.setStrokeColor(red:0.28,green:0.16,blue:0.06,alpha:opacity) }
            ctx.addPath(path)
            ctx.strokePath()
            ctx.restoreGState()
        }
        contour(9.5,0.65,false,0.13)
        contour(8.4,-0.6,true,0.46)
        contour(6.3,-0.15,false,0.26)
        contour(4.2,-0.78,false,0.33)
        contour(2.1,-1.14,false,0.21)
        contour(2.4,1.4,true,0.36)
    }
    static func marks(_ garden: Garden, scale: Double = 2, underlay: CGImage? = nil) -> CGImage? {
        guard !garden.strokes.isEmpty else { return nil }
        return raster(scale) { ctx in
            for stroke in garden.strokes {
                if Task.isCancelled { return }
                furrows(path(stroke,garden.stones),on:ctx)
            }
            if let scatter {
                ctx.setBlendMode(.destinationOut)
                ctx.draw(scatter,in:CGRect(x:0,y:0,width:96,height:96),byTiling:true)
            }
            ctx.setBlendMode(.destinationOver)
            place(underlay,in:tray,on:ctx)
        }
    }
    static func picture(_ garden: Garden, scale: Double) -> CGImage? {
        raster(scale) { ctx in
            place(bed,in:tray,on:ctx)
            place(marks(garden,scale:scale),in:tray,on:ctx)
            for s in garden.stones { place(rocks[s.id],in:s.frame,on:ctx) }
        }
    }
    static func png(_ garden: Garden) -> Data? {
        guard let image = picture(garden,scale:3) else { return nil }
        return NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
    }
}

struct LayerImage: View {
    let cg: CGImage?
    init(_ image: CGImage?) { cg = image }
    var body: some View {
        if let cg { Image(decorative:cg,scale:1).resizable().interpolation(.high) }
    }
}
