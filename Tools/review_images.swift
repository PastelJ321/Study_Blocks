import AppKit
import Foundation
let root=URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
let qa=root.appendingPathComponent("build/QA"),out=root.appendingPathComponent("Docs/Journey/Overhaul/Previews")
try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
func sheet(_ name:String,_ entries:[(String,String)],columns:Int,width:Double,height:Double) {
 let rows=(entries.count+columns-1)/columns
 let result=NSImage(size:NSSize(width:width*Double(columns),height:height*Double(rows)))
 result.lockFocus();NSColor(calibratedWhite:0.10,alpha:1).setFill();NSRect(origin:.zero,size:result.size).fill()
 for (i,entry) in entries.enumerated() {
  let frame=NSRect(x:Double(i%columns)*width,y:Double(rows-1-i/columns)*height,width:width,height:height)
  if let image=NSImage(contentsOf:qa.appendingPathComponent(entry.0)) {
   let available=NSRect(x:frame.minX,y:frame.minY+27,width:width,height:height-27)
   let scale=min(available.width/image.size.width,available.height/image.size.height)
   image.draw(in:NSRect(x:available.midX-image.size.width*scale/2,y:available.midY-image.size.height*scale/2,width:image.size.width*scale,height:image.size.height*scale))
  }
  (entry.1 as NSString).draw(at:NSPoint(x:frame.minX+10,y:frame.minY+7),withAttributes:[.font:NSFont.systemFont(ofSize:12,weight:.medium),.foregroundColor:NSColor.white])
 }
 result.unlockFocus()
 let bitmap=NSBitmapImageRep(data:result.tiffRepresentation!)!
 try! bitmap.representation(using:.png,properties:[:])!.write(to:out.appendingPathComponent(name+".png"))
}
for page in ["today","courses","plan","history","journey-map","journey-journal"] {
 for mode in ["light","dark"] {
  let name=page+"-"+mode
  sheet(name,[("Before/"+name+".png","7043eae · Before · offscreen"),("After/"+name+".png","After · offscreen · same QA data")],columns:2,width:590,height:420)
 }
}
for page in ["today","courses","plan","history"] {
 let name=page+"-compact"
 sheet(name,[("Before/"+name+".png","Before · compact"),("After/"+name+".png","After · compact")],columns:2,width:500,height:390)
}
for vehicle in ["express","ferry"] {
 sheet("sequence-"+vehicle,[0,15,30,60,120,240,480].map {("Scenes/sequence-\(vehicle)-\($0)m.png","\($0) min · deterministic world sample")},columns:4,width:360,height:252)
}
