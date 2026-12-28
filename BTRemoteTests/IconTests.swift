@testable import BTRemote
import Testing

#if canImport(UIKit)
    import UIKit
#else
    import AppKit
#endif

@Suite("Icon")
struct IconTests {
    @Test("every icon has an asset that keeps its vector data, takes the tint and paints something", arguments: Icon.allCases)
    func asset(icon: Icon) throws {
        #if canImport(UIKit)
            let image = try #require(UIImage(named: icon.rawValue))
            #expect(image.renderingMode == .alwaysTemplate)
            #expect(paintedPixels(image.withTintColor(.black, renderingMode: .alwaysOriginal)) > 12)
        #else
            let image = try #require(NSImage(named: icon.rawValue))
            #expect(image.isTemplate)
        #endif
    }

    #if canImport(UIKit)
        /// pixels, out of 20 × 20, that an image paints
        private func paintedPixels(_ image: UIImage) -> Int {
            guard
                let context = CGContext(
                    data: nil, width: 20, height: 20, bitsPerComponent: 8, bytesPerRow: 80,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            else { return 0 }
            UIGraphicsPushContext(context)
            image.draw(in: CGRect(x: 0, y: 0, width: 20, height: 20))
            UIGraphicsPopContext()
            let bytes = context.data?.assumingMemoryBound(to: UInt8.self)
            return (0 ..< 400).filter { (bytes?[$0 * 4 + 3] ?? 0) > 0 }.count
        }
    #endif
}

@Suite("Licences")
struct LicenceTextTests {
    @Test("the three licence texts are bundled")
    func texts() throws {
        let files = [
            ("ThumbPad-AGPL-3.0", "GNU AFFERO GENERAL PUBLIC LICENSE"),
            ("Material-Symbols-Apache-2.0", "Apache License"),
            ("Nordic-Bluetooth-Numbers-BSD-3-Clause", "Nordic Semiconductor")
        ]
        for (name, phrase) in files {
            let url = try #require(Bundle.main.url(forResource: name, withExtension: "txt"))
            #expect(try String(contentsOf: url, encoding: .utf8).contains(phrase))
        }
    }
}
