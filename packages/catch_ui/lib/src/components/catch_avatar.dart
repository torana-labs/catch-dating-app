// ignore_for_file: prefer_initializing_formals

import 'dart:typed_data';

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar_initials.dart';
import 'package:catch_ui/src/components/catch_avatar_initials_surface.dart';
import 'package:catch_ui/src/components/catch_avatar_variant.dart';
import 'package:catch_ui/src/components/catch_avatar_viewport.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_network_image.dart';
import 'package:catch_ui/src/primitives/catch_notch_clipper.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// The dot at an avatar's corner: [online] and [checkedIn] (at the door)
/// in green, [away] in yellow.
enum CatchAvatarStatus { none, online, checkedIn, away }

/// The system avatar sizes: xs 24, sm 28, md 40, lg 48, xl 64, xxl 104.
/// From xl up the initials take the display voice.
enum CatchAvatarSize {
  xs(GeneratedCatchSizeTokens.avatarXs, CatchSpacing.s3),
  sm(GeneratedCatchSizeTokens.avatarSm, CatchSpacing.s3),
  md(GeneratedCatchSizeTokens.avatarMd, CatchSpacing.micro14),
  lg(GeneratedCatchSizeTokens.avatarLg, CatchSpacing.s4),
  xl(GeneratedCatchSizeTokens.avatarXl, CatchSpacing.s6),
  xxl(GeneratedCatchSizeTokens.avatarXxl, CatchSpacing.s10);

  const CatchAvatarSize(this.extent, this.initialsSize);

  /// The diameter in logical pixels.
  final double extent;

  /// The type size of the initials.
  final double initialsSize;
}

/// The fill behind system initials: ink, indigo or an event format. Null
/// picks one from the name, so a person keeps the same colour everywhere.
enum CatchAvatarColor {
  ink,
  indigo,
  run,
  dinner,
  games,
  courts,
  nightsOut;

  static CatchAvatarColor of(String name) {
    const palette = [run, dinner, games, courts, nightsOut, indigo];
    final hash = name.runes.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff);
    return palette[hash % palette.length];
  }

  /// The fill and the ink of the initials on it.
  (Color, Color) resolve(CatchTokens t) => switch (this) {
    CatchAvatarColor.ink => (t.ink, t.surface),
    CatchAvatarColor.indigo => (t.indigo, CatchTokens.editorialBlack),
    CatchAvatarColor.run => (CatchFormat.run.accent, CatchFormat.run.ink),
    CatchAvatarColor.dinner => (
      CatchFormat.dinner.accent,
      CatchFormat.dinner.ink,
    ),
    CatchAvatarColor.games => (CatchFormat.games.accent, CatchFormat.games.ink),
    CatchAvatarColor.courts => (
      CatchFormat.courts.accent,
      CatchFormat.courts.ink,
    ),
    CatchAvatarColor.nightsOut => (
      CatchFormat.nightsOut.accent,
      CatchFormat.nightsOut.ink,
    ),
  };
}

/// Canonical avatar for photos, initials and counts.
/// Callers own names, image URLs and count copy. This component
/// owns fallback selection, the clipping frame, ring and optional online dot.
/// The dot and the edit mark sit in a gap cut out of the picture.
class CatchAvatar extends StatelessWidget {
  const CatchAvatar({
    super.key,
    required this.size,
    this.name = '',
    this.imageUrl,
    this.initials,
    this.borderWidth = 0,
    this.borderColor,
    this.status = CatchAvatarStatus.none,
    this.obscured = false,
    this.variant = CatchAvatarVariant.circle,
  }) : _count = null,
       countLabelBuilder = null,
       ground = null,
       imageBytes = null,
       onEdit = null,
       editLabel = null,
       _system = null;

  /// The system Avatar: a photo, or initials on a [color] from the palette
  /// (picked from the name when null) at one of the system sizes. A square
  /// [variant] is an organiser logo.
  ///
  /// With an [editLabel] the avatar is the control that changes its picture:
  /// it wears a pencil, or a plus with no picture yet, and a tap calls
  /// [onEdit]. [imageBytes] shows a picture
  /// that was picked and not uploaded yet, over any [imageUrl].
  CatchAvatar.system({
    super.key,
    required CatchAvatarSize size,
    this.name = '',
    this.imageUrl,
    this.initials,
    CatchAvatarColor? color,
    this.status = CatchAvatarStatus.none,
    this.variant = CatchAvatarVariant.circle,
    this.imageBytes,
    this.onEdit,
    this.editLabel,
  }) : assert(
         onEdit == null || editLabel != null,
         'An avatar that can be edited needs an accessible label.',
       ),
       size = size.extent,
       _system = (size: size, color: color ?? CatchAvatarColor.of(name)),
       borderWidth = 0,
       borderColor = null,
       obscured = false,
       _count = null,
       countLabelBuilder = null,
       ground = null;

  /// Initials on a palette ground (Website v2): the ground's fill and ink. At
  /// sizes where the initials reach 24px they take the display voice.
  const CatchAvatar.monogram({
    super.key,
    required this.size,
    required CatchBandGround this.ground,
    this.name = '',
    this.initials,
    this.borderWidth = 0,
    this.borderColor,
    this.variant = CatchAvatarVariant.circle,
  }) : _count = null,
       countLabelBuilder = null,
       imageUrl = null,
       imageBytes = null,
       onEdit = null,
       editLabel = null,
       status = CatchAvatarStatus.none,
       obscured = false,
       _system = null;

  /// A count bubble with caller-owned formatting, including localization.
  const CatchAvatar.count({
    super.key,
    required this.size,
    required int count,
    required String Function(int) this.countLabelBuilder,
    this.borderWidth = 0,
    this.borderColor,
  }) : _count = count,
       name = '',
       imageUrl = null,
       imageBytes = null,
       onEdit = null,
       editLabel = null,
       initials = null,
       status = CatchAvatarStatus.none,
       obscured = false,
       variant = CatchAvatarVariant.circle,
       ground = null,
       _system = null;

  final double size;
  final String name;
  final String? imageUrl;
  final String? initials;
  final double borderWidth;
  final Color? borderColor;
  final CatchAvatarStatus status;
  final bool obscured;
  final CatchAvatarVariant variant;
  final String Function(int)? countLabelBuilder;

  /// A picked picture that is not uploaded yet.
  final Uint8List? imageBytes;

  /// Changes the picture; null while it cannot change.
  final VoidCallback? onEdit;

  /// What a tap does, for assistive technology. Null draws a plain avatar.
  final String? editLabel;

  /// The palette ground of a [CatchAvatar.monogram].
  final CatchBandGround? ground;
  final int? _count;
  final ({CatchAvatarSize size, CatchAvatarColor color})? _system;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final innerSize = size - borderWidth * 2;
    final Widget content;
    var obscuresContent = false;
    final system = _system;
    if (system != null) {
      final (fill, ink) = system.color.resolve(t);
      final label = initials ?? catchAvatarInitialsOf(name);
      final initialsLayer = ColoredBox(
        color: fill,
        child: label.isEmpty
            ? null
            : CatchAvatarViewport.label(
                size: innerSize,
                child: Text(
                  label,
                  style: CatchTextStyles.avatarMonogram(
                    context,
                    size: system.size.initialsSize,
                    color: ink,
                  ),
                ),
              ),
      );
      final url = imageUrl;
      final bytes = imageBytes;
      content = bytes != null
          ? Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, _, _) => initialsLayer,
            )
          : url == null || url.isEmpty
          ? initialsLayer
          : CatchNetworkImage(
              url,
              errorBuilder: (context, _, _) => initialsLayer,
            );
    } else if (ground case final ground?) {
      final label = initials ?? catchAvatarInitialsOf(name);
      content = ColoredBox(
        color: ground.fillColor,
        child: label.isEmpty
            ? null
            : CatchAvatarViewport.label(
                size: innerSize,
                child: Text(
                  label,
                  style: CatchTextStyles.avatarMonogram(
                    context,
                    size: innerSize * CatchLayout.personAvatarInitialsScale,
                    color: ground.inkColor,
                  ),
                ),
              ),
      );
    } else if (_count != null) {
      content = ColoredBox(
        color: t.raised,
        child: CatchAvatarViewport.label(
          size: innerSize,
          child: Text(
            countLabelBuilder!(_count),
            style: CatchTextStyles.avatarCount(
              context,
              size: innerSize * CatchLayout.avatarCountFontScale,
              color: t.ink2,
            ),
          ),
        ),
      );
    } else if (imageUrl != null && imageUrl!.isNotEmpty) {
      content = CatchNetworkImage(
        imageUrl!,
        errorBuilder: (context, _, _) => CatchAvatarInitialsSurface(
          name: name,
          initials: initials,
          size: innerSize,
        ),
      );
      obscuresContent = obscured;
    } else {
      content = CatchAvatarInitialsSurface(
        name: name,
        initials: initials,
        size: innerSize,
      );
      obscuresContent = obscured;
    }

    Widget avatar = obscuresContent
        ? CatchAvatarViewport.obscured(
            size: innerSize,
            variant: variant,
            child: content,
          )
        : CatchAvatarViewport(
            size: innerSize,
            variant: variant,
            child: content,
          );
    // While its page loads a picture is one round shape in its full size. Left
    // to the skeleton, only the initials in it would show.
    avatar = Skeleton.leaf(child: avatar);
    if (borderWidth > 0) {
      avatar = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: variant == CatchAvatarVariant.circle
              ? BoxShape.circle
              : BoxShape.rectangle,
          borderRadius: variant == CatchAvatarVariant.square
              ? BorderRadius.circular(CatchRadius.md)
              : null,
          color: borderColor ?? Colors.transparent,
        ),
        padding: EdgeInsets.all(borderWidth),
        child: avatar,
      );
    }
    if (editLabel case final label?) {
      final picture = avatar;
      final hasPicture = imageUrl != null || imageBytes != null;
      // One button, with a pencil over the picture's corner, or a plus while
      // there is no picture.
      avatar = Semantics(
        container: true,
        button: true,
        enabled: onEdit != null,
        label: label,
        onTap: onEdit,
        excludeSemantics: true,
        child: CatchPressSurface(
          onTap: onEdit,
          shape: variant == CatchAvatarVariant.circle
              ? const CircleBorder()
              : RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(CatchRadius.md),
                ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ClipPath(
                clipper: CatchNotchClipper(
                  Directionality.of(context) == TextDirection.ltr
                      ? _editNotch
                      : _editNotchRtl,
                ),
                child: picture,
              ),
              PositionedDirectional(
                end: _gap - CatchLayout.avatarEditBadgeOverhang,
                bottom: _gap - CatchLayout.avatarEditBadgeOverhang,
                child: Container(
                  width: CatchLayout.avatarEditBadgeExtent - _gap * 2,
                  height: CatchLayout.avatarEditBadgeExtent - _gap * 2,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.ink,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    hasPicture ? CatchIcons.edit : CatchIcons.add,
                    size: CatchIconSize.badge,
                    color: t.surface,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (status == CatchAvatarStatus.none) return avatar;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          ClipPath(
            clipper: const CatchNotchClipper(_statusNotch),
            child: avatar,
          ),
          Positioned(
            right: _gap,
            bottom: _gap,
            child: Container(
              width: CatchLayout.avatarStatusDotExtent - _gap * 2,
              height: CatchLayout.avatarStatusDotExtent - _gap * 2,
              decoration: BoxDecoration(
                color: status == CatchAvatarStatus.away
                    ? t.formatGames
                    : t.success,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Between the picture and a mark on it.
  static const double _gap = CatchStroke.underline;

  static Rect _statusNotch(Size size) => Rect.fromLTWH(
    size.width - CatchLayout.avatarStatusDotExtent,
    size.height - CatchLayout.avatarStatusDotExtent,
    CatchLayout.avatarStatusDotExtent,
    CatchLayout.avatarStatusDotExtent,
  );

  static Rect _editNotch(Size size) => Rect.fromLTWH(
    size.width +
        CatchLayout.avatarEditBadgeOverhang -
        CatchLayout.avatarEditBadgeExtent,
    size.height +
        CatchLayout.avatarEditBadgeOverhang -
        CatchLayout.avatarEditBadgeExtent,
    CatchLayout.avatarEditBadgeExtent,
    CatchLayout.avatarEditBadgeExtent,
  );

  static Rect _editNotchRtl(Size size) {
    final notch = _editNotch(size);
    return Rect.fromLTRB(
      size.width - notch.right,
      notch.top,
      size.width - notch.left,
      notch.bottom,
    );
  }
}
