import AppKit
for n in [16,32,128,256,512] {
 for s in 1...2 {
 let w=CGFloat(n*s)
 let img=NSImage(size:NSSize(width:w,height:w))
 img.lockFocus()
 let t=NSAffineTransform(); t.scale(by:w/1024); t.concat()
 let bg=NSBezierPath(roundedRect:NSMakeRect(52,52,920,920),xRadius:212,yRadius:212)
 NSGradient(starting:NSColor(red:0.14,green:0.29,blue:0.47,alpha:1),ending:NSColor(red:0.04,green:0.06,blue:0.16,alpha:1))!.draw(in:bg,angle: -70)
 NSColor.systemYellow.setFill()
 NSBezierPath(ovalIn:NSMakeRect(348,348,328,328)).fill()
 for i in 0..<12 {
 let a=Double(i)*Double.pi/6
 let p=NSBezierPath(); p.move(to:NSPoint(x:512+231*cos(a),y:512+231*sin(a)));p.line(to:NSPoint(x:512+326*cos(a),y:512+326*sin(a)));p.lineCapStyle = .round;p.lineWidth=50;NSColor.white.setStroke();p.stroke()
 }
 img.unlockFocus()
 let name="build/MonitorGlow.iconset/icon_\(n)x\(n)"+(s==2 ? "@2x":"")+".png"
 try! NSBitmapImageRep(data:img.tiffRepresentation!)!.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name))
 }
}
