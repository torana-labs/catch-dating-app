import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:catch_ui/src/components/catch_person_avatar_item.dart';
import 'package:material_ui/material_ui.dart';

class CatchNoticeData {
  const CatchNoticeData({
    required this.id,
    required this.title,
    this.message,
    IconData? icon,
    this.tone = CatchNoticeTone.status,
    this.actionLabel,
    this.onAction,
    this.dedupeKey,
    // Keep the public argument `icon`; an initializing formal would expose
    // the private backing field instead of the caller-configurable input.
    // ignore: prefer_initializing_formals
  }) : _icon = icon,
       person = null,
       onOpen = null;

  /// Arrival notifications are one action, not an inline message with buttons.
  const CatchNoticeData.arrival({
    required this.id,
    required this.title,
    required VoidCallback this.onOpen,
    this.message,
    IconData? icon,
    this.person,
    this.tone = CatchNoticeTone.event,
    this.dedupeKey,
    // Keep the public icon argument rather than exposing its backing field.
    // ignore: prefer_initializing_formals
  }) : _icon = icon,
       actionLabel = null,
       onAction = null;

  final String id;
  final String title;
  final String? message;

  /// Feature adapters own copy, identity and meaning. The renderer owns
  /// geometry, text roles, colors and image-failure fallback.
  final IconData? _icon;
  final CatchPersonAvatarItem? person;
  final CatchNoticeTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onOpen;
  final String? dedupeKey;

  /// The caller's icon, or the tone's own.
  IconData get icon => _icon ?? tone.icon;
}
