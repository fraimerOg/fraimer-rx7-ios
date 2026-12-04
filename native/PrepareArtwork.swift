import Foundation
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers

func crop(_ source:Int,_ name:String,_ x:Int,_ y:Int,_ w:Int,_ h:Int) throws {
    let input=URL(fileURLWithPath:"native/generated/reference-\(source).jpg")
    guard let reader=CGImageSourceCreateWithURL(input as CFURL,nil),
          let original=CGImageSourceCreateImageAtIndex(reader,0,nil),
          let image=original.cropping(to:CGRect(x:x,y:y,width:w,height:h)) else { throw NSError(domain:"RX7Crop",code:1,userInfo:[NSLocalizedDescriptionKey:name]) }
    let output=URL(fileURLWithPath:"native/generated/\(name).png")
    guard let writer=CGImageDestinationCreateWithURL(output as CFURL,UTType.png.identifier as CFString,1,nil) else { throw NSError(domain:"RX7Crop",code:2) }
    CGImageDestinationAddImage(writer,image,nil)
    guard CGImageDestinationFinalize(writer) else { throw NSError(domain:"RX7Crop",code:3) }
}
try crop(2,"logo",226,65,414,169)
try crop(1,"emblem",225,320,405,245)
try crop(0,"freefire",105,750,255,180)
try crop(0,"freefiremax",105,1042,255,180)
try crop(2,"flame-left",0,100,35,1550)
try crop(2,"flame-right",817,100,35,1550)
for (i,y) in [919,1035,1150,1260,1372,1475].enumerated() {
    try crop(1,"function-\(i)",65,y,105,88)
}
try crop(0,"appicon",66,144,126,126)
