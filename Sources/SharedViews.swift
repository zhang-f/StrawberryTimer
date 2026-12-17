import SwiftUI
import AppKit

enum Res {
    static func image(_ name: String) -> NSImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }
    static let strawberry: NSImage = image("strawberry") ?? NSImage()
    /// 菜单栏用：20×26 像素图按 10×13 点显示（Retina 上像素清晰）
    static let menuBar: NSImage = {
        let img = image("menubar@2x") ?? NSImage()
        img.size = NSSize(width: 10, height: 13)
        return img
    }()
}

/// 像素草莓（最近邻缩放，保持像素风不糊）
struct PixelStrawberry: View {
    var size: CGFloat
    var body: some View {
        Image(nsImage: Res.strawberry)
            .resizable()
            .interpolation(.none)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    }
}
