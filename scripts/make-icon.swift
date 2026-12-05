// make-icon.swift
//
// Draws the app icon of timezone and writes the Icon Composer document
// timezone/AppIcon.icon. The document holds two files:
//
// - icon.json: the background gradients and the layer settings. The light
//   appearance has an orange gradient and a white mark. The dark appearance
//   has a charcoal gradient and an orange mark.
// - Assets/mark.png: the mark, 1024x1024 px, white on a transparent
//   background. The mark is a globe that is also a clock face. The geometry
//   is original. The script draws only paths. It renders no system symbol and
//   no font glyph.
//
// The system masks the square layer to the app icon shape. The build
// (actool) makes every size and appearance from this one document.
//
// Run the script from the repository root:
//
//     swift scripts/make-icon.swift
//
// To also write preview PNGs (light and dark, 1024, 128, 32 and 16 px) with
// the ictool command of Icon Composer, give an output folder:
//
//     swift scripts/make-icon.swift --preview /path/to/folder
//
// The script writes the same bytes on each run.

import CoreGraphics
import Foundation
import ImageIO

// MARK: - Design values

/// Canvas size of the layer image in pixels.
let canvas = 1024.0

/// Radius of the dial ring (to the centre of the stroke).
let dialRadius = 268.0

/// Stroke width of the dial ring and the clock hands.
let mainStroke = 54.0

/// Stroke width of the globe lines.
let globeStroke = 28.0

/// Opacity of the globe lines. The globe lines are lighter than the hands.
let globeAlpha = 0.5

/// Tilt of the globe axis in degrees, counterclockwise. A positive value
/// tilts the top of the axis to the left. With this tilt, the upper latitude
/// arc stays clear of the clock hands.
let globeTiltDegrees = 20.0

/// Clear space between a clock hand and a globe line.
let handGap = 16.0

/// Hour hand: direction in clock hours and length as a part of the radius.
let hourHand = (hours: 10.0, length: 0.50)

/// Minute hand: direction in clock hours and length as a part of the radius.
let minuteHand = (hours: 2.0, length: 0.74)

/// Radius of the centre dot.
let hubRadius = 40.0

/// Colours as "space:r,g,b,a" strings in the format of icon.json.
let lightTop = "srgb:1.00000,0.72157,0.25098,1.00000"
let lightBottom = "srgb:0.95686,0.36078,0.11765,1.00000"
let darkTop = "srgb:0.23137,0.23137,0.25098,1.00000"
let darkBottom = "srgb:0.09804,0.09804,0.10980,1.00000"
let darkMark = "srgb:1.00000,0.56471,0.18824,1.00000"

// MARK: - Geometry

let center = CGPoint(x: canvas / 2, y: canvas / 2)

/// Returns the point at a clock position. Twelve o'clock points up.
func clockPoint(hours: Double, length: Double) -> CGPoint {
    let angle = (90.0 - hours * 30.0) * Double.pi / 180.0
    let distance = dialRadius * length
    return CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
}

/// Returns the globe lines: one meridian ellipse and two latitude arcs,
/// turned by the globe tilt.
func globePath() -> CGPath {
    let path = CGMutablePath()
    let radius = dialRadius
    // The meridian is an ellipse that touches the dial at both poles.
    let meridianWidth = radius * 0.44
    path.addEllipse(
        in: CGRect(x: -meridianWidth, y: -radius, width: meridianWidth * 2, height: radius * 2))
    // The latitude arcs are the front halves of flat ellipses. The arcs bend
    // down, as on a globe that the viewer sees from a little above.
    for latitude in [-0.42, 0.58] {
        let y = radius * latitude
        let halfWidth = (radius * radius - y * y).squareRoot()
        let depth = halfWidth * 0.22
        path.move(to: CGPoint(x: -halfWidth, y: y))
        path.addCurve(
            to: CGPoint(x: halfWidth, y: y),
            control1: CGPoint(x: -halfWidth, y: y - depth * 4 / 3),
            control2: CGPoint(x: halfWidth, y: y - depth * 4 / 3))
    }
    var transform = CGAffineTransform(translationX: center.x, y: center.y)
        .rotated(by: globeTiltDegrees * Double.pi / 180.0)
    return path.copy(using: &transform) ?? path
}

/// Returns the two clock hands as one open path from the centre.
func handsPath() -> CGPath {
    let path = CGMutablePath()
    path.move(to: clockPoint(hours: hourHand.hours, length: hourHand.length))
    path.addLine(to: center)
    path.addLine(to: clockPoint(hours: minuteHand.hours, length: minuteHand.length))
    return path
}

// MARK: - Drawing

func drawMark() -> CGImage {
    let size = Int(canvas)
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
        let context = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else {
        fatalError("cannot create the drawing context")
    }
    let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
    context.setShouldAntialias(true)
    context.setLineCap(.round)
    context.setLineJoin(.round)

    // 1. Globe lines, clipped to the inside of the dial.
    context.saveGState()
    let inner = dialRadius - mainStroke / 2
    context.addEllipse(
        in: CGRect(x: center.x - inner, y: center.y - inner, width: inner * 2, height: inner * 2))
    context.clip()
    context.setStrokeColor(white.copy(alpha: globeAlpha) ?? white)
    context.setLineWidth(globeStroke)
    context.addPath(globePath())
    context.strokePath()
    context.restoreGState()

    // 2. Clear space around the hands and the centre dot.
    context.saveGState()
    context.setBlendMode(.clear)
    context.setLineWidth(mainStroke + handGap * 2)
    context.addPath(handsPath())
    context.strokePath()
    let clearRadius = hubRadius + handGap
    context.fillEllipse(
        in: CGRect(
            x: center.x - clearRadius, y: center.y - clearRadius, width: clearRadius * 2,
            height: clearRadius * 2))
    context.restoreGState()

    // 3. Dial ring, hands and centre dot at full weight.
    context.setStrokeColor(white)
    context.setFillColor(white)
    context.setLineWidth(mainStroke)
    context.strokeEllipse(
        in: CGRect(
            x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2,
            height: dialRadius * 2))
    context.addPath(handsPath())
    context.strokePath()
    context.fillEllipse(
        in: CGRect(
            x: center.x - hubRadius, y: center.y - hubRadius, width: hubRadius * 2,
            height: hubRadius * 2))

    guard let image = context.makeImage() else {
        fatalError("cannot make the mark image")
    }
    return image
}

func writePNG(_ image: CGImage, to url: URL) {
    guard
        let destination = CGImageDestinationCreateWithURL(
            url as CFURL, "public.png" as CFString, 1, nil)
    else {
        fatalError("cannot write \(url.path)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        fatalError("cannot finish \(url.path)")
    }
}

// MARK: - Icon Composer document

let iconJSON = """
    {
      "fill-specializations" : [
        {
          "value" : {
            "linear-gradient" : [
              "\(lightTop)",
              "\(lightBottom)"
            ]
          }
        },
        {
          "appearance" : "dark",
          "value" : {
            "linear-gradient" : [
              "\(darkTop)",
              "\(darkBottom)"
            ]
          }
        }
      ],
      "groups" : [
        {
          "layers" : [
            {
              "fill-specializations" : [
                {
                  "appearance" : "dark",
                  "value" : {
                    "solid" : "\(darkMark)"
                  }
                }
              ],
              "glass" : false,
              "image-name" : "mark.png",
              "name" : "mark"
            }
          ],
          "shadow" : {
            "kind" : "none",
            "opacity" : 0
          },
          "specular" : false,
          "translucency" : {
            "enabled" : false,
            "value" : 0
          }
        }
      ],
      "supported-platforms" : {
        "squares" : [
          "macOS"
        ]
      }
    }

    """

// MARK: - Main

let fileManager = FileManager.default
let root = URL(fileURLWithPath: fileManager.currentDirectoryPath)
guard fileManager.fileExists(atPath: root.appendingPathComponent("timezone.xcodeproj").path)
else {
    fatalError("run this script from the repository root")
}
let document = root.appendingPathComponent("timezone/AppIcon.icon")
let assets = document.appendingPathComponent("Assets")
try fileManager.createDirectory(at: assets, withIntermediateDirectories: true)
try Data(iconJSON.utf8).write(to: document.appendingPathComponent("icon.json"))
writePNG(drawMark(), to: assets.appendingPathComponent("mark.png"))
print("wrote \(document.path)")

let arguments = CommandLine.arguments
if let flag = arguments.firstIndex(of: "--preview"), flag + 1 < arguments.count {
    let previewFolder = URL(fileURLWithPath: arguments[flag + 1])
    try fileManager.createDirectory(at: previewFolder, withIntermediateDirectories: true)
    let ictool =
        "/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
    for (rendition, label) in [("Default", "light"), ("Dark", "dark")] {
        for pixels in [1024, 128, 32, 16] {
            let output = previewFolder.appendingPathComponent("app-icon-\(label)-\(pixels).png")
            let process = Process()
            process.executableURL = URL(fileURLWithPath: ictool)
            process.arguments = [
                document.path, "--export-image", "--output-file", output.path, "--platform",
                "macOS",
                "--rendition", rendition, "--width", "\(pixels)", "--height", "\(pixels)",
                "--scale", "1",
            ]
            process.standardOutput = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                fatalError("ictool failed for \(output.lastPathComponent)")
            }
        }
    }
    print("wrote previews to \(previewFolder.path)")
}
