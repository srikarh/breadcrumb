import Foundation
import ScreenCaptureKit
import CoreGraphics
import AppKit

actor ScreenCapture {

    private var cachedContent: SCShareableContent?

    /// Call once at startup — triggers the TCC permission dialog early and caches
    /// the content list so captureMainDisplay() never needs to re-request it.
    func warmUp() async {
        cachedContent = try? await SCShareableContent.excludingDesktopWindows(
            false, onScreenWindowsOnly: true
        )
    }

    func captureMainDisplay() async -> CGImage? {
        // Refresh content if not yet cached (e.g. warmUp skipped or failed)
        if cachedContent == nil {
            cachedContent = try? await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: true
            )
        }

        guard let display = cachedContent?.displays.first else {
            print("[breadcrumb] No display available")
            return nil
        }

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.width          = Int(display.width)
        config.height         = Int(display.height)
        config.pixelFormat    = kCVPixelFormatType_32BGRA
        config.showsCursor    = false
        config.capturesAudio  = false

        return try? await withCheckedThrowingContinuation { continuation in
            SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: config
            ) { image, error in
                if let error = error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: image)
                }
            }
        }
    }
}

// MARK: - Image Helpers

extension CGImage {
    func jpegData(compressionQuality: CGFloat = 0.7) -> Data? {
        let bitmapRep = NSBitmapImageRep(cgImage: self)
        return bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: compressionQuality])
    }

    func pngData() -> Data? {
        let bitmapRep = NSBitmapImageRep(cgImage: self)
        return bitmapRep.representation(using: .png, properties: [:])
    }

    func resized(maxDimension: Int) -> CGImage? {
        let scale = CGFloat(maxDimension) / CGFloat(max(width, height))
        guard scale < 1.0 else { return self }

        let newWidth  = Int(CGFloat(width)  * scale)
        let newHeight = Int(CGFloat(height) * scale)

        guard let context = CGContext(
            data: nil,
            width: newWidth,
            height: newHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.interpolationQuality = .high
        context.draw(self, in: CGRect(x: 0, y: 0, width: newWidth, height: newHeight))
        return context.makeImage()
    }
}
