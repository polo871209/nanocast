import CoreText
import Foundation
import Testing

#if SWIFT_PACKAGE
    @testable import ClipboardTextHelper
#endif

extension ScreenshotSuite {
    @Suite("Text")
    struct ScreenshotTextTests {
        @Test func aSmallCaptureReadsInOneTile() async throws {
            let small = try Self.canvas(width: 1200, height: 600)
            Self.draw("Quarterly report 7391", in: small, at: CGPoint(x: 40, y: 80))
            let text = try await ScreenshotTextExtractor.extract(from: try #require(small.makeImage()))
            #expect(text.contains("Quarterly report 7391"))
        }

        @Test func aFiveKCaptureReadsThroughTilesInRowOrderAndASeamLineOnce() async throws {
            let words = (0..<120).map { "word\($0 * 37 % 1000)x" }
            let wide = try Self.canvas(width: 5120, height: 2880)
            for (index, word) in words.enumerated() {
                Self.draw(word, in: wide, at: CGPoint(x: 60 + index % 6 * 840, y: 60 + index / 6 * 136))
            }
            Self.draw("ACROSS THE SEAM 4826", in: wide, at: CGPoint(x: 1900, y: 2440))
            let text = try await ScreenshotTextExtractor.extract(from: try #require(wide.makeImage()))

            #expect(words.filter(text.contains).count >= words.count * 95 / 100)
            let corners = [words[1], words[words.count - 1]].compactMap { text.range(of: $0)?.lowerBound }
            #expect(corners.count == 2 && corners[0] < corners[1], "tiles read at once still join in row order")
            #expect(text.components(separatedBy: "ACROSS THE SEAM 4826").count - 1 == 1)
        }

        @Test func aLongCaptureReadsToTheTextBound() async throws {
            let long = try Self.canvas(width: 2400, height: 20_000)
            for row in 0..<550 {
                let sentence = String(repeating: "lorem ipsum dolor sit amet ", count: 4)
                Self.draw(sentence, in: long, at: CGPoint(x: 40, y: 20 + row * 36), size: 24)
            }
            let text = try await ScreenshotTextExtractor.extract(from: try #require(long.makeImage()))
            #expect(text.utf8.count > ClipboardTextExtractor.maximumTextBytes - 200)
            #expect(text.utf8.count <= ClipboardTextExtractor.maximumTextBytes)
        }

        private static func canvas(width: Int, height: Int) throws -> CGContext {
            let context = try #require(
                CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            return context
        }

        private static func draw(_ text: String, in context: CGContext, at origin: CGPoint, size: CGFloat = 40) {
            let attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName(
                    "Helvetica" as CFString, size, nil)
            ]
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
            context.saveGState()
            context.translateBy(x: origin.x, y: origin.y + size)
            context.scaleBy(x: 1, y: -1)
            context.textPosition = .zero
            CTLineDraw(line, context)
            context.restoreGState()
        }
    }
}
