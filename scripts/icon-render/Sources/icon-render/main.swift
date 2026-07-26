//
//  main.swift
//  icon-render
//
//  渲染 macOS AppIcon 资产。
//  用法：
//    cd scripts/icon-render
//    swift run icon-render
//

import Foundation
import SwiftUI
import AppKit

struct IconOutput {
    let filename: String
    let pixelSize: CGFloat
    let match: [String: String]
}

let outputs: [IconOutput] = [
    .init(filename: "AppIcon-mac-16.png", pixelSize: 16, match: ["idiom": "mac", "scale": "1x", "size": "16x16"]),
    .init(filename: "AppIcon-mac-16@2x.png", pixelSize: 32, match: ["idiom": "mac", "scale": "2x", "size": "16x16"]),
    .init(filename: "AppIcon-mac-32.png", pixelSize: 32, match: ["idiom": "mac", "scale": "1x", "size": "32x32"]),
    .init(filename: "AppIcon-mac-32@2x.png", pixelSize: 64, match: ["idiom": "mac", "scale": "2x", "size": "32x32"]),
    .init(filename: "AppIcon-mac-128.png", pixelSize: 128, match: ["idiom": "mac", "scale": "1x", "size": "128x128"]),
    .init(filename: "AppIcon-mac-128@2x.png", pixelSize: 256, match: ["idiom": "mac", "scale": "2x", "size": "128x128"]),
    .init(filename: "AppIcon-mac-256.png", pixelSize: 256, match: ["idiom": "mac", "scale": "1x", "size": "256x256"]),
    .init(filename: "AppIcon-mac-256@2x.png", pixelSize: 512, match: ["idiom": "mac", "scale": "2x", "size": "256x256"]),
    .init(filename: "AppIcon-mac-512.png", pixelSize: 512, match: ["idiom": "mac", "scale": "1x", "size": "512x512"]),
    .init(filename: "AppIcon-mac-512@2x.png", pixelSize: 1024, match: ["idiom": "mac", "scale": "2x", "size": "512x512"]),
]

@MainActor
func renderPNG(size: CGFloat) -> Data? {
    let renderer = ImageRenderer(
        content: QuotaPalIcon(size: size, rounded: true)
            .frame(width: size, height: size)
    )
    renderer.scale = 1
    renderer.isOpaque = false
    guard let nsImage = renderer.nsImage,
          let tiff = nsImage.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff)
    else { return nil }
    return bitmap.representation(using: .png, properties: [:])
}

let projectRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()

let iconSet = projectRoot
    .appendingPathComponent("macos/QuotaPalMac/Assets.xcassets/AppIcon.appiconset", isDirectory: true)

func updateContentsJSON() throws {
    let url = iconSet.appendingPathComponent("Contents.json")
    let raw = try Data(contentsOf: url)
    guard var root = try JSONSerialization.jsonObject(with: raw) as? [String: Any],
          var images = root["images"] as? [[String: Any]]
    else { throw NSError(domain: "icon-render", code: 1) }

    for output in outputs {
        guard let index = images.firstIndex(where: { image in
            output.match.allSatisfy { image[$0.key] as? String == $0.value }
        }) else { continue }
        images[index]["filename"] = output.filename
    }

    root["images"] = images
    let data = try JSONSerialization.data(
        withJSONObject: root,
        options: [.prettyPrinted, .sortedKeys]
    )
    try data.write(to: url, options: .atomic)
}

@MainActor
func main() throws {
    guard FileManager.default.fileExists(atPath: iconSet.path) else {
        throw NSError(
            domain: "icon-render",
            code: 2,
            userInfo: [NSLocalizedDescriptionKey: "macOS AppIcon.appiconset not found"]
        )
    }

    print("rendering macOS AppIcon to \(iconSet.path)")
    for output in outputs {
        guard let data = renderPNG(size: output.pixelSize) else {
            throw NSError(
                domain: "icon-render",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "render failed for \(output.filename)"]
            )
        }
        try data.write(
            to: iconSet.appendingPathComponent(output.filename),
            options: .atomic
        )
        print("• wrote \(output.filename) (\(data.count) bytes)")
    }
    try updateContentsJSON()
    print("✓ done")
}

do {
    try MainActor.assumeIsolated { try main() }
} catch {
    fputs("error: \(error.localizedDescription)\n", stderr)
    exit(1)
}
