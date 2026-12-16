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
/// Android adaptive icon foreground layers: the mark on a transparent 108dp
/// square, white for production and ink for dev builds' light tile.
private let foregroundURL = root.appendingPathComponent("assets/branding/catch_icon_foreground.png")
private let foregroundDevURL = root.appendingPathComponent("assets/branding/catch_icon_foreground_dev.png")
private let hostForegroundURL = root.appendingPathComponent("assets/branding/catch_hosts_icon_foreground.png")
private let hostForegroundDevURL = root.appendingPathComponent("assets/branding/catch_hosts_icon_foreground_dev.png")
private let wordmarkMarkLightURL = root.appendingPathComponent("assets/branding/catch_wordmark_mark_light.png")
private let wordmarkMarkDarkURL = root.appendingPathComponent("assets/branding/catch_wordmark_mark_dark.png")
private let maskableIconURL = root.appendingPathComponent("assets/branding/catch_icon_maskable.png")
private let hostMaskableIconURL = root.appendingPathComponent("assets/branding/catch_hosts_icon_maskable.png")
/// The wordmark's outlines, drawn once from Archivo by build_wordmark.py.
private let wordmarkURL = root.appendingPathComponent("tool/branding/wordmark.generated.json")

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
/// The brand name the Consumer launch and splash marks type; packages/brand/brand.json `name`.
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
/// The widest a mark may run across its canvas, so longer names step down in size.
private let maxMarkWidthRatio: CGFloat = 0.74
private let hostLogoSize = NSSize(width: 1400, height: 360)
private let ink = NSColor(hex: 0x141114)
private let nightInk = NSColor(hex: 0xF6EFE6)
private let white = NSColor(hex: 0xFFFFFF)
private let coral = NSColor(hex: 0xF07A55)
/// Coral text on a light ground: the light theme's deep coral, legible on white.
private let deepCoral = NSColor(hex: 0xB5451F)
private let squareInk = NSColor(hex: 0xF4F0E8)
private let roundInk = NSColor(hex: 0x16140F)
private let blank = NSColor(hex: 0xD85A3C)
private let archivoWidth: CGFloat = 78
private let archivoWeight: CGFloat = 600
private let archivoWidthAxis = NSNumber(value: openTypeTag("wdth"))
private let archivoWeightAxis = NSNumber(value: openTypeTag("wght"))

/// The app icon: out over more, scaled up from `left` until more runs to
/// `right` across a 1000-unit tile, so more than half of its e runs off.
private let iconStack = StackLayout(left: 92, right: 1120)
/// Android: the same stack, smaller and further in, so its letters sit inside
/// the 66dp safe zone every launcher shape keeps; the e still runs off.
private let adaptiveStack = StackLayout(left: 160, right: 1080)

registerArchivoFont()
private let wordmark = WordmarkOutlines.load(from: wordmarkURL)

let square = renderIcon(stack: iconStack, productLine: nil)
writePNG(square, to: squareIconURL)
writePNG(square, to: squarePreviewURL)
writePNG(renderRoundIcon(), to: roundIconURL)
writePNG(renderIcon(stack: iconStack, productLine: coral), to: hostIconURL)
// Web app manifests' maskable icons: the Android stack, inside the safe zone.
writePNG(renderIcon(stack: adaptiveStack, productLine: nil), to: maskableIconURL)
writePNG(renderIcon(stack: adaptiveStack, productLine: coral), to: hostMaskableIconURL)

writePNG(renderForeground(ink: white, productLine: nil), to: foregroundURL)
writePNG(renderForeground(ink: ink, productLine: nil), to: foregroundDevURL)
writePNG(renderForeground(ink: white, productLine: coral), to: hostForegroundURL)
writePNG(renderForeground(ink: ink, productLine: deepCoral), to: hostForegroundDevURL)

writePNG(renderHostLockup(width: iconSize, height: iconSize, fill: maxMarkWidthRatio, ink: ink, productLine: deepCoral), to: hostSplashMarkLightURL)
writePNG(renderHostLockup(width: iconSize, height: iconSize, fill: maxMarkWidthRatio, ink: nightInk, productLine: coral), to: hostSplashMarkDarkURL)
writePNG(renderHostLockup(width: Int(hostLogoSize.width), height: Int(hostLogoSize.height), fill: 0.92, ink: nightInk, productLine: coral), to: hostLogoURL)
// The wordmark alone, for link-preview cards and other artwork that places
// the brand on its own ground.
writePNG(renderHostLockup(width: iconSize, height: iconSize, fill: maxMarkWidthRatio, ink: ink, productLine: nil), to: wordmarkMarkLightURL)
writePNG(renderHostLockup(width: iconSize, height: iconSize, fill: maxMarkWidthRatio, ink: nightInk, productLine: nil), to: wordmarkMarkDarkURL)

// The Consumer launch and splash marks still type `Outmore_`: the Welcome reel
// rolls on from them, and it moves to the new wordmark in its own change.
writePNG(renderSplashMark(ink: roundInk, size: iconSize), to: splashMarkLightURL)
writePNG(renderSplashMark(ink: squareInk, size: iconSize), to: splashMarkDarkURL)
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

print("Generated the \(brandName) launcher icons, adaptive icon layers, and host marks.")

/// The wordmark's outlines in font units (1000 to the em), y down, each with
/// its baseline at y 0 and its ink starting at x 0.
private struct WordmarkOutlines {
  struct Outline {
    let width: CGFloat
    let top: CGFloat
    let path: CGPath
  }

  let wordmark: Outline
  let stackTop: Outline
  let stackBottom: Outline
  let productLine: Outline
  let wordGap: CGFloat

  static func load(from url: URL) -> WordmarkOutlines {
    guard
      let data = try? Data(contentsOf: url),
      let record = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let outlines = record["outlines"] as? [String: [String: Any]],
      let wordGap = record["wordGap"] as? Double
    else {
      fatalError("Unable to read the wordmark outlines from \(url.path); run build_wordmark.py.")
    }
    func outline(_ key: String) -> Outline {
      guard
        let entry = outlines[key],
        let width = entry["width"] as? Double,
        let top = entry["top"] as? Double,
        let path = entry["path"] as? String
      else {
        fatalError("The wordmark record has no \(key) outline.")
      }
      return Outline(width: CGFloat(width), top: CGFloat(top), path: parsePath(path))
    }
    return WordmarkOutlines(
      wordmark: outline("wordmark"),
      stackTop: outline("stackTop"),
      stackBottom: outline("stackBottom"),
      productLine: outline("productLine"),
      wordGap: CGFloat(wordGap)
    )
  }
}

/// Where the stacked mark sits in a 1000-unit tile: its letters start at
/// `left`, and its wider line runs to `right`.
private struct StackLayout {
  let left: CGFloat
  let right: CGFloat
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

/// The launcher icon: the stack on the ink tile, with `productLine` set
/// under it in that colour for the Host app.
private func renderIcon(stack: StackLayout, productLine: NSColor?) -> NSBitmapImageRep {
  let (bitmap, cg) = makeCanvas(width: iconSize, height: iconSize)
  defer { NSGraphicsContext.restoreGraphicsState() }
  cg.setFillColor(ink.cgColor)
  cg.fill(CGRect(x: 0, y: 0, width: iconSize, height: iconSize))
  drawStack(cg, stack: stack, tile: CGRect(x: 0, y: 0, width: iconSize, height: iconSize), ink: white, productLine: productLine)
  return bitmap
}

/// The legacy round launcher icon: the Android stack in an ink circle.
private func renderRoundIcon() -> NSBitmapImageRep {
  let (bitmap, cg) = makeCanvas(width: iconSize, height: iconSize)
  defer { NSGraphicsContext.restoreGraphicsState() }
  let tile = CGRect(x: 0, y: 0, width: iconSize, height: iconSize)
  cg.addEllipse(in: tile)
  cg.clip()
  cg.setFillColor(ink.cgColor)
  cg.fill(tile)
  drawStack(cg, stack: adaptiveStack, tile: tile, ink: white, productLine: nil)
  return bitmap
}

/// An adaptive icon foreground: a 108dp square whose middle 72dp is the
/// icon a launcher shows. The e runs on past that, so no shape cuts it short.
private func renderForeground(ink: NSColor, productLine: NSColor?) -> NSBitmapImageRep {
  let (bitmap, cg) = makeCanvas(width: iconSize, height: iconSize)
  defer { NSGraphicsContext.restoreGraphicsState() }
  let visible = CGFloat(iconSize) * 72 / 108
  let inset = (CGFloat(iconSize) - visible) / 2
  drawStack(cg, stack: adaptiveStack, tile: CGRect(x: inset, y: inset, width: visible, height: visible), ink: ink, productLine: productLine)
  return bitmap
}

/// The Host lockup on one line, the wordmark then the product line, filling
/// `fill` of the canvas's width and centred on its ink, on a clear canvas.
private func renderHostLockup(width: Int, height: Int, fill: CGFloat, ink: NSColor, productLine: NSColor?) -> NSBitmapImageRep {
  let (bitmap, cg) = makeCanvas(width: width, height: height)
  defer { NSGraphicsContext.restoreGraphicsState() }
  let mark = wordmark.wordmark
  let product = wordmark.productLine
  let lineWidth = mark.width + (productLine == nil ? 0 : wordmark.wordGap + product.width)
  let scale = CGFloat(width) * fill / lineWidth
  let left = (CGFloat(width) - lineWidth * scale) / 2
  let inkTop = productLine == nil ? mark.top : min(mark.top, product.top)
  let baseline = CGFloat(height) / 2 - inkTop * scale / 2
  fillOutline(cg, mark, x: left, baseline: baseline, scale: scale, color: ink)
  if let productLine {
    fillOutline(cg, product, x: left + (mark.width + wordmark.wordGap) * scale, baseline: baseline, scale: scale, color: productLine)
  }
  return bitmap
}

/// Out over more in `tile`, at the sketches' proportions: the second line one
/// 690-unit lead under the first, the block centred on a 640-unit cap, and a
/// product line at 60% size 500 units under more.
private func drawStack(_ cg: CGContext, stack: StackLayout, tile: CGRect, ink: NSColor, productLine: NSColor?) {
  let top = wordmark.stackTop
  let bottom = wordmark.stackBottom
  let lead: CGFloat = 690
  let cap: CGFloat = 640
  let productGap: CGFloat = 500
  let scale = (stack.right - stack.left) / max(top.width, bottom.width)
  let total = cap + lead + (productLine == nil ? 0 : productGap)
  let firstBaseline = (1000 - total * scale) / 2 + cap * scale
  let unit = tile.width / 1000
  let x = tile.minX + stack.left * unit
  let baseline = tile.minY + firstBaseline * unit
  fillOutline(cg, top, x: x, baseline: baseline, scale: scale * unit, color: ink)
  fillOutline(cg, bottom, x: x, baseline: baseline + lead * scale * unit, scale: scale * unit, color: ink)
  if let productLine {
    fillOutline(
      cg,
      wordmark.productLine,
      x: x,
      baseline: baseline + (lead + productGap) * scale * unit,
      scale: scale * 0.6 * unit,
      color: productLine
    )
  }
}

private func fillOutline(_ cg: CGContext, _ outline: WordmarkOutlines.Outline, x: CGFloat, baseline: CGFloat, scale: CGFloat, color: NSColor) {
  cg.saveGState()
  cg.translateBy(x: x, y: baseline)
  cg.scaleBy(x: scale, y: scale)
  cg.addPath(outline.path)
  cg.setFillColor(color.cgColor)
  cg.fillPath(using: .winding)
  cg.restoreGState()
}

/// Parses an SVG path of absolute M, L, Q, C and Z commands.
private func parsePath(_ source: String) -> CGPath {
  let path = CGMutablePath()
  let scanner = Scanner(string: source)
  scanner.charactersToBeSkipped = CharacterSet(charactersIn: " ,")
  func number() -> CGFloat {
    guard let value = scanner.scanDouble() else { fatalError("Malformed wordmark path.") }
    return CGFloat(value)
  }
  func point() -> CGPoint { CGPoint(x: number(), y: number()) }
  while !scanner.isAtEnd {
    guard let command = scanner.scanCharacter() else { break }
    switch command {
    case "M": path.move(to: point())
    case "L": path.addLine(to: point())
    case "Q":
      let control = point()
      path.addQuadCurve(to: point(), control: control)
    case "C":
      let first = point()
      let second = point()
      path.addCurve(to: point(), control1: first, control2: second)
    case "Z": path.closeSubpath()
    default: fatalError("Unexpected wordmark path command \(command).")
    }
  }
  return path
}

/// A clear bitmap and its context, flipped so y runs down like the outlines.
/// The caller restores the graphics state when done.
private func makeCanvas(width: Int, height: Int) -> (NSBitmapImageRep, CGContext) {
  let bitmap = makeBitmap(width: width, height: height)
  let context = NSGraphicsContext(bitmapImageRep: bitmap)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  let cg = context.cgContext
  cg.clear(CGRect(x: 0, y: 0, width: width, height: height))
  cg.translateBy(x: 0, y: CGFloat(height))
  cg.scaleBy(x: 1, y: -1)
  return (bitmap, cg)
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

/// The Consumer splash marks' `Outmore_`, typed in Archivo.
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
