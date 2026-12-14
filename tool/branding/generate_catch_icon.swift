#!/usr/bin/env swift

import AppKit
import CoreText
import Foundation

private let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let fontURL = root.appendingPathComponent("assets/fonts/Archivo-Roman-VF.woff2")
private let squareIconURL = root.appendingPathComponent("assets/branding/catch_icon.png")
private let squarePreviewURL = root.appendingPathComponent("assets/branding/catch_icon_square.png")
private let roundIconURL = root.appendingPathComponent("assets/branding/catch_icon_round.png")
private let splashMarkLightURL = root.appendingPathComponent("assets/branding/catch_splash_mark_light.png")
private let splashMarkDarkURL = root.appendingPathComponent("assets/branding/catch_splash_mark_dark.png")
private let launchMarkLightURL = root.appendingPathComponent("assets/branding/catch_launch_mark_light.png")
private let launchMarkDarkURL = root.appendingPathComponent("assets/branding/catch_launch_mark_dark.png")
private let launchMarkCursorOffLightURL = root.appendingPathComponent("assets/branding/catch_launch_mark_cursor_off_light.png")
private let launchMarkCursorOffDarkURL = root.appendingPathComponent("assets/branding/catch_launch_mark_cursor_off_dark.png")
private let hostSplashMarkLightURL = root.appendingPathComponent("assets/branding/catch_host_splash_mark_light.png")
private let hostSplashMarkDarkURL = root.appendingPathComponent("assets/branding/catch_host_splash_mark_dark.png")
private let hostLogoURL = root.appendingPathComponent("assets/branding/catch_hosts_logo.png")
private let hostIconURL = root.appendingPathComponent("assets/branding/catch_hosts_icon.png")

private let iconSize = 1024
/// The Consumer launch mark is a 288pt square at 4x: Android 12's splash icon
/// size, which Android before 12, iOS and Flutter's first frame all match. The
/// mark fits Android 12's 192pt icon circle and is set exactly as the Welcome
/// reel sets its line (`CatchWelcomeTokens`), centred, with its baseline
/// `splashMarkBaselineBelowCenter` below the square's centre.
private let splashMarkScale: CGFloat = 4
private let splashMarkSize = Int(288 * splashMarkScale)
private let splashMarkFontSize: CGFloat = 46 * splashMarkScale
private let splashMarkTracking: CGFloat = -0.03
private let splashMarkWeight: CGFloat = 760
private let splashMarkBaselineBelowCenter: CGFloat = 16 * splashMarkScale
/// The brand name every mark draws; packages/brand/brand.json `name`.
private let brandName: String = {
  // Read from the brand record, so a rename needs only that and a rerun.
  let recordURL = root.appendingPathComponent("packages/brand/brand.json")
  guard
    let data = try? Data(contentsOf: recordURL),
    let record = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    let name = record["name"] as? String,
    !name.isEmpty
  else {
    fatalError("Unable to read the brand name from \(recordURL.path)")
  }
  return name
}()
/// The host sub-brand drawn beside or under the brand name.
private let hostSubBrand = "Host"
/// The widest a mark may run across its canvas, so longer names step down in size.
private let maxMarkWidthRatio: CGFloat = 0.74
private let hostLogoSize = NSSize(width: 1400, height: 360)
private let squareBackground = NSColor(hex: 0x16140F)
private let squareInk = NSColor(hex: 0xF4F0E8)
private let roundBackground = NSColor(hex: 0xF4F4F1)
private let roundInk = NSColor(hex: 0x16140F)
private let roundLine = NSColor(hex: 0xD6D1C7).withAlphaComponent(0.55)
private let blank = NSColor(hex: 0xD85A3C)
private let hostLightSubInk = NSColor(hex: 0x544F47)
private let hostSubInk = NSColor(hex: 0xBAB2A7)
private let archivoWidth: CGFloat = 78
private let archivoWeight: CGFloat = 600
private let archivoWidthAxis = NSNumber(value: openTypeTag("wdth"))
private let archivoWeightAxis = NSNumber(value: openTypeTag("wght"))

registerArchivoFont()

let square = renderIcon(mask: .square, size: iconSize)
writePNG(square, to: squareIconURL)
writePNG(square, to: squarePreviewURL)

let round = renderIcon(mask: .round, size: iconSize)
writePNG(round, to: roundIconURL)

let splashMarkLight = renderSplashMark(ink: roundInk, size: iconSize)
writePNG(splashMarkLight, to: splashMarkLightURL)

let splashMarkDark = renderSplashMark(ink: squareInk, size: iconSize)
writePNG(splashMarkDark, to: splashMarkDarkURL)

writePNG(renderLaunchMark(ink: NSColor(hex: 0x141114), cursor: true), to: launchMarkLightURL)
writePNG(renderLaunchMark(ink: NSColor(hex: 0xF6EFE6), cursor: true), to: launchMarkDarkURL)
// The Welcome reel blinks the `_` cursor once by swapping to these.
writePNG(renderLaunchMark(ink: NSColor(hex: 0x141114), cursor: false), to: launchMarkCursorOffLightURL)
writePNG(renderLaunchMark(ink: NSColor(hex: 0xF6EFE6), cursor: false), to: launchMarkCursorOffDarkURL)
// Widgetbook previews the reel from its own asset bundle.
for url in [launchMarkLightURL, launchMarkDarkURL, launchMarkCursorOffLightURL, launchMarkCursorOffDarkURL] {
  let copy = root.appendingPathComponent("widgetbook/assets/branding").appendingPathComponent(url.lastPathComponent)
  try? FileManager.default.removeItem(at: copy)
  try! FileManager.default.copyItem(at: url, to: copy)
}

let hostSplashMarkLight = renderHostSplashMark(
  catchInk: roundInk,
  hostInk: hostLightSubInk,
  size: iconSize
)
writePNG(hostSplashMarkLight, to: hostSplashMarkLightURL)

let hostSplashMarkDark = renderHostSplashMark(
  catchInk: squareInk,
  hostInk: hostSubInk,
  size: iconSize
)
writePNG(hostSplashMarkDark, to: hostSplashMarkDarkURL)

let hostLogo = renderHostLogo(size: hostLogoSize)
writePNG(hostLogo, to: hostLogoURL)

let hostIcon = renderHostIcon(size: iconSize)
writePNG(hostIcon, to: hostIconURL)

print("Generated \(brandName) launcher icons, transparent splash marks, and host marks.")

private enum IconMask {
  case square
  case round
}

private func registerArchivoFont() {
  var error: Unmanaged<CFError>?
  guard CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, &error) else {
    if let error {
      fatalError("Unable to register Archivo font: \(error.takeRetainedValue())")
    }
    fatalError("Unable to register Archivo font at \(fontURL.path)")
  }
}

private func renderIcon(mask: IconMask, size: Int) -> NSBitmapImageRep {
  let bitmap = makeBitmap(size: size)
  let context = NSGraphicsContext(bitmapImageRep: bitmap)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer {
    NSGraphicsContext.restoreGraphicsState()
  }

  NSColor.clear.setFill()
  NSRect(x: 0, y: 0, width: size, height: size).fill()

  switch mask {
  case .square:
    squareBackground.setFill()
    NSRect(x: 0, y: 0, width: size, height: size).fill()
    drawWordmark(ink: squareInk, size: size)
  case .round:
    let inset = CGFloat(size) * 0.018
    let rect = NSRect(
      x: inset,
      y: inset,
      width: CGFloat(size) - (inset * 2),
      height: CGFloat(size) - (inset * 2)
    )
    roundBackground.setFill()
    NSBezierPath(ovalIn: rect).fill()
    roundLine.setStroke()
    let stroke = CGFloat(size) * 0.012
    let ring = NSBezierPath(ovalIn: rect.insetBy(dx: stroke / 2, dy: stroke / 2))
    ring.lineWidth = stroke
    ring.stroke()
    drawWordmark(ink: roundInk, size: size)
  }

  return bitmap
}

private func renderSplashMark(ink: NSColor, size: Int) -> NSBitmapImageRep {
  let bitmap = makeBitmap(size: size)
  let context = NSGraphicsContext(bitmapImageRep: bitmap)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer {
    NSGraphicsContext.restoreGraphicsState()
  }

  NSColor.clear.setFill()
  NSRect(x: 0, y: 0, width: size, height: size).fill()
  drawWordmark(ink: ink, size: size)

  return bitmap
}

/// The Consumer native splash and the Welcome reel's first row.
private func renderLaunchMark(ink: NSColor, cursor: Bool) -> NSBitmapImageRep {
  let size = splashMarkSize
  let bitmap = makeBitmap(size: size)
  let context = NSGraphicsContext(bitmapImageRep: bitmap)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer {
    NSGraphicsContext.restoreGraphicsState()
  }

  NSColor.clear.setFill()
  NSRect(x: 0, y: 0, width: size, height: size).fill()

  let font = consumerWordmarkFont(size: splashMarkFontSize, weight: splashMarkWeight)
  let text = NSMutableAttributedString(
    string: brandName + "_",
    attributes: [
      .font: font,
      .foregroundColor: ink,
      .kern: splashMarkTracking * splashMarkFontSize,
    ]
  )
  text.addAttribute(
    .foregroundColor,
    value: cursor ? blank : NSColor.clear,
    range: NSRange(location: text.length - 1, length: 1)
  )
  let line = CTLineCreateWithAttributedString(text)
  let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
  let canvas = CGFloat(size)
  // AppKit's origin is bottom-left, so the baseline sits below the centre by
  // subtracting from the vertical midpoint.
  let cg = context.cgContext
  cg.textPosition = CGPoint(
    x: (canvas - width) / 2,
    y: canvas / 2 - splashMarkBaselineBelowCenter
  )
  CTLineDraw(line, cg)

  return bitmap
}

private func renderHostSplashMark(
  catchInk: NSColor,
  hostInk: NSColor,
  size: Int
) -> NSBitmapImageRep {
  let bitmap = makeBitmap(size: size)
  let context = NSGraphicsContext(bitmapImageRep: bitmap)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer {
    NSGraphicsContext.restoreGraphicsState()
  }

  NSColor.clear.setFill()
  NSRect(x: 0, y: 0, width: size, height: size).fill()

  let canvas = CGFloat(size)
  let gapRatio: CGFloat = 0.035
  let font = fittedFont(
    base: canvas * 0.175,
    maxWidth: canvas * maxMarkWidthRatio,
    width: { lineWidth(font: $0) + canvas * gapRatio }
  )
  let catchText = NSAttributedString(
    string: brandName,
    attributes: hostTextAttributes(font: font, color: catchInk)
  )
  let hostText = NSAttributedString(
    string: hostSubBrand,
    attributes: hostTextAttributes(font: font, color: hostInk)
  )
  let catchSize = catchText.size()
  let hostSize = hostText.size()
  let gap = canvas * gapRatio
  let totalWidth = catchSize.width + gap + hostSize.width
  let x = (canvas - totalWidth) / 2
  let y = (canvas - max(catchSize.height, hostSize.height)) / 2

  catchText.draw(at: NSPoint(x: x, y: y))
  hostText.draw(at: NSPoint(x: x + catchSize.width + gap, y: y))

  return bitmap
}

private func drawWordmark(ink: NSColor, size: Int) {
  let canvas = CGFloat(size)
  let font = fittedFont(
    base: canvas * 0.258,
    maxWidth: canvas * maxMarkWidthRatio,
    width: { NSAttributedString(string: brandName + "_", attributes: [.font: $0, .kern: 0]).size().width }
  )
  let attributes: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: ink,
    .kern: 0,
  ]
  let text = NSMutableAttributedString(string: brandName + "_", attributes: attributes)
  text.addAttribute(
    .foregroundColor,
    value: blank,
    range: NSRange(location: text.length - 1, length: 1)
  )
  let textSize = text.size()
  let x = (canvas - textSize.width) / 2
  let y = (canvas - textSize.height) / 2
  text.draw(at: NSPoint(x: x, y: y))
}

private func consumerWordmarkFont(size: CGFloat, weight: CGFloat = archivoWeight) -> NSFont {
  guard let baseFont = NSFont(name: "ArchivoRoman-Regular", size: size) else {
    fatalError("Unable to resolve registered Archivo variable font.")
  }
  let variations: [NSNumber: NSNumber] = [
    archivoWidthAxis: NSNumber(value: Double(archivoWidth)),
    archivoWeightAxis: NSNumber(value: Double(weight)),
  ]
  let descriptor = baseFont.fontDescriptor.addingAttributes(
    [.variation: variations]
  )
  guard let font = NSFont(descriptor: descriptor, size: size) else {
    fatalError("Unable to apply Archivo variable-font axes.")
  }
  guard
    let applied = font.fontDescriptor.object(forKey: .variation) as? [NSNumber: NSNumber],
    applied[archivoWidthAxis]?.doubleValue == Double(archivoWidth),
    applied[archivoWeightAxis]?.doubleValue == Double(weight)
  else {
    fatalError("Consumer wordmark must resolve at Archivo wght \(weight) / wdth 78.")
  }
  return font
}

private func renderHostLogo(size: NSSize) -> NSBitmapImageRep {
  let bitmap = makeBitmap(width: Int(size.width), height: Int(size.height))
  let context = NSGraphicsContext(bitmapImageRep: bitmap)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer {
    NSGraphicsContext.restoreGraphicsState()
  }

  NSColor.clear.setFill()
  NSRect(origin: .zero, size: size).fill()

  let font = fittedFont(
    base: size.height * 0.70,
    maxWidth: size.width * 0.92,
    width: { lineWidth(font: $0) + size.width * 0.035 }
  )
  let catchText = NSAttributedString(
    string: brandName,
    attributes: hostTextAttributes(font: font, color: squareInk)
  )
  let hostText = NSAttributedString(
    string: hostSubBrand,
    attributes: hostTextAttributes(font: font, color: hostSubInk)
  )
  let catchSize = catchText.size()
  let hostSize = hostText.size()
  let gap = size.width * 0.035
  let totalWidth = catchSize.width + gap + hostSize.width
  let x = (size.width - totalWidth) / 2
  let y = (size.height - max(catchSize.height, hostSize.height)) / 2

  catchText.draw(at: NSPoint(x: x, y: y))
  hostText.draw(at: NSPoint(x: x + catchSize.width + gap, y: y))

  return bitmap
}

private func renderHostIcon(size: Int) -> NSBitmapImageRep {
  let bitmap = makeBitmap(size: size)
  let context = NSGraphicsContext(bitmapImageRep: bitmap)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer {
    NSGraphicsContext.restoreGraphicsState()
  }

  let canvas = CGFloat(size)
  squareBackground.setFill()
  NSRect(x: 0, y: 0, width: size, height: size).fill()

  let font = fittedFont(
    base: canvas * 0.29,
    maxWidth: canvas * maxMarkWidthRatio,
    width: { NSAttributedString(string: brandName, attributes: [.font: $0, .kern: 0]).size().width }
  )
  let catchText = NSAttributedString(
    string: brandName,
    attributes: hostTextAttributes(font: font, color: squareInk)
  )
  let hostText = NSAttributedString(
    string: hostSubBrand,
    attributes: hostTextAttributes(font: font, color: hostSubInk)
  )
  let catchSize = catchText.size()
  let hostSize = hostText.size()
  let overlap = canvas * 0.034
  let totalHeight = catchSize.height + hostSize.height - overlap
  let startY = (canvas - totalHeight) / 2

  catchText.draw(at: NSPoint(x: (canvas - catchSize.width) / 2, y: startY + hostSize.height - overlap))
  hostText.draw(at: NSPoint(x: (canvas - hostSize.width) / 2, y: startY))

  return bitmap
}

private func hostFont(size: CGFloat) -> NSFont {
  consumerWordmarkFont(size: size)
}

/// The design size, stepped down so the measured width fits; widths scale
/// linearly with size at zero tracking, so one measurement is exact.
private func fittedFont(base: CGFloat, maxWidth: CGFloat, width: (NSFont) -> CGFloat) -> NSFont {
  let font = hostFont(size: base)
  let measured = width(font)
  return measured <= maxWidth ? font : hostFont(size: base * maxWidth / measured)
}

/// The width of the brand name and host sub-brand on one line, without the gap.
private func lineWidth(font: NSFont) -> CGFloat {
  NSAttributedString(string: brandName, attributes: [.font: font, .kern: 0]).size().width
    + NSAttributedString(string: hostSubBrand, attributes: [.font: font, .kern: 0]).size().width
}

private func hostTextAttributes(font: NSFont, color: NSColor) -> [NSAttributedString.Key: Any] {
  [
    .font: font,
    .foregroundColor: color,
    .kern: 0,
  ]
}

private func writePNG(_ image: NSBitmapImageRep, to url: URL) {
  guard let data = image.representation(using: .png, properties: [:]) else {
    fatalError("Unable to encode PNG for \(url.path)")
  }
  try! FileManager.default.createDirectory(
    at: url.deletingLastPathComponent(),
    withIntermediateDirectories: true
  )
  try! data.write(to: url, options: [.atomic])
}

private func makeBitmap(size: Int) -> NSBitmapImageRep {
  makeBitmap(width: size, height: size)
}

private func makeBitmap(width: Int, height: Int) -> NSBitmapImageRep {
  let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: width,
    pixelsHigh: height,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
  )!
  bitmap.size = NSSize(width: width, height: height)
  return bitmap
}

private extension NSColor {
  convenience init(hex: Int) {
    self.init(
      calibratedRed: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255,
      alpha: 1
    )
  }
}

private func openTypeTag(_ value: String) -> UInt32 {
  precondition(value.utf8.count == 4, "OpenType tags must contain four bytes.")
  return value.utf8.reduce(0) { partial, byte in
    (partial << 8) | UInt32(byte)
  }
}
