import SwiftUI

struct TravelLabels: View {
    var body: some View {
        HStack(spacing:12) {
            VStack(spacing:1) {
                Image(systemName:"mountain.2.fill").font(.system(size:17))
                Text("ALPS").tracking(2)
            }.frame(width:65,height:41).background(teal,in:Ellipse())
                .overlay(Ellipse().stroke(cream,lineWidth:2)).rotationEffect(.degrees(-10))
            HStack(spacing:4) {
                Image(systemName:"airplane")
                Text("AIR MAIL")
            }.padding(5).background(rust).border(cream,width:2).rotationEffect(.degrees(6))
            VStack(spacing:1) {
                Image(systemName:"sun.max.fill").font(.system(size:16))
                Text("SEA")
            }.frame(width:39,height:39).background(Color(red:0.15,green:0.32,blue:0.49),in:Circle())
                .overlay(Circle().stroke(cream,lineWidth:2)).rotationEffect(.degrees(-9))
        }.font(.system(size:10,weight:.black,design:.serif)).foregroundStyle(cream)
        .shadow(color:ink.opacity(0.5),radius:1,y:2)
    }
}
struct Corners: View {
    var body: some View {
        VStack {
            ForEach(0..<2) { i in
                if i == 1 { Spacer() }
                HStack {
                    ForEach(0..<2) { j in
                        if j == 1 { Spacer() }
                        Circle().fill(ink).frame(width:36,height:36)
                            .overlay(Circle().fill(cream).frame(width:4,height:4)
                                .offset(x:j == 0 ? 6 : -6,y:i == 0 ? 6 : -6))
                    }
                }
            }
        }.padding(-12).clipShape(RoundedRectangle(cornerRadius:19)).allowsHitTesting(false)
    }
}

struct FoldedItem: View {
    var item: Thing
    var index: Int
    var body: some View {
        let color = [teal,rust,Color(red:0.19,green:0.30,blue:0.47),Color(red:0.45,green:0.23,blue:0.28)][index % 4]
        let cloth = RoundedRectangle(cornerRadius:10)
        VStack(spacing:4) {
            ZStack(alignment:.top) {
                Capsule().fill(ink.opacity(0.65)).frame(width:29,height:19)
                    .overlay(Capsule().stroke(color.opacity(0.8),lineWidth:3)).offset(y:-7)
                HStack {
                    ForEach(0..<2) { i in
                        if i == 1 { Spacer() }
                        RoundedRectangle(cornerRadius:3).fill(.white.opacity(0.23)).frame(width:31,height:12)
                            .rotationEffect(.degrees(i == 0 ? -32 : 32))
                    }
                }.padding(.horizontal,-5)
            }.frame(height:18)
            Text(item.name).font(.system(size:13,weight:.bold,design:.rounded))
                .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true).padding(.horizontal,5)
            HStack(spacing:6) {
                Rectangle().frame(height:1)
                Image(systemName:"checkmark").font(.system(size:10,weight:.black))
                Rectangle().frame(height:1)
            }.opacity(0.8).padding(.horizontal,6)
        }.padding(.bottom,5).foregroundStyle(cream)
            .background(color.gradient).clipShape(cloth)
            .overlay(cloth.strokeBorder(.white.opacity(0.35),lineWidth:1))
            .shadow(color:color,radius:0,y:4)
            .shadow(color:ink.opacity(0.45),radius:1,y:2)
    }
}
