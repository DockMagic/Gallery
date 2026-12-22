expect(abs(Pour.phase(176)-2*Double.pi)<0.0001,"one rotation")
expect(Pour.strength(0)==1 && Pour.strength(3.6)==0,"release endpoints")
for i in 1...36 {
    let t = Double(i)/10
    expect(Pour.strength(t)<=Pour.strength(t-0.1),"continuous decay")
}
for length: CGFloat in [180,576,1388,2100] {
    for side in [true,false] {
        let size = side ? CGSize(width:77,height:length) : CGSize(width:length,height:77)
        let divider = side ? CGRect(x:16,y:length-44,width:44,height:1) : CGRect(x:length-70,y:10,width:1,height:50)
        let plus = side ? CGRect(x:15,y:length-33,width:22,height:22) : CGRect(x:length-46,y:8,width:26,height:26)
        let slot = Pour.spoonSlot(size,side:side,divider:divider,buttons:[plus])
        expect(CGRect(origin:.zero,size:size).contains(slot) && min(slot.height/40,slot.width/13)>=0.69,"whole spoon")
        expect(![divider,plus].contains(where:{$0.intersects(slot)}),"clear controls")
        expect(Pour.lip(size)>8,"ceramic thickness")
        for span: CGFloat in [48,77,144,308] {
            let tile = side ? CGRect(x:3,y:24,width:71,height:span) : CGRect(x:12,y:6,width:span,height:65)
            let circle = Pour.spiral(tile,size)
            expect(circle.width==circle.height && circle.width>=48,"fixed aspect")
            expect(circle.midX==tile.midX && circle.midY==tile.midY,"tile center")
        }
    }
}
func luminance(_ hex:Int,_ alpha:Double)->Double {
    func channel(_ shift:Int)->Double {
        let n = Double((hex >> shift)&255)
        let base = Double((0x200901 >> shift)&255)
        let v = (alpha*n+(1-alpha)*base)/255
        return v<0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for color in [0xfff5da,0xffedcf] {
    let ratio = (luminance(color,1)+0.05)/(luminance(0xffbb65,1-Pour.shade+0.035)+0.05)
    print(ratio)
    expect(ratio>4.5,"contrast over brightest bubble")
}
