import Cocoa
let img=NSImage(size:NSSize(width:1024,height:1024))
img.lockFocus()
let box=NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:186,yRadius:186)
NSGraphicsContext.saveGraphicsState()
let shadow=NSShadow();shadow.shadowBlurRadius=18;shadow.shadowOffset=NSSize(width:0,height:-10);shadow.shadowColor=NSColor.black.withAlphaComponent(0.25);shadow.set();box.fill()
NSGraphicsContext.restoreGraphicsState()
func c(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->NSColor{NSColor(srgbRed:r,green:g,blue:b,alpha:1)}
NSGradient(colors:[c(0.24,0.85,1),c(0.05,0.45,0.98),c(0.14,0.15,0.69)])!.draw(in:box,angle:-68)
NSColor.white.withAlphaComponent(0.4).setStroke();box.lineWidth=3;box.stroke()
let f=NSBezierPath()
func point(_ x:CGFloat,_ y:CGFloat)->NSPoint{NSPoint(x:x,y:y)}
func curve(_ a:CGFloat,_ b:CGFloat,_ d:CGFloat,_ e:CGFloat,_ x:CGFloat,_ y:CGFloat){f.curve(to:point(x,y),controlPoint1:point(a,b),controlPoint2:point(d,e))}
f.move(to:point(297,261));curve(361,495,428,740,803,797);curve(786,678,751,600,694,551);f.line(to:point(568,511));f.line(to:point(673,519));curve(612,423,521,392,410,382);curve(485,506,580,611,670,690);curve(523,592,410,439,315,254);f.close()
NSColor.white.setFill();f.fill()
let drop=NSBezierPath();drop.move(to:point(499,352));drop.curve(to:point(499,208),controlPoint1:point(483,323),controlPoint2:point(384,211));drop.curve(to:point(499,352),controlPoint1:point(614,211),controlPoint2:point(515,323));drop.fill()
img.unlockFocus()
let rep=NSBitmapImageRep(data:img.tiffRepresentation!)!
try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"icon.png"))
