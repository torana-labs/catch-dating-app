import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as image;

const _tokenPath = 'design/tokens/catch.tokens.json';
const _baseIconPath = 'assets/branding/catch_icon.png';
const _roundIconPath = 'assets/branding/catch_icon_round.png';
const _hostIconPath = 'assets/branding/catch_hosts_icon.png';
const _hostSplashLightPath = 'assets/branding/catch_host_splash_mark_light.png';
const _hostSplashDarkPath = 'assets/branding/catch_host_splash_mark_dark.png';
const _brandRecordPath = 'packages/brand/brand.json';
// Android adaptive icon foregrounds (generate_catch_icon.swift): the mark on
// a clear 108dp square, white for production and ink for dev builds.
const _foregroundPath = 'assets/branding/catch_icon_foreground.png';
const _foregroundDevPath = 'assets/branding/catch_icon_foreground_dev.png';
const _hostForegroundPath = 'assets/branding/catch_hosts_icon_foreground.png';
const _hostForegroundDevPath =
    'assets/branding/catch_hosts_icon_foreground_dev.png';
const _generatedIconDir = 'assets/branding/generated';
const _consumerProjectRoot = 'apps/consumer';
const _hostProjectRoot = 'apps/host';
// The consumer's flutter_native_splash config, whose colors follow the tokens.
// flutter_native_splash reads it before pubspec.yaml.
const _consumerSplashPubspecPath =
    '$_consumerProjectRoot/flutter_native_splash.yaml';
const _consumerLaunchScreenPath =
    'apps/consumer/ios/Runner/Base.lproj/LaunchScreen.storyboard';
const _hostLaunchScreenPath =
    'apps/host/ios/Runner/Base.lproj/LaunchScreen.storyboard';

// Host launch geometry mirrors CatchStartupTokens.hostStartupLogo* and the shared
// maxContentWidth. A clamped reading lane preserves the same transparent mark
// canvas and safe-area anchor across native launch, Flutter startup and auth.
// The insets are negative: the square's transparent margin runs past the safe
// area so its glyphs land in the 56pt brand band, on the 20pt page gutter.
const _hostLaunchImageExtent = 224;
const _hostLaunchImageTopInset = -84;
const _hostLaunchImageLeadingInset = -9;
const _hostLaunchReadingLaneWidth = 600;
const _hostLaunchImageCenterOffset =
    _hostLaunchImageLeadingInset +
    _hostLaunchImageExtent / 2 -
    _hostLaunchReadingLaneWidth / 2;

// Consumer LaunchImage is the 288pt transparent square of out over more that
// generate_catch_icon.swift draws: Android 12's splash icon size. Every
// platform centres it on the screen at that size, and the launch reel's first
// frame draws the same stack at the same place (CatchBrandReelLayout).
const _consumerLaunchImageExtent = 288;

// The Consumer splash is night in both themes, as the launch reel is: the
// dark theme's ground.
const _consumerSplashColorToken = 'ground';
const _consumerSplashMode = 'dark';

const _androidIconSizes = <String, int>{
  'mipmap-mdpi': 48,
  'mipmap-hdpi': 72,
  'mipmap-xhdpi': 96,
  'mipmap-xxhdpi': 144,
  'mipmap-xxxhdpi': 192,
};

// An adaptive icon layer is 108dp square; a launcher shows its middle 72dp.
const _androidForegroundSizes = <String, int>{
  'mipmap-mdpi': 108,
  'mipmap-hdpi': 162,
  'mipmap-xhdpi': 216,
  'mipmap-xxhdpi': 324,
  'mipmap-xxxhdpi': 432,
};

const _androidSplashSizes = <String, int>{
  'drawable-mdpi': 256,
  'drawable-hdpi': 384,
  'drawable-xhdpi': 512,
  'drawable-xxhdpi': 768,
  'drawable-xxxhdpi': 1024,
};

const _iosSplashSizes = <String, int>{'': 256, '@2x': 512, '@3x': 768};

// The marketing website reuses the Consumer launcher icon. Browser tabs draw
// it at 16-48px, where the launcher padding leaves the wordmark unreadable, so
// those sizes crop to the mark; home-screen and install icons keep the full
// launcher icon, whose mark already sits inside the maskable safe zone.
const _websitePublicDir = 'website/public';
const _websiteIconDir = 'website/public/assets/icons';
const _websiteManifestPath = 'website/public/assets/site.webmanifest';
const _websiteIconIndexPath = 'website/src/generated/siteIcons.json';
const _websiteFaviconSizes = [16, 32, 48];
const _websiteAppleTouchIconSize = 180;
const _websiteManifestIconSizes = [192, 512];

const _iconVariants = <String, _IconVariant>{
  'dev': _IconVariant(
    generatedName: 'catch_icon_dev.png',
    androidSourceSet: 'consumerDev',
    appleIconSet: 'AppIcon-dev',
    filenamePrefix: 'dev',
    ribbons: [_IconRibbon(label: 'DEV', fillToken: 'tile', labelToken: 'ink')],
  ),
  'host-dev': _IconVariant(
    generatedName: 'catch_icon_host_dev.png',
    androidSourceSet: 'hostDev',
    appleIconSet: 'AppIcon-host-dev',
    filenamePrefix: 'host-dev',
    iconBase: _IconBase.host,
    ribbons: [_IconRibbon(label: 'DEV', fillToken: 'tile', labelToken: 'ink')],
  ),
  'host-prod': _IconVariant(
    generatedName: 'catch_icon_host_prod.png',
    androidSourceSet: 'hostProd',
    appleIconSet: 'AppIcon-host-prod',
    filenamePrefix: 'host-prod',
    iconBase: _IconBase.host,
    ribbons: [],
  ),
};

void main() {
  final tokens = _NativeBrandTokens.load();
  final baseIcon = image.decodePng(File(_baseIconPath).readAsBytesSync());
  if (baseIcon == null) {
    throw StateError('Could not decode $_baseIconPath.');
  }
  final roundIcon = image.decodePng(File(_roundIconPath).readAsBytesSync());
  if (roundIcon == null) {
    throw StateError('Could not decode $_roundIconPath.');
  }
  final hostIcon = image.decodePng(File(_hostIconPath).readAsBytesSync());
  if (hostIcon == null) {
    throw StateError('Could not decode $_hostIconPath.');
  }
  final hostSplashLight = image.decodePng(
    File(_hostSplashLightPath).readAsBytesSync(),
  );
  if (hostSplashLight == null) {
    throw StateError('Could not decode $_hostSplashLightPath.');
  }
  final hostSplashDark = image.decodePng(
    File(_hostSplashDarkPath).readAsBytesSync(),
  );
  if (hostSplashDark == null) {
    throw StateError('Could not decode $_hostSplashDarkPath.');
  }

  final foregrounds = {
    for (final path in [
      _foregroundPath,
      _foregroundDevPath,
      _hostForegroundPath,
      _hostForegroundDevPath,
    ])
      path: _decode(path),
  };

  _syncPubspecTokens(tokens);
  _writeNativeBrandManifest(tokens);
  _writeConsumerProductionAndroidIcons(baseIcon, roundIcon);
  _writeAdaptiveIcon(
    'main',
    foregrounds[_foregroundPath]!,
    tokens.colorHex('ink', 'light'),
    projectRoot: _consumerProjectRoot,
  );
  _writeConsumerProductionIosIconSet(baseIcon);
  _writeConsumerLaunchScreen();
  _writeHostLaunchBackground(tokens);
  _writeHostSplashAssets(hostSplashLight, hostSplashDark);
  _writeHostLaunchScreen();
  _writeWebsiteIcons(baseIcon, tokens);

  for (final entry in _iconVariants.entries) {
    final variant = entry.value;
    final sourceIcon = switch (variant.iconBase) {
      _IconBase.consumer => baseIcon,
      _IconBase.host => hostIcon,
    };
    final icon = _buildVariantIcon(sourceIcon, variant, tokens);
    final generatedSourcePath = '$_generatedIconDir/${variant.generatedName}';
    _writePng(generatedSourcePath, icon);
    // Dev builds turn the adaptive icon over, ink on the light tile, as the
    // corner ribbon would fall outside most launcher shapes.
    final dev = variant.ribbons.isNotEmpty;
    final foreground = switch ((variant.iconBase, dev)) {
      (_IconBase.consumer, false) => _foregroundPath,
      (_IconBase.consumer, true) => _foregroundDevPath,
      (_IconBase.host, false) => _hostForegroundPath,
      (_IconBase.host, true) => _hostForegroundDevPath,
    };
    _writeAdaptiveIcon(
      variant.androidSourceSet,
      foregrounds[foreground]!,
      tokens.colorHex(dev ? 'tile' : 'ink', 'light'),
      projectRoot: variant.iconBase == _IconBase.consumer
          ? _consumerProjectRoot
          : _hostProjectRoot,
    );
    if (variant.iconBase == _IconBase.consumer) {
      _writeAndroidIcons(
        variant.androidSourceSet,
        icon,
        projectRoot: _consumerProjectRoot,
      );
      _writeIosIconSet(variant, icon, projectRoot: _consumerProjectRoot);
      _writeMacosIconSet(variant, icon, projectRoot: _consumerProjectRoot);
    } else {
      _writeAndroidIcons(
        variant.androidSourceSet,
        icon,
        projectRoot: _hostProjectRoot,
      );
      _writeIosIconSet(variant, icon, projectRoot: _hostProjectRoot);
      _writeMacosIconSet(variant, icon, projectRoot: _hostProjectRoot);
    }
  }

  _verifyPubspecTokens(tokens);
  stdout.writeln('Generated native flavor brand assets from $_tokenPath.');
}

image.Image _buildVariantIcon(
  image.Image baseIcon,
  _IconVariant variant,
  _NativeBrandTokens tokens,
) {
  final icon = baseIcon.convert(numChannels: 4);
  for (final ribbon in variant.ribbons) {
    _drawRibbon(icon, ribbon, tokens);
  }
  return icon;
}

void _drawRibbon(
  image.Image icon,
  _IconRibbon ribbon,
  _NativeBrandTokens tokens,
) {
  final ribbonFill = tokens.color(ribbon.fillToken, 'light');
  final ribbonInk = tokens.color(ribbon.labelToken, 'light');
  final shadow = image.ColorRgba8(0, 0, 0, 88);
  final size = math.min(icon.width, icon.height);
  final depth = (size * 0.29).round();
  final band = (size * 0.105).round();
  final shadowOffset = (size * 0.014).round();

  image.fillPolygon(
    icon,
    vertices: _topLeftRibbonVertices(depth + shadowOffset, band),
    color: shadow,
  );
  image.fillPolygon(
    icon,
    vertices: _topLeftRibbonVertices(depth, band),
    color: ribbonFill,
  );

  final labelLayer = image.Image(width: 220, height: 72, numChannels: 4);
  labelLayer.clear(image.ColorRgba8(0, 0, 0, 0));
  image.drawString(
    labelLayer,
    ribbon.label,
    font: image.arial48,
    color: ribbonInk,
  );
  final scaledLabel = image.copyResize(
    labelLayer,
    width: (size * 0.23).round(),
    height: (size * 0.076).round(),
    interpolation: image.Interpolation.cubic,
  );
  final label = image.copyRotate(
    scaledLabel,
    angle: -45,
    interpolation: image.Interpolation.cubic,
  );
  image.compositeImage(
    icon,
    label,
    dstX: (size * 0.075).round(),
    dstY: (size * 0.035).round(),
  );
}

List<image.Point> _topLeftRibbonVertices(int depth, int band) {
  return [
    image.Point(0, depth),
    image.Point(depth),
    image.Point(depth + band),
    image.Point(0, depth + band),
  ];
}

// Every icon is drawn once, large, and shrunk to each launcher size here.
// Shrinking averages every source pixel a target pixel covers: cubic
// sampling reads only a few neighbours, so a five-fold shrink leaves the
// letter edges stair-stepped on the home screen.

void _writeAndroidIcons(
  String sourceSet,
  image.Image source, {
  required String projectRoot,
}) {
  for (final entry in _androidIconSizes.entries) {
    final resized = image.copyResize(
      source,
      width: entry.value,
      height: entry.value,
      interpolation: image.Interpolation.average,
    );
    _writePng(
      _projectPath(
        projectRoot,
        'android/app/src/$sourceSet/res/${entry.key}/ic_launcher.png',
      ),
      resized,
    );
    _writePng(
      _projectPath(
        projectRoot,
        'android/app/src/$sourceSet/res/${entry.key}/ic_launcher_round.png',
      ),
      resized,
    );
  }
}

image.Image _decode(String path) {
  final decoded = image.decodePng(File(path).readAsBytesSync());
  if (decoded == null) throw StateError('Could not decode $path.');
  return decoded;
}

/// The adaptive launcher icon Android 8 and later draw: [foreground] over a
/// [background] colour, in whatever shape the launcher cuts, with the same
/// foreground as the monochrome layer Android 13's themed icons tint.
void _writeAdaptiveIcon(
  String sourceSet,
  image.Image foreground,
  String background, {
  required String projectRoot,
}) {
  final res = _projectPath(projectRoot, 'android/app/src/$sourceSet/res');
  for (final entry in _androidForegroundSizes.entries) {
    _writePng(
      '$res/${entry.key}/ic_launcher_foreground.png',
      image.copyResize(
        foreground,
        width: entry.value,
        height: entry.value,
        interpolation: image.Interpolation.average,
      ),
    );
  }
  const adaptiveIcon = '''<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tool/branding/generate_native_brand_assets.dart. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
''';
  for (final name in ['ic_launcher', 'ic_launcher_round']) {
    final file = File('$res/mipmap-anydpi-v26/$name.xml');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(adaptiveIcon);
  }
  File('$res/values/ic_launcher_background.xml')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('''<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tool/branding/generate_native_brand_assets.dart. -->
<resources>
    <color name="ic_launcher_background">$background</color>
</resources>
''');
}

void _writeIosIconSet(
  _IconVariant variant,
  image.Image source, {
  required String projectRoot,
}) {
  final opaqueSource = source.convert(numChannels: 3);
  final basePath = _projectPath(
    projectRoot,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset',
  );
  final outputPath = _projectPath(
    projectRoot,
    'ios/Runner/Assets.xcassets/${variant.appleIconSet}.appiconset',
  );
  final contents = _readJsonMap('$basePath/Contents.json');
  final images = contents['images'] as List<dynamic>;

  for (final item in images.cast<Map<String, dynamic>>()) {
    final filename = item['filename'] as String?;
    if (filename == null) continue;
    final outputFilename = filename.replaceFirst(
      'Icon-App-',
      'Icon-App-${variant.filenamePrefix}-',
    );
    item['filename'] = outputFilename;
    final pixelSize = _applePixelSize(item);
    _writePng(
      '$outputPath/$outputFilename',
      image.copyResize(
        opaqueSource,
        width: pixelSize,
        height: pixelSize,
        interpolation: image.Interpolation.average,
      ),
    );
  }

  _writeJson('$outputPath/Contents.json', contents);
}

void _writeConsumerProductionAndroidIcons(
  image.Image squareIcon,
  image.Image roundIcon,
) {
  for (final entry in _androidIconSizes.entries) {
    _writePng(
      '$_consumerProjectRoot/android/app/src/main/res/${entry.key}/ic_launcher.png',
      image.copyResize(
        squareIcon,
        width: entry.value,
        height: entry.value,
        interpolation: image.Interpolation.average,
      ),
    );
    _writePng(
      '$_consumerProjectRoot/android/app/src/main/res/${entry.key}/ic_launcher_round.png',
      image.copyResize(
        roundIcon,
        width: entry.value,
        height: entry.value,
        interpolation: image.Interpolation.average,
      ),
    );
  }
}

void _writeConsumerProductionIosIconSet(image.Image source) {
  final opaqueSource = source.convert(numChannels: 3);
  final outputPath =
      '$_consumerProjectRoot/ios/Runner/Assets.xcassets/AppIcon.appiconset';
  final contents = _readJsonMap('$outputPath/Contents.json');
  final images = contents['images'] as List<dynamic>;
  for (final item in images.cast<Map<String, dynamic>>()) {
    final filename = item['filename'] as String?;
    if (filename == null) continue;
    final pixelSize = _applePixelSize(item);
    _writePng(
      '$outputPath/$filename',
      image.copyResize(
        opaqueSource,
        width: pixelSize,
        height: pixelSize,
        interpolation: image.Interpolation.average,
      ),
    );
  }
}

/// The one-pixel backgrounds the Host launch screen stretches behind its mark.
void _writeHostLaunchBackground(_NativeBrandTokens tokens) {
  const directory =
      '$_hostProjectRoot/ios/Runner/Assets.xcassets/LaunchBackground.imageset';
  for (final (filename, mode) in const [
    ('background.png', 'light'),
    ('darkbackground.png', 'dark'),
  ]) {
    _writePng(
      '$directory/$filename',
      image.fill(
        image.Image(width: 1, height: 1),
        color: tokens.color('ground', mode),
      ),
    );
  }
}

void _writeHostSplashAssets(image.Image light, image.Image dark) {
  final iosPath =
      '$_hostProjectRoot/ios/Runner/Assets.xcassets/LaunchImage.imageset';
  for (final entry in _iosSplashSizes.entries) {
    final suffix = entry.key;
    final size = entry.value;
    _writePng(
      '$iosPath/LaunchImage$suffix.png',
      image.copyResize(
        light,
        width: size,
        height: size,
        interpolation: image.Interpolation.average,
      ),
    );
    _writePng(
      '$iosPath/LaunchImageDark$suffix.png',
      image.copyResize(
        dark,
        width: size,
        height: size,
        interpolation: image.Interpolation.average,
      ),
    );
  }

  for (final entry in _androidSplashSizes.entries) {
    final lightPath = '$_hostProjectRoot/android/app/src/main/res/${entry.key}';
    final darkPath =
        '$_hostProjectRoot/android/app/src/main/res/'
        '${entry.key.replaceFirst('drawable-', 'drawable-night-')}';
    final resizedLight = image.copyResize(
      light,
      width: entry.value,
      height: entry.value,
      interpolation: image.Interpolation.average,
    );
    final resizedDark = image.copyResize(
      dark,
      width: entry.value,
      height: entry.value,
      interpolation: image.Interpolation.average,
    );
    for (final filename in const ['splash.png', 'android12splash.png']) {
      _writePng('$lightPath/$filename', resizedLight);
      _writePng('$darkPath/$filename', resizedDark);
    }
  }
}

// Both app projects ship a macOS runner for their native integration
// journeys, so each flavor gets a macOS icon set beside its iOS one.
void _writeMacosIconSet(
  _IconVariant variant,
  image.Image source, {
  required String projectRoot,
}) {
  final basePath = _projectPath(
    projectRoot,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset',
  );
  final outputPath = _macosIconSetPath(variant, projectRoot);
  final contents = _readJsonMap('$basePath/Contents.json');
  final images = contents['images'] as List<dynamic>;

  for (final item in images.cast<Map<String, dynamic>>()) {
    final filename = item['filename'] as String?;
    if (filename == null) continue;
    final outputFilename = filename.replaceFirst(
      'app_icon_',
      'app_icon_${variant.filenamePrefix}_',
    );
    item['filename'] = outputFilename;
    final pixelSize = _applePixelSize(item);
    _writePng(
      '$outputPath/$outputFilename',
      image.copyResize(
        source,
        width: pixelSize,
        height: pixelSize,
        interpolation: image.Interpolation.average,
      ),
    );
  }

  _writeJson('$outputPath/Contents.json', contents);
}

String _macosIconSetPath(_IconVariant variant, String projectRoot) =>
    _projectPath(
      projectRoot,
      'macos/Runner/Assets.xcassets/${variant.appleIconSet}.appiconset',
    );

int _applePixelSize(Map<String, dynamic> item) {
  final logicalSize = (item['size'] as String).split('x').first;
  final scale = (item['scale'] as String).replaceAll('x', '');
  return (double.parse(logicalSize) * double.parse(scale)).round();
}

void _writeConsumerLaunchScreen() {
  final file = File(_consumerLaunchScreenPath);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    '''<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<!-- Generated by tool/branding/generate_native_brand_assets.dart. -->
<document type="com.apple.InterfaceBuilder3.CocoaTouch.Storyboard.XIB" version="3.0" toolsVersion="12121" systemVersion="16G29" targetRuntime="iOS.CocoaTouch" propertyAccessControl="none" useAutolayout="YES" launchScreen="YES" colorMatched="YES" initialViewController="01J-lp-oVM">
    <dependencies>
        <deployment identifier="iOS"/>
        <plugIn identifier="com.apple.InterfaceBuilder.IBCocoaTouchPlugin" version="12089"/>
    </dependencies>
    <scenes>
        <!--View Controller-->
        <scene sceneID="EHf-IW-A2E">
            <objects>
                <viewController id="01J-lp-oVM" sceneMemberID="viewController">
                    <layoutGuides>
                        <viewControllerLayoutGuide type="top" id="Ydg-fD-yQy"/>
                        <viewControllerLayoutGuide type="bottom" id="xbc-2k-c8Z"/>
                    </layoutGuides>
                    <view key="view" contentMode="scaleToFill" id="Ze5-6b-2t3">
                        <autoresizingMask key="autoresizingMask" widthSizable="YES" heightSizable="YES"/>
                        <subviews>
                            <imageView clipsSubviews="YES" userInteractionEnabled="NO" contentMode="scaleToFill" image="LaunchBackground" translatesAutoresizingMaskIntoConstraints="NO" id="tWc-Dq-wcI"/>
                            <imageView opaque="NO" clipsSubviews="YES" multipleTouchEnabled="YES" contentMode="scaleAspectFit" image="LaunchImage" translatesAutoresizingMaskIntoConstraints="NO" id="YRO-k0-Ey4"/>
                        </subviews>
                        <color key="backgroundColor" red="1" green="1" blue="1" alpha="1" colorSpace="custom" customColorSpace="sRGB"/>
                        <constraints>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="centerX" secondItem="Ze5-6b-2t3" secondAttribute="centerX" id="6hC-xM-max"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="centerY" secondItem="Ze5-6b-2t3" secondAttribute="centerY" id="CtP-no-pref"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="width" constant="$_consumerLaunchImageExtent" id="8Lw-Wd-256"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="height" constant="$_consumerLaunchImageExtent" id="9Lh-Ht-256"/>
                            <constraint firstItem="tWc-Dq-wcI" firstAttribute="bottom" secondItem="Ze5-6b-2t3" secondAttribute="bottom" id="RPx-PI-7Xg"/>
                            <constraint firstItem="tWc-Dq-wcI" firstAttribute="top" secondItem="Ze5-6b-2t3" secondAttribute="top" id="SdS-ul-q2q"/>
                            <constraint firstAttribute="trailing" secondItem="tWc-Dq-wcI" secondAttribute="trailing" id="Swv-Gf-Rwn"/>
                            <constraint firstItem="tWc-Dq-wcI" firstAttribute="leading" secondItem="Ze5-6b-2t3" secondAttribute="leading" id="kV7-tw-vXt"/>
                        </constraints>
                        <viewLayoutGuide key="safeArea" id="6Tk-OE-BBY"/>
                    </view>
                </viewController>
                <placeholder placeholderIdentifier="IBFirstResponder" id="iYj-Kq-Ea1" userLabel="First Responder" sceneMemberID="firstResponder"/>
            </objects>
            <point key="canvasLocation" x="53" y="375"/>
        </scene>
    </scenes>
    <resources>
        <image name="LaunchImage" width="$_consumerLaunchImageExtent" height="$_consumerLaunchImageExtent"/>
        <image name="LaunchBackground" width="1" height="1"/>
    </resources>
</document>
''',
  );
}

void _writeHostLaunchScreen() {
  final file = File(_hostLaunchScreenPath);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    '''<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<!-- Generated by tool/branding/generate_native_brand_assets.dart. -->
<document type="com.apple.InterfaceBuilder3.CocoaTouch.Storyboard.XIB" version="3.0" toolsVersion="12121" systemVersion="16G29" targetRuntime="iOS.CocoaTouch" propertyAccessControl="none" useAutolayout="YES" launchScreen="YES" colorMatched="YES" initialViewController="01J-lp-oVM">
    <dependencies>
        <deployment identifier="iOS"/>
        <plugIn identifier="com.apple.InterfaceBuilder.IBCocoaTouchPlugin" version="12089"/>
    </dependencies>
    <scenes>
        <!--View Controller-->
        <scene sceneID="EHf-IW-A2E">
            <objects>
                <viewController id="01J-lp-oVM" sceneMemberID="viewController">
                    <layoutGuides>
                        <viewControllerLayoutGuide type="top" id="Ydg-fD-yQy"/>
                        <viewControllerLayoutGuide type="bottom" id="xbc-2k-c8Z"/>
                    </layoutGuides>
                    <view key="view" contentMode="scaleToFill" id="Ze5-6b-2t3">
                        <autoresizingMask key="autoresizingMask" widthSizable="YES" heightSizable="YES"/>
                        <subviews>
                            <imageView clipsSubviews="YES" userInteractionEnabled="NO" contentMode="scaleToFill" image="LaunchBackground" translatesAutoresizingMaskIntoConstraints="NO" id="tWc-Dq-wcI"/>
                            <imageView opaque="NO" clipsSubviews="YES" contentMode="scaleAspectFit" image="LaunchImage" translatesAutoresizingMaskIntoConstraints="NO" id="YRO-k0-Ey4"/>
                        </subviews>
                        <color key="backgroundColor" red="1" green="1" blue="1" alpha="1" colorSpace="custom" customColorSpace="sRGB"/>
                        <constraints>
                            <constraint firstItem="tWc-Dq-wcI" firstAttribute="leading" secondItem="Ze5-6b-2t3" secondAttribute="leading" id="1Lw-Bg-Ld"/>
                            <constraint firstAttribute="trailing" secondItem="tWc-Dq-wcI" secondAttribute="trailing" id="2Lw-Bg-Tr"/>
                            <constraint firstItem="tWc-Dq-wcI" firstAttribute="top" secondItem="Ze5-6b-2t3" secondAttribute="top" id="3Lw-Bg-Tp"/>
                            <constraint firstAttribute="bottom" secondItem="tWc-Dq-wcI" secondAttribute="bottom" id="4Lw-Bg-Bt"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="leading" relation="greaterThanOrEqual" secondItem="6Tk-OE-BBY" secondAttribute="leading" constant="$_hostLaunchImageLeadingInset" id="5Hs-Lmin"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="leading" secondItem="6Tk-OE-BBY" secondAttribute="leading" constant="$_hostLaunchImageLeadingInset" priority="749" id="5Hs-Ledge"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="centerX" secondItem="6Tk-OE-BBY" secondAttribute="centerX" constant="$_hostLaunchImageCenterOffset" priority="750" id="5Hs-Cx"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="top" secondItem="6Tk-OE-BBY" secondAttribute="top" constant="$_hostLaunchImageTopInset" id="6Hs-Tp"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="width" constant="$_hostLaunchImageExtent" id="7Hs-Wd"/>
                            <constraint firstItem="YRO-k0-Ey4" firstAttribute="height" constant="$_hostLaunchImageExtent" id="8Hs-Ht"/>
                        </constraints>
                        <viewLayoutGuide key="safeArea" id="6Tk-OE-BBY"/>
                    </view>
                </viewController>
                <placeholder placeholderIdentifier="IBFirstResponder" id="iYj-Kq-Ea1" userLabel="First Responder" sceneMemberID="firstResponder"/>
            </objects>
            <point key="canvasLocation" x="53" y="375"/>
        </scene>
    </scenes>
    <resources>
        <image name="LaunchImage" width="256" height="256"/>
        <image name="LaunchBackground" width="1" height="1"/>
    </resources>
</document>
''',
  );
}

void _writeNativeBrandManifest(_NativeBrandTokens tokens) {
  _writeJson('tool/branding/native_branding.generated.json', {
    'source': _tokenPath,
    'colors': {
      'splash_light_bg': tokens.colorHex(
        _consumerSplashColorToken,
        _consumerSplashMode,
      ),
      'splash_dark_bg': tokens.colorHex(
        _consumerSplashColorToken,
        _consumerSplashMode,
      ),
      'web_theme': tokens.colorHex('ink', 'light'),
      'dev_ribbon': tokens.colorHex('tile', 'light'),
      'ribbon_ink': tokens.colorHex('ink', 'light'),
    },
    'generated': [
      _hostIconPath,
      _hostSplashLightPath,
      _hostSplashDarkPath,
      for (final variant in _iconVariants.values)
        'assets/branding/generated/${variant.generatedName}',
      for (final variant in _iconVariants.values)
        _macosIconSetPath(
          variant,
          variant.iconBase == _IconBase.consumer
              ? _consumerProjectRoot
              : _hostProjectRoot,
        ),
      'apps/consumer/android/app/src/main/res/**/ic_launcher.png',
      'apps/consumer/android/app/src/main/res/**/ic_launcher_round.png',
      'apps/consumer/android/app/src/consumerDev/res/**/ic_launcher.png',
      'apps/consumer/android/app/src/consumerDev/res/**/ic_launcher_round.png',
      for (final sourceSet in [
        'apps/consumer/android/app/src/main',
        'apps/consumer/android/app/src/consumerDev',
        'apps/host/android/app/src/hostDev',
        'apps/host/android/app/src/hostProd',
      ]) ...[
        '$sourceSet/res/**/ic_launcher_foreground.png',
        '$sourceSet/res/mipmap-anydpi-v26/ic_launcher.xml',
        '$sourceSet/res/mipmap-anydpi-v26/ic_launcher_round.xml',
        '$sourceSet/res/values/ic_launcher_background.xml',
      ],
      'apps/consumer/ios/Runner/Assets.xcassets/AppIcon.appiconset',
      'apps/consumer/ios/Runner/Assets.xcassets/AppIcon-dev.appiconset',
      _consumerLaunchScreenPath,
      'apps/host/android/app/src/hostDev/res/**/ic_launcher.png',
      'apps/host/android/app/src/hostDev/res/**/ic_launcher_round.png',
      'apps/host/android/app/src/hostProd/res/**/ic_launcher.png',
      'apps/host/android/app/src/hostProd/res/**/ic_launcher_round.png',
      'apps/host/android/app/src/main/res/**/splash.png',
      'apps/host/android/app/src/main/res/**/android12splash.png',
      'apps/host/ios/Runner/Assets.xcassets/AppIcon-host-dev.appiconset',
      'apps/host/ios/Runner/Assets.xcassets/AppIcon-host-prod.appiconset',
      'apps/host/ios/Runner/Assets.xcassets/LaunchImage.imageset',
      _hostLaunchScreenPath,
      '$_websitePublicDir/favicon.ico',
      '$_websiteIconDir/*.png',
      _websiteManifestPath,
      _websiteIconIndexPath,
    ],
  });
}

void _writeWebsiteIcons(image.Image baseIcon, _NativeBrandTokens tokens) {
  final mark = _cropToMark(baseIcon);
  final opaqueIcon = baseIcon.convert(numChannels: 3);
  final faviconFile = File('$_websitePublicDir/favicon.ico');
  faviconFile.parent.createSync(recursive: true);
  faviconFile.writeAsBytesSync(
    image.IcoEncoder().encodeImages([
      for (final size in _websiteFaviconSizes) _resizeSquare(mark, size),
    ]),
  );
  _writePng('$_websiteIconDir/icon-32.png', _resizeSquare(mark, 32));
  _writePng(
    '$_websiteIconDir/apple-touch-icon.png',
    _resizeSquare(opaqueIcon, _websiteAppleTouchIconSize),
  );
  for (final size in _websiteManifestIconSizes) {
    _writePng('$_websiteIconDir/icon-$size.png', _resizeSquare(baseIcon, size));
  }

  final background = tokens.colorHex('tile', 'light');
  final brandName =
      (jsonDecode(File(_brandRecordPath).readAsStringSync())
              as Map<String, dynamic>)['name']
          as String;
  _writeJson(_websiteManifestPath, {
    'name': brandName,
    'short_name': brandName,
    'start_url': '/',
    'scope': '/',
    'display': 'browser',
    'background_color': background,
    'theme_color': background,
    'icons': [
      for (final size in _websiteManifestIconSizes)
        {
          'src': '/assets/icons/icon-$size.png',
          'sizes': '${size}x$size',
          'type': 'image/png',
          'purpose': 'any',
        },
      {
        'src': '/assets/icons/icon-512.png',
        'sizes': '512x512',
        'type': 'image/png',
        'purpose': 'maskable',
      },
    ],
  });
  _writeJson(_websiteIconIndexPath, {
    'source': _baseIconPath,
    'themeColor': background,
    'manifest': '/assets/site.webmanifest',
    'icons': [
      {
        'rel': 'icon',
        'href': '/favicon.ico',
        'sizes': _websiteFaviconSizes.map((size) => '${size}x$size').join(' '),
      },
      {
        'rel': 'icon',
        'href': '/assets/icons/icon-32.png',
        'type': 'image/png',
        'sizes': '32x32',
      },
      {
        'rel': 'apple-touch-icon',
        'href': '/assets/icons/apple-touch-icon.png',
        'sizes': '${_websiteAppleTouchIconSize}x$_websiteAppleTouchIconSize',
      },
    ],
  });
}

/// Square crop around every pixel that differs from the icon's background.
image.Image _cropToMark(image.Image icon) {
  final background = icon.getPixel(0, 0);
  var left = icon.width, top = icon.height, right = -1, bottom = -1;
  for (final pixel in icon) {
    final distance =
        (pixel.r - background.r).abs() +
        (pixel.g - background.g).abs() +
        (pixel.b - background.b).abs();
    if (distance <= 48) continue;
    left = math.min(left, pixel.x);
    right = math.max(right, pixel.x);
    top = math.min(top, pixel.y);
    bottom = math.max(bottom, pixel.y);
  }
  if (right < 0) throw StateError('$_baseIconPath has no mark to crop.');
  final side = math.min(
    icon.width,
    (math.max(right - left, bottom - top) * 1.12).round(),
  );
  return image.copyCrop(
    icon,
    x: ((left + right) ~/ 2 - side ~/ 2).clamp(0, icon.width - side),
    y: ((top + bottom) ~/ 2 - side ~/ 2).clamp(0, icon.height - side),
    width: side,
    height: side,
  );
}

image.Image _resizeSquare(image.Image source, int size) {
  return image.copyResize(
    source,
    width: size,
    height: size,
    interpolation: image.Interpolation.average,
  );
}

String _projectPath(String projectRoot, String relativePath) {
  return projectRoot.isEmpty ? relativePath : '$projectRoot/$relativePath';
}

void _syncPubspecTokens(_NativeBrandTokens tokens) {
  final file = File(_consumerSplashPubspecPath);
  final splashLight = tokens.colorHex(
    _consumerSplashColorToken,
    _consumerSplashMode,
  );
  final splashDark = splashLight;
  var pubspec = file.readAsStringSync();

  pubspec = _replaceRequiredLine(
    pubspec,
    RegExp(r'^  color: .+$', multiLine: true),
    '  color: "$splashLight"',
  );
  pubspec = _replaceRequiredLine(
    pubspec,
    RegExp(r'^  color_web: .+$', multiLine: true),
    '  color_web: "$splashLight"',
  );
  pubspec = _replaceRequiredLine(
    pubspec,
    RegExp(r'^  color_dark: .+$', multiLine: true),
    '  color_dark: "$splashDark"',
  );
  pubspec = _replaceRequiredLine(
    pubspec,
    RegExp(r'^  color_dark_web: .+$', multiLine: true),
    '  color_dark_web: "$splashDark"',
  );
  pubspec = _replaceRequiredLine(
    pubspec,
    RegExp(r'^    color: .+$', multiLine: true),
    '    color: "$splashLight"',
  );
  pubspec = _replaceRequiredLine(
    pubspec,
    RegExp(r'^    color_dark: .+$', multiLine: true),
    '    color_dark: "$splashDark"',
  );

  file.writeAsStringSync(pubspec);
}

String _replaceRequiredLine(String source, RegExp pattern, String replacement) {
  final matches = pattern.allMatches(source).length;
  if (matches != 1) {
    throw StateError(
      'Expected one $_consumerSplashPubspecPath match for ${pattern.pattern}, '
      'found $matches.',
    );
  }
  return source.replaceAll(pattern, replacement);
}

void _verifyPubspecTokens(_NativeBrandTokens tokens) {
  final pubspec = File(_consumerSplashPubspecPath).readAsStringSync();
  final night = tokens.colorHex(_consumerSplashColorToken, _consumerSplashMode);
  final expected = <String>[
    'color: "$night"',
    'color_web: "$night"',
    'color_dark: "$night"',
    'color_dark_web: "$night"',
  ];
  final missing = expected.where((line) => !pubspec.contains(line)).toList();
  if (missing.isNotEmpty) {
    throw StateError(
      '$_consumerSplashPubspecPath is not aligned with $_tokenPath:\n${missing.join('\n')}',
    );
  }
}

Map<String, dynamic> _readJsonMap(String path) {
  return jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
}

void _writeJson(String path, Object value) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(value)}\n',
  );
}

void _writePng(String path, image.Image icon) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(image.encodePng(icon));
}

class _NativeBrandTokens {
  const _NativeBrandTokens(this._tokens);

  final Map<String, dynamic> _tokens;

  static _NativeBrandTokens load() {
    final file = File(_tokenPath);
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    return _NativeBrandTokens(json);
  }

  image.Color color(String name, String mode) {
    final hex = colorHex(name, mode).replaceFirst('#', '');
    final value = int.parse(hex, radix: 16);
    return image.ColorRgb8(
      (value >> 16) & 0xff,
      (value >> 8) & 0xff,
      value & 0xff,
    );
  }

  String colorHex(String name, String mode) {
    final value = _resolve(
      (((((_tokens['theme'] as Map<String, dynamic>)[mode]
                  as Map<String, dynamic>)['color']
              as Map<String, dynamic>)[name]
          as Map<String, dynamic>)['\$value']),
    );
    // An alpha value has a hex too, but a launcher icon cannot show it.
    if (value.containsKey('alpha')) {
      throw StateError('Token theme.$mode.color.$name must be opaque.');
    }
    final color = value['hex'] as String;
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(color)) {
      throw StateError(
        'Token theme.$mode.color.$name must be a #RRGGBB color.',
      );
    }
    return color.toUpperCase();
  }

  /// Follows a `{group.token}` reference to the colour it names.
  Map<String, dynamic> _resolve(Object? value) {
    if (value is Map<String, dynamic>) return value;
    final reference = RegExp(r'^\{(.+)\}$').firstMatch(value! as String)![1]!;
    Object? node = _tokens;
    for (final key in reference.split('.')) {
      node = (node! as Map<String, dynamic>)[key];
    }
    return _resolve((node! as Map<String, dynamic>)['\$value']);
  }
}

class _IconVariant {
  const _IconVariant({
    required this.generatedName,
    required this.androidSourceSet,
    required this.appleIconSet,
    required this.filenamePrefix,
    required this.ribbons,
    this.iconBase = _IconBase.consumer,
  });

  final String generatedName;
  final String androidSourceSet;
  final String appleIconSet;
  final String filenamePrefix;
  final List<_IconRibbon> ribbons;
  final _IconBase iconBase;
}

enum _IconBase { consumer, host }

class _IconRibbon {
  const _IconRibbon({
    required this.label,
    required this.fillToken,
    required this.labelToken,
  });

  final String label;
  final String fillToken;
  final String labelToken;
}
