import 'package:catch_consumer_app/profile/profile_quality_copy.dart';
import 'package:catch_consumer_app/profile/self_profile_screen_state.dart';
import 'package:catch_consumer_app/profile/you_state.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The You tab's content: who the guest is, the places that are theirs, and
/// the way to host their own nights.
class YouBody extends StatelessWidget {
  const YouBody({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onRetry,
    this.hostAppFailed = false,
  });

  final YouState state;
  final ValueChanged<YouDestination> onOpen;
  final VoidCallback onRetry;

  /// The Host app did not open: said over the row that opens it.
  final bool hostAppFailed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<YouState>(
      lane: CatchPageBodySize.reading,
      data: switch (state.status) {
        YouStatus.loading => const CatchData.loading(),
        YouStatus.error => catchDataFailed(
          context,
          state.error!,
          failed: l10n.youFailed,
          errorContext: AppErrorContext.profile,
          onRetry: onRetry,
        ),
        // Their places open without a finished profile too.
        YouStatus.unavailable || YouStatus.content => CatchData.ready(state),
      },
      sample: const YouState(
        status: YouStatus.content,
        user: sampleSelfProfile,
        upcomingCount: 1,
        noPayments: true,
      ),
      sectionsBuilder: (state) => [
        if (state.user case final user?)
          YouIdentity(
            user: user,
            age: state.age,
            onEdit: () => onOpen(YouDestination.edit),
          )
        else
          CatchNotice.inline(
            title: l10n.userProfileProfileScreenTitleProfileNotAvailable,
            body: l10n.userProfileProfileScreenMessageFinishOnboardingOrSign,
            icon: CatchIcons.person,
            actions: [
              CatchNoticeAction(
                key: const ValueKey<String>('finish-profile'),
                label: l10n.youFinishProfile,
                onPressed: () => onOpen(YouDestination.finish),
              ),
            ],
          ),
        if (state.quality case final quality? when !quality.isComplete)
          YouStrengthSection(
            quality: quality,
            onEdit: () => onOpen(YouDestination.edit),
          ),
        YouPlaceList(state: state, onOpen: onOpen),
        if (state.user != null)
          CatchStack(
            children: [
              if (hostAppFailed)
                CatchNotice.inline(
                  body: l10n.youHostOpenFailed,
                  tone: CatchNoticeTone.danger,
                ),
              CatchSurface(
                key: const ValueKey<String>('you-host-spotlight'),
                block: CatchSurfaceBlock.spotlight,
                color: CatchSurfaceColor.ink,
                padding: CatchSurfacePadding.md,
                child: CatchLinkRow(
                  icon: CatchIcons.host,
                  title: l10n.youHostTitle,
                  support: l10n.youHostSubtitle(
                    hostApp: Brand.storesHostAppName,
                  ),
                  onTap: () => onOpen(YouDestination.hostApp),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// The guest as others who know them see them: photo, name, age, gender and
/// city, their own words, and who sees what.
class YouIdentity extends StatelessWidget {
  const YouIdentity({
    super.key,
    required this.user,
    required this.age,
    required this.onEdit,
  });

  final UserProfile user;
  final int? age;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final first = user.effectiveProfilePhotos.firstOrNull;
    final photo = first == null
        ? null
        : (first.thumbnailUrl.isEmpty ? first.url : first.thumbnailUrl);
    final gender = user.gender?.label;
    // The profile stores the city's market id ("in-mp-indore"); people read
    // its name.
    final city = cityLabel(user.city?.trim());
    final meta = switch ((age, gender)) {
      (final int age, final String gender) when city.isNotEmpty => l10n.youMeta(
        age: age,
        gender: gender,
        city: city,
      ),
      (final int age, final String gender) => l10n.youMetaNoCity(
        age: age,
        gender: gender,
      ),
      _ => city.isEmpty ? null : city,
    };
    final about = [
      for (final prompt in user.profilePrompts)
        if (prompt.answer.trim().isNotEmpty) prompt.answer.trim(),
    ].firstOrNull;
    final instagram = user.instagramHandle?.trim().replaceFirst('@', '');
    return CatchPersonHeader(
      key: const ValueKey<String>('you-identity'),
      name: user.name,
      imageUrl: photo,
      line: meta,
      about: about,
      note: instagram == null || instagram.isEmpty
          ? l10n.youPrivacyNote
          : l10n.youPrivacyNoteInstagram(handle: instagram),
      actions: [
        CatchButton(
          key: const ValueKey<String>('you-edit'),
          label: l10n.youEdit,
          leading: CatchIcon(CatchIcons.edit),
          variant: CatchButtonVariant.secondary,
          onPressed: onEdit,
        ),
      ],
    );
  }
}

/// How much of the guest's profile is done, and the next few things to add, in
/// one box. Each suggestion opens profile editing.
class YouStrengthSection extends StatelessWidget {
  const YouStrengthSection({
    super.key,
    required this.quality,
    required this.onEdit,
  });

  final ProfileQualitySummary quality;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final done = l10n.youStrengthDone(
      done: quality.completedItems,
      total: quality.totalItems,
    );
    return CatchSection(
      key: const ValueKey<String>('you-profile-strength'),
      title: l10n.youStrengthTitle,
      note: done,
      children: [
        // The bar fills by the things done, which is what the line counts.
        CatchMeter(
          value: quality.completedItems * 100 ~/ quality.totalItems,
          label: '${l10n.youStrengthTitle}: $done',
        ),
        for (final suggestion in quality.suggestions)
          if (suggestion.kind.copy(l10n) case (:final title, :final detail))
            CatchTaskRow(
              key: ValueKey<String>('you-strength-${suggestion.kind.name}'),
              title: title,
              support: detail,
              onTap: onEdit,
            ),
      ],
    );
  }
}

/// The places that are the guest's own, each with a line on what is there.
class YouPlaceList extends StatelessWidget {
  const YouPlaceList({super.key, required this.state, required this.onOpen});

  final YouState state;
  final ValueChanged<YouDestination> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lastPayment = state.lastPayment;
    final payments = lastPayment != null
        ? l10n.youPaymentsLastPaid(
            amount: EventFormatters.priceInPaise(
              lastPayment.amount,
              currencyCode: lastPayment.currency,
            ),
            date: AppTimeFormatters.monthDay(lastPayment.createdAt),
          )
        : state.noPayments
        ? l10n.youPaymentsNone
        : null;
    final rows = <(YouDestination, String, String?)>[
      (
        YouDestination.plans,
        l10n.youPlansTitle,
        switch ((state.upcomingCount, state.savedCount)) {
          (null, _) => null,
          (final upcoming?, final saved?) when saved > 0 => [
            l10n.youPlansSubtitle(count: upcoming),
            l10n.youPlansSavedCount(count: saved),
          ].join(' · '),
          (final upcoming?, _) => l10n.youPlansSubtitle(count: upcoming),
        },
      ),
      (
        YouDestination.activity,
        l10n.youActivityTitle,
        l10n.youActivitySubtitle,
      ),
      (YouDestination.forms, l10n.youFormsTitle, l10n.youFormsSubtitle),
      (
        YouDestination.memberships,
        l10n.youMembershipsTitle,
        switch (state.activeMembershipCount) {
          final count? when count > 0 => l10n.membershipsProfileCount(
            count: count,
          ),
          _ => l10n.youMembershipsSubtitle,
        },
      ),
      (YouDestination.reviews, l10n.youReviewsTitle, l10n.youReviewsSubtitle),
      (YouDestination.payments, l10n.youPaymentsTitle, payments),
    ];
    return CatchSection(
      children: [
        for (final (destination, title, subtitle) in rows)
          CatchLinkRow(
            key: ValueKey<String>('you-row-${destination.name}'),
            title: title,
            support: subtitle,
            onTap: () => onOpen(destination),
          ),
      ],
    );
  }
}
