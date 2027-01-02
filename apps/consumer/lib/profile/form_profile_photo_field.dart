import 'dart:async';

import 'package:catch_consumer_app/profile/form_profiles_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_profiles/domain/form_profile_photo_preview.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class FormProfilePhotoField extends ConsumerWidget {
  const FormProfilePhotoField({
    super.key,
    required this.responseId,
    required this.field,
    required this.selected,
    required this.busy,
    required this.onChanged,
  });
  final String responseId;
  final FormProfileField field;
  final bool selected;
  final bool busy;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assetId = (field.value! as List<String>).single;
    final provider = formProfilePhotoPreviewProvider(
      responseId,
      field.questionId,
      assetId,
    );
    return CatchAsyncBoundary<FormProfilePhotoPreview>(
      value: ref.watch(provider),
      retainDataOn: const {},
      errorContext: AppErrorContext.profile,
      onRetry: () => ref.invalidate(provider),
      // One photo of several: what went wrong stays at this one.
      errorBuilder: (context, _, _, onRetry) => CatchNotice.inline(
        tone: CatchNoticeTone.danger,
        title: field.label,
        body: context.l10n.formProfilePhotoFailed,
        actions: [
          CatchNoticeAction.reload(
            label: context.l10n.sharedActionTryAgain,
            onPressed: onRetry,
          ),
        ],
      ),
      loadingBuilder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 5,
            child: CatchSkeleton.box(height: double.infinity),
          ),
          CatchSettingRow(
            title: field.label,
            support: context.l10n.formProfileUsePhoto,
            value: selected,
            onChanged: null,
          ),
        ],
      ),
      builder: (context, photo) => FormProfilePhotoSelectionField(
        key: ObjectKey(photo),
        photo: photo,
        label: field.label,
        selected: selected,
        onChanged: (selected) {
          if (!busy) onChanged(selected);
        },
        onRetry: () => ref.invalidate(provider),
      ),
    );
  }
}

/// Keep the private image in memory only and evict its decoder entry on leave.
/// The selection remains disabled until the actual image has rendered.
class FormProfilePhotoSelectionField extends StatefulWidget {
  const FormProfilePhotoSelectionField({
    super.key,
    required this.photo,
    required this.label,
    required this.selected,
    required this.onChanged,
    required this.onRetry,
  });
  final FormProfilePhotoPreview photo;
  final String label;
  final bool selected;
  final ValueChanged<bool>? onChanged;
  final VoidCallback onRetry;
  @override
  State<FormProfilePhotoSelectionField> createState() =>
      _FormProfilePhotoSelectionFieldState();
}

class _FormProfilePhotoSelectionFieldState
    extends State<FormProfilePhotoSelectionField> {
  late MemoryImage _image;
  bool _decoded = false;
  bool _failed = false;
  bool _framePending = false;
  @override
  void initState() {
    super.initState();
    _image = MemoryImage(widget.photo.bytes);
  }

  @override
  void didUpdateWidget(FormProfilePhotoSelectionField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.photo, widget.photo)) {
      unawaited(_image.evict());
      _image = MemoryImage(widget.photo.bytes);
      _decoded = false;
      _failed = false;
      _framePending = false;
    }
  }

  @override
  void dispose() {
    unawaited(_image.evict());
    super.dispose();
  }

  void _resolved(bool success) {
    if (_framePending || _decoded || _failed) return;
    _framePending = true;
    final current = _image;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(current, _image)) return;
      setState(() {
        _decoded = success;
        _failed = !success;
        _framePending = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CatchNetworkImage.memory(
        _image,
        aspect: 4 / 5,
        fit: BoxFit.contain,
        semanticLabel: widget.label,
        onResolved: _resolved,
      ),
      if (_failed)
        CatchButton(
          label: context.l10n.formProfilePhotoRetry,
          onPressed: widget.onRetry,
          variant: CatchButtonVariant.secondary,
        ),
      CatchSettingRow(
        title: widget.label,
        support: context.l10n.formProfileUsePhoto,
        value: widget.selected,
        onChanged: _decoded ? widget.onChanged : null,
      ),
    ],
  );
}
