// トップに出す QR の絵（img/qr-app-store.svg）を作る。Mac の標準の部品（CoreImage・Vision）だけで動く。
// QR の中身は、印 site_qr の付いた App Store のキャンペーンリンク（サイトのバッジの印 site と分けて、App Store Connect でどちらから入れたかを見る）。
//
// 使い方（サイトのリポジトリのフォルダで）：
//   swift _tools/qr.swift 'https://apps.apple.com/app/apple-store/id6813794473?pt=129317212&ct=site_qr&mt=8' img/qr-app-store.svg
//
// 絵は 1 マスを 1 単位にした SVG で、周りに決まりどおりの白の縁を 4 マス付ける（今の URL で 37 マス、縁を入れて 45 マス）。
// 書いた後に Vision で読み、入れた URL と同じかを出す。
import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Vision

let args = CommandLine.arguments
guard args.count == 3 else {
    print("使い方: swift _tools/qr.swift <URL> <出す SVG>")
    exit(1)
}
let (message, svgPath) = (args[1], args[2])
let quiet = 4

// CoreImage の QR を 1 マス 1 画素の白黒にする
let filter = CIFilter.qrCodeGenerator()
filter.message = Data(message.utf8)
filter.correctionLevel = "M"
let image = filter.outputImage!
let cg = CIContext().createCGImage(image, from: image.extent)!
let (w, h) = (cg.width, cg.height)
var pixels = [UInt8](repeating: 0, count: w * h)
CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    .draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

// CoreImage が付ける白の縁を外し、黒いマスだけの n×n にする
let dark = (0..<h).map { y in (0..<w).map { x in pixels[y * w + x] < 128 } }
let rows = dark.indices.filter { dark[$0].contains(true) }
let cols = (0..<w).filter { x in dark.contains { $0[x] } }
let (top, left) = (rows.first!, cols.first!)
let n = cols.last! - left + 1
let module = { (x: Int, y: Int) in dark[top + y][left + x] }
let size = n + quiet * 2

// 行ごとに続いた黒いマスを 1 本の四角にして書く
var d = ""
for y in 0..<n {
    var x = 0
    while x < n {
        guard module(x, y) else { x += 1; continue }
        let start = x
        while x < n && module(x, y) { x += 1 }
        d += "M\(start + quiet) \(y + quiet)h\(x - start)v1h-\(x - start)z"
    }
}
let svg = """
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(size) \(size)" shape-rendering="crispEdges"><rect width="\(size)" height="\(size)" fill="#FFFFFF"/><path fill="#0E1A12" d="\(d)"/></svg>

"""
try! svg.write(toFile: svgPath, atomically: true, encoding: .utf8)

// 1 マス 8 画素の白黒に描き直して Vision で読む
let scale = 8, side = size * scale
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 1,
                              hasAlpha: false, isPlanar: false, colorSpaceName: .deviceWhite, bytesPerRow: side, bitsPerPixel: 8)!
for py in 0..<side {
    for px in 0..<side {
        let (x, y) = (px / scale - quiet, py / scale - quiet)
        let on = (0..<n).contains(x) && (0..<n).contains(y) && module(x, y)
        bitmap.bitmapData![py * side + px] = on ? 0 : 255
    }
}
let request = VNDetectBarcodesRequest()
request.symbologies = [.qr]
try! VNImageRequestHandler(cgImage: bitmap.cgImage!, options: [:]).perform([request])
let read = request.results?.first?.payloadStringValue
print("\(n)×\(n) マス（白の縁を入れて \(size)）を \(svgPath) に書いた")
print(read == message ? "読み取り：入れた URL と同じ" : "読み取り：違う → \(read ?? "読めない")")
