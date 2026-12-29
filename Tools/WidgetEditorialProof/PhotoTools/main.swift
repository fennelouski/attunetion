import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Build reduced, metadata-free sRGB JPEG derivatives from an approved source.
// A luminance tone curve baked into the photograph (not text) guarantees ink
// contrast under any crop. Verify the DECoded JPEG after compression.
struct Pixels {
    var data:[UInt8]; let width:Int; let height:Int
    init(image:CGImage) {
        width=image.width;height=image.height; let w=width,h=height
        data=[UInt8](repeating:255,count:w*h*4)
        data.withUnsafeMutableBytes { bytes in
            let c=CGContext(data:bytes.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
            c.interpolationQuality = .high;c.setFillColor(red:0,green:0,blue:0,alpha:1);c.fill(CGRect(x:0,y:0,width:w,height:h));c.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        }
    }
    var image:CGImage {
        CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),provider:CGDataProvider(data:Data(data) as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
    }
    static let lin:[Double]=(0...255).map { v in let x=Double(v)/255;return x<=0.04045 ? x/12.92:pow((x+0.055)/1.055,2.4) }
    static func encoded(_ x:Double)->UInt8 { let a=max(0,min(1,x));let v=a<=0.0031308 ? 12.92*a:1.055*pow(a,1/2.4)-0.055;return UInt8(clamping:Int((v*255).rounded())) }
    mutating func remap(_ mode:String) {
        for i in stride(from:0,to:data.count,by:4) {
            let r=Self.lin[Int(data[i])],g=Self.lin[Int(data[i+1])],b=Self.lin[Int(data[i+2])]
            let y=0.2126*r+0.7152*g+0.0722*b
            let target: Double
            if mode=="light" { target=0.30+0.54*pow(y,0.78) }
            else if mode=="night" { target=min(0.125,y*1.45) }
            else { target=0.139*pow(y,0.65) }
            if target>y {
                let a=(target-y)/max(0.0001,1-y)
                data[i]=Self.encoded(r+(1-r)*a);data[i+1]=Self.encoded(g+(1-g)*a);data[i+2]=Self.encoded(b+(1-b)*a)
            } else {
                let ratio=target/max(0.0001,y)
                data[i]=Self.encoded(r*ratio);data[i+1]=Self.encoded(g*ratio);data[i+2]=Self.encoded(b*ratio)
            }
        }
    }
    func luminanceRange()->(Double,Double) {
        var lo=1.0,hi=0.0
        for i in stride(from:0,to:data.count,by:4) {
            let y=0.2126*Self.lin[Int(data[i])]+0.7152*Self.lin[Int(data[i+1])]+0.0722*Self.lin[Int(data[i+2])]
            lo=min(lo,y);hi=max(hi,y)
        };return(lo,hi)
    }
}
let args=CommandLine.arguments
precondition(args.count==4,"Usage <dark|light|night> <input> <output>")
let mode=args[1];precondition(["dark","light","night"].contains(mode))
let input=URL(fileURLWithPath:args[2]),output=URL(fileURLWithPath:args[3])
let source=CGImageSourceCreateWithURL(input as CFURL,[kCGImageSourceShouldCache:false] as CFDictionary)!
precondition(CGImageSourceGetCount(source)==1)
let resized=CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1280] as CFDictionary)!
var pixels=Pixels(image:resized);pixels.remap(mode)
var quality = 0.83
var data = NSMutableData()
repeat {
    data = NSMutableData()
    let destination=CGImageDestinationCreateWithData(data,UTType.jpeg.identifier as CFString,1,nil)!
    CGImageDestinationAddImage(destination,pixels.image,[kCGImageDestinationLossyCompressionQuality:quality] as CFDictionary)
    precondition(CGImageDestinationFinalize(destination))
    quality -= 0.06
} while data.length>245_000 && quality>=0.47
precondition(data.length<350_000,"Image exceeds 350KB")
let check=CGImageSourceCreateWithData(data as CFData,nil)!;let decoded=CGImageSourceCreateImageAtIndex(check,0,nil)!;let decodedPixels=Pixels(image:decoded);let (lo,hi)=decodedPixels.luminanceRange()
let ink=mode=="light" ? 0.0:1.0
let ratio=(mode=="light" ? (lo+0.05)/(ink+0.05):(ink+0.05)/(hi+0.05))
precondition(ratio>=4.5,"Actual JPEG contrast fails: \(ratio)")
let props=CGImageSourceCopyPropertiesAtIndex(check,0,nil)! as NSDictionary
let exif=props[kCGImagePropertyExifDictionary] as? NSDictionary
let permittedExif=Set(["PixelXDimension","PixelYDimension","ColorSpace","ExifVersion","FlashPixVersion","ComponentsConfiguration"])
precondition(props[kCGImagePropertyGPSDictionary]==nil && props[kCGImagePropertyIPTCDictionary]==nil && props[kCGImagePropertyTIFFDictionary]==nil && (exif?.allKeys.allSatisfy{ permittedExif.contains($0 as? String ?? "") } ?? true),"Personal metadata survived")
try (data as Data).write(to:output,options:.atomic)
let result:[String:Any]=["width":decoded.width,"height":decoded.height,"bytes":data.length,"minimumLinearLuminance":lo,"maximumLinearLuminance":hi,"minimumInkContrast":ratio,"mode":mode,"metadataRemoved":true]
print(String(data:try JSONSerialization.data(withJSONObject:result,options:[.sortedKeys]),encoding:.utf8)!)
