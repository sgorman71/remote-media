import AppKit

@MainActor
enum ApplicationIcon {
    static func image(in bundle: Bundle) -> NSImage? {
        guard let name = bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
              !name.isEmpty else { return nil }
        let path = name as NSString
        let suffix = path.pathExtension.isEmpty ? "icns" : path.pathExtension
        let resource = path.pathExtension.isEmpty ? name : path.deletingPathExtension
        guard let url = bundle.url(forResource: resource, withExtension: suffix),
              let image = NSImage(contentsOf: url), image.isValid else { return nil }
        return image
    }

    @discardableResult
    static func apply(from bundle: Bundle = .main, to application: NSApplication) -> Bool {
        guard let icon = image(in: bundle) else { return false }
        application.applicationIconImage = icon
        return true
    }
}
