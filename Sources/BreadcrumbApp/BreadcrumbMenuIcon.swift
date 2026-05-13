import SwiftUI
import AppKit

/// Breadcrumb trail icon — 4 dots on a rising arc, oldest→newest, smallest→largest.
/// Uses a template NSImage so the system handles light/dark tinting automatically.
/// The newest dot pulses when the engine is analyzing.
struct BreadcrumbMenuIcon: View {
    let isAnalyzing: Bool

    var body: some View {
        if isAnalyzing {
            TimelineView(.animation) { tl in
                image(phase: tl.date.timeIntervalSinceReferenceDate)
            }
        } else {
            image(phase: 0)
        }
    }

    private func image(phase: Double) -> some View {
        Image(nsImage: makeTemplateImage(phase: phase))
            .resizable()
            .frame(width: 18, height: 18)
    }

    private func makeTemplateImage(phase: Double) -> NSImage {
        // Dot layout: (relX, relY-from-bottom, radius, alpha)
        // NSImage with flipped:false has Y=0 at bottom, so y = 1 - canvas_y
        let crumbs: [(x: CGFloat, y: CGFloat, r: CGFloat, alpha: CGFloat)] = [
            (0.14, 0.26, 1.5, 0.30),
            (0.38, 0.42, 2.0, 0.52),
            (0.63, 0.57, 2.6, 0.74),
            (0.86, 0.70, 3.4, 1.00),
        ]
        let pulse = CGFloat(isAnalyzing ? sin(phase * .pi * 2.5) * 0.5 + 0.5 : 0)

        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            for (i, crumb) in crumbs.enumerated() {
                let isLast = i == crumbs.count - 1
                let r = isLast ? crumb.r + pulse * 1.2 : crumb.r
                NSColor.black.withAlphaComponent(crumb.alpha).setFill()
                let circle = NSRect(
                    x: crumb.x * rect.width - r,
                    y: crumb.y * rect.height - r,
                    width: r * 2,
                    height: r * 2
                )
                NSBezierPath(ovalIn: circle).fill()
            }
            return true
        }
        img.isTemplate = true
        return img
    }
}

#Preview {
    HStack(spacing: 20) {
        BreadcrumbMenuIcon(isAnalyzing: false)
        BreadcrumbMenuIcon(isAnalyzing: true)
    }
    .padding()
    .background(.black)
}
