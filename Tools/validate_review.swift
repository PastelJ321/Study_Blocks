import AppKit
import CryptoKit
import ImageIO
import Foundation
let root=URL(fileURLWithPath:FileManager.default.currentDirectoryPath),qa=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("build/QA")
func digest(_ data:Data)->String {SHA256.hash(data:data).map {String(format:"%02x",$0)}.joined()}
var rows:[[String:Any]]=[]
for file in try FileManager.default.contentsOfDirectory(at:qa.appendingPathComponent("Before"),includingPropertiesForKeys:nil) where file.pathExtension == "png" {
 let after=qa.appendingPathComponent("After/"+file.lastPathComponent)
 guard let a=NSBitmapImageRep(data:try Data(contentsOf:file)),let b=NSBitmapImageRep(data:try Data(contentsOf:after)) else {fatalError("Missing pair: \(file)")}
 let old=digest(Data(bytes:a.bitmapData!,count:a.bytesPerRow*a.pixelsHigh)),new=digest(Data(bytes:b.bitmapData!,count:b.bytesPerRow*b.pixelsHigh))
 precondition(a.pixelsWide==b.pixelsWide && a.pixelsHigh==b.pixelsHigh,"dimension mismatch")
 precondition(old != new,"unchanged UI pair: \(file.lastPathComponent)")
 rows.append(["file":file.lastPathComponent,"width":a.pixelsWide,"height":a.pixelsHigh,"beforePixelsSHA256":old,"afterPixelsSHA256":new,"differentPixels":true,"kind":"offscreen render; native controls represented separately"])
}
for name in ["rail-window","steam-travel","sail-deck"] {
 let file=qa.appendingPathComponent("Scenes/"+name+".gif")
 let source=CGImageSourceCreateWithURL(file as CFURL,nil)!
 precondition(CGImageSourceGetCount(source)==40)
 rows.append(["file":name+".gif","frames":40,"duration":5,"kind":"offscreen sequential frames at 8fps"])
}
let out=root.appendingPathComponent("Docs/Journey/Overhaul/Results")
try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys]).write(to:out.appendingPathComponent("image-validation.json"))
print("Validated \(rows.count-3) changed image pairs and 3 motion sequences")
