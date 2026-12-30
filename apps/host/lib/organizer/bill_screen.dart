import 'package:catch_host_app/organizer/bill_body.dart';
import 'package:catch_host_app/organizer/bill_state.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The plan and bill for one organizer. Only its owner reads them, so for
/// anyone else the screen says who to ask.
class OrganizerBillScreen extends ConsumerWidget {
  const OrganizerBillScreen({super.key, required this.organizerId, this.now});

  final String organizerId;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final member = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    final Widget body;
    if (organizer == null || member == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        shape: CatchSkeletonBlock.detail,
        errorTitle: context.l10n.loadFailedYourPlan,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!member.isOwner) {
      body = OrganizerLockedBody(member: member);
    } else {
      final bills = catchAsyncStateFromAsyncValue(
        ref.watch(hostOrganizerBillsProvider(organizer.id)),
      );
      final status = catchAsyncStateFromAsyncValue(
        ref.watch(hostOrganizerBillingStatusProvider(organizer.id)),
      );
      body = OrganizerBillBody(
        state: OrganizerBillState(
          currencyCode: currencyCodeForCityName(organizer.location),
          now: now ?? ref.watch(appClockProvider).now(),
          bills: bills.value,
          error: bills.error,
          trial: status.value?.trial,
          plan: status.value?.plan,
          planFailed: status.value == null && status.hasError,
        ),
        onRetry: () =>
            ref.read(hostOrganizerReadActionsProvider).retryBills(organizer.id),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-bill-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerTabBillTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }
}
