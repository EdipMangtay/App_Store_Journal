import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct ImageAnnotation: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: String
    var x: Double, y: Double, endX: Double, endY: Double
    var text = ""
}
struct ScreenshotDraft: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String, category: String
    var imageData: Data, thumbnailData: Data
    var annotations: [ImageAnnotation] = []
    init(id: UUID = UUID(), name: String, category: String, imageData: Data, thumbnailData: Data, annotations: [ImageAnnotation] = []) {
        self.id = id; self.name = name; self.category = category; self.imageData = imageData; self.thumbnailData = thumbnailData; self.annotations = annotations
    }
    init(_ model: TradeScreenshot) throws {
        id = model.id; name = model.name; category = model.category; imageData = model.imageData; thumbnailData = model.thumbnailData
        annotations = model.annotationData.isEmpty ? [] : try JSONDecoder().decode([ImageAnnotation].self, from: model.annotationData)
    }
}
enum ScreenshotService {
    static func load(_ url: URL, category: String) throws -> ScreenshotDraft {
        let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 30_000_000 else { throw JournalError(message: "Images must be smaller than 30 MB.") }
        let data = try Data(contentsOf: url)
        return try load(data: data, name: url.lastPathComponent, category: category)
    }

    static func load(data: Data, name: String, category: String) throws -> ScreenshotDraft {
        guard data.count <= 30_000_000 else { throw JournalError(message: "Images must be smaller than 30 MB.") }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, Double(width) * Double(height) <= 100_000_000 else {
            throw JournalError(message: "Choose a supported image under 100 megapixels.")
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 640,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let thumbnail = NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.82]) else {
            throw JournalError(message: "Could not generate image preview.")
        }
        return ScreenshotDraft(name: name, category: category, imageData: data, thumbnailData: thumbnail)
    }

    static func fromPasteboard(category: String = "Entry") throws -> [ScreenshotDraft] {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            let loaded = urls.compactMap { try? load($0, category: category) }
            if !loaded.isEmpty { return loaded }
        }
        if let png = pb.data(forType: .png) {
            return [try load(data: png, name: "Pano-\(Int(Date().timeIntervalSince1970)).png", category: category)]
        }
        if let tiff = pb.data(forType: .tiff),
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            return [try load(data: png, name: "Pano-\(Int(Date().timeIntervalSince1970)).png", category: category)]
        }
        if let image = NSImage(pasteboard: pb),
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            return [try load(data: png, name: "Pano-\(Int(Date().timeIntervalSince1970)).png", category: category)]
        }
        return []
    }
}
