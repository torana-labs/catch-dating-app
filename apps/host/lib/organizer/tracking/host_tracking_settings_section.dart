import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/organizer/tracking/host_tracking_settings_controller.dart';
import 'package:catch_host_app/organizer/tracking/host_tracking_settings_input_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_tracking_settings_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An organizer's own Meta Pixel and Google Analytics ids. The settings
/// document is read through a listener; saves stay on the revision-fenced
/// callable.
/// @feature organizer-tracking
class HostTrackingSettingsSection extends ConsumerWidget {
  const HostTrackingSettingsSection({super.key, required this.organizerId});
  final String organizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = catchAsyncStateFromAsyncValue(
      ref.watch(authenticatedSessionProvider),
    );
    final session = auth.isSettledData ? auth.value : null;
    final scope = session == null
        ? null
        : (accountId: session.uid, organizerId: organizerId, session: session);
    final saveMutation = scope == null
        ? null
        : HostTrackingSettingsController.saveMutation(scope);
    ref.listen(authenticatedSessionProvider, (previous, next) {
      if (!identical(scope?.session, next.asData?.value)) {
        saveMutation?.reset(ref);
      }
    });
    final provider = hostTrackingSettingsProvider(organizerId);
    final read = session == null
        ? auth
        : catchAsyncStateFromAsyncValue(ref.watch(provider));
    final settings = read.value;
    final save = saveMutation == null ? null : ref.watch(saveMutation);
    return CatchAsyncBody<HostTrackingSettings>(
      // A refresh or an error can keep the previous account's settings, which
      // never show while the new account's are read.
      value: switch ((read.error, settings)) {
        (_, final HostTrackingSettings settings) when read.isSettledData =>
          AsyncData(settings),
        (final error?, _) when !read.isLoading => AsyncError(
          error,
          StackTrace.empty,
        ),
        _ when session == null && !read.isLoading => const AsyncError(
          SignInRequiredException('read tracking settings'),
          StackTrace.empty,
        ),
        _ => const AsyncLoading(),
      },
      sample: const HostTrackingSettings(
        organizerId: 'sample',
        revision: 0,
        metaPixelId: null,
        googleMeasurementId: null,
        enabled: false,
        publicationAllowed: false,
        canEdit: true,
        editBlockedReason: '',
      ),
      failed: context.l10n.hostsTrackingSettingsFailed,
      errorContext: AppErrorContext.organizer,
      onRetry: () => ref.invalidate(session == null ? uidProvider : provider),
      sectionsBuilder: (current) => [
        HostTrackingSettingsInputSection(
          key: ValueKey((scope: scope, revision: current.revision)),
          current: current,
          pending: save?.isPending ?? false,
          error: save == null ? null : failedMutationError(save),
          onReload: () => ref.invalidate(provider),
          onSave:
              ({
                required metaPixelId,
                required googleMeasurementId,
                required enabled,
              }) async {
                if (scope == null || save!.isPending) return;
                try {
                  await saveMutation!.run(
                    ref,
                    (tx) => tx
                        .get(hostTrackingSettingsControllerProvider)
                        .save(
                          scope: scope,
                          current: current,
                          metaPixelId: metaPixelId,
                          googleMeasurementId: googleMeasurementId,
                          enabled: enabled,
                        ),
                  );
                  // The settings listener delivers the saved revision itself.
                } catch (_) {
                  // Mutation retains the error and unsaved draft for explicit
                  // recovery.
                }
              },
        ),
      ],
    );
  }
}
