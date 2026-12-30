import 'package:catch_consumer_app/profile/profile_quality_copy.dart';
import 'package:catch_consumer_app/profile/you_state.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The You tab's content: who the guest is, the places that are theirs, and
/// the way to host their own nights.
class YouBody extends StatelessWidget {
  const YouBody({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onRetry,
    required this.onSetUp,
  });

  final YouState state;
  final ValueChanged<YouDestination> onOpen;
  final VoidCallback onRetry;

  /// Starts the profile, for a guest who has none.
  final VoidCallback onSetUp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (state.status) {
      YouStatus.loading => const CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [YouSkeleton()],
      ),
      YouStatus.error => CatchLocalizedErrorState(
        state.error!,
        title: l10n.loadFailedYourProfile,
        context: AppErrorContext.profile,
        onRetry: onRetry,
      ),
      YouStatus.unavailable => CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [
          CatchSection(
            whenEmpty: CatchEmptyReason.needsFirst(
              title: l10n.afterEventNeedsProfileAction,
              message: l10n.emptyYouNoProfileYetBody,
              action: CatchEmptyAction(
                key: const ValueKey<String>('you-set-up-profile'),
                label: l10n.emptyYouNoProfileYetAction,
                onPressed: onSetUp,
              ),
            ),
            children: const [],
          ),
          YouPlaceList(state: state, onOpen: onOpen),
        ],
      ),
      YouStatus.content => CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [
          YouIdentity(
            user: state.user!,
            age: state.age,
            onEdit: () => onOpen(YouDestination.edit),
          ),
          if (state.quality case final quality? when !quality.isComplete)
            YouStrengthSection(
              quality: quality,
              onEdit: () => onOpen(YouDestination.edit),
            ),
          YouPlaceList(state: state, onOpen: onOpen),
          CatchSurface(
            key: const ValueKey<String>('you-host-spotlight'),
            block: CatchSurfaceBlock.spotlight,
            color: CatchSurfaceColor.ink,
            padding: CatchSurfacePadding.sm,
            child: CatchIndexRow(
              icon: CatchIcons.host,
              title: l10n.youHostTitle,
              subtitle: l10n.youHostSubtitle(hostApp: Brand.storesHostAppName),
              onTap: () => onOpen(YouDestination.hostApp),
              end: const CatchRowEnd.opens(),
            ),
          ),
        ],
      ),
    };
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
    return CatchStack(
      key: const ValueKey<String>('you-identity'),
      gap: CatchStackGap.g16,
      children: [
        Row(
          spacing: CatchSpacing.s4,
          children: [
            CatchAvatar.system(
              size: CatchAvatarSize.xl,
              name: user.name,
              imageUrl: photo,
            ),
            Expanded(
              child: CatchStack(
                gap: CatchStackGap.g4,
                children: [
                  CatchText(user.name, variant: CatchTextVariant.pageTitle),
                  if (meta != null)
                    CatchText(
                      meta,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                ],
              ),
            ),
          ],
        ),
        if (about != null) CatchText(about, variant: CatchTextVariant.bodyLead),
        CatchText(
          instagram == null || instagram.isEmpty
              ? l10n.youPrivacyNote
              : l10n.youPrivacyNoteInstagram(handle: instagram),
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g6,
          wrap: true,
          children: [
            CatchChip.link(
              key: const ValueKey<String>('you-edit'),
              label: l10n.youEdit,
              leading: CatchIcon(CatchIcons.edit),
              onPressed: onEdit,
            ),
          ],
        ),
      ],
    );
  }
}

/// How complete the guest's profile is, as a score on a grey tile, and the
/// next few things to add. Each suggestion opens profile editing.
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
    final score = l10n.youStrengthScore(score: quality.score);
    return CatchStack(
      key: const ValueKey<String>('you-profile-strength'),
      children: [
        CatchSurface(
          padding: CatchSurfacePadding.md,
          child: CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                l10n.youStrengthTitle,
                variant: CatchTextVariant.titleRow,
              ),
              CatchText(score, variant: CatchTextVariant.displaySm),
              CatchMeter(
                value: quality.score,
                label: '${l10n.youStrengthTitle}: $score',
              ),
              CatchText(
                l10n.youStrengthDone(
                  done: quality.completedItems,
                  total: quality.totalItems,
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
        ),
        if (CatchFilled.of(quality.suggestions) case final suggestions?)
          CatchSection(
            children: [
              for (final suggestion in suggestions)
                if (suggestion.kind.copy(l10n) case (
                  :final title,
                  :final detail,
                ))
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'you-strength-${suggestion.kind.name}',
                    ),
                    title: title,
                    body: detail,
                    onTap: onEdit,
                    end: const CatchRowEnd.opens(),
                  ),
            ],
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
            date: DateFormat('d MMM').format(lastPayment.createdAt),
          )
        : state.paymentsLoaded
        ? l10n.youPaymentsNone
        : null;
    return CatchSection(
      container: CatchSectionVariant.menu,
      children: [
        for (final (destination, title, subtitle)
            in <(YouDestination, String, String?)>[
              (
                YouDestination.plans,
                l10n.youPlansTitle,
                switch ((state.upcomingCount, state.savedCount)) {
                  (null, _) => null,
                  (final upcoming?, final saved?) when saved > 0 => [
                    l10n.youPlansSubtitle(count: upcoming),
                    l10n.youPlansSavedCount(count: saved),
                  ].join(' · '),
                  (final upcoming?, _) => l10n.youPlansSubtitle(
                    count: upcoming,
                  ),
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
              (
                YouDestination.reviews,
                l10n.youReviewsTitle,
                l10n.youReviewsSubtitle,
              ),
              (YouDestination.payments, l10n.youPaymentsTitle, payments),
            ])
          CatchIndexRow(
            key: ValueKey<String>('you-row-${destination.name}'),
            title: title,
            subtitle: subtitle,
            onTap: () => onOpen(destination),
            end: const CatchRowEnd.opens(),
          ),
      ],
    );
  }
}

/// The You tab while the profile loads: its rows' shape, shimmering.
class YouSkeleton extends StatelessWidget {
  const YouSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSkeleton.content(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          Row(
            spacing: CatchSpacing.s4,
            children: [
              CatchAvatar.system(size: CatchAvatarSize.xl),
              Expanded(
                child: CatchStack(
                  gap: CatchStackGap.g4,
                  children: [
                    CatchText(
                      l10n.youProfileTitle,
                      variant: CatchTextVariant.pageTitle,
                    ),
                    CatchText(
                      l10n.youSettingsSubtitle,
                      variant: CatchTextVariant.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          CatchSection(
            container: CatchSectionVariant.menu,
            children: [
              for (final title in [
                l10n.youPlansTitle,
                l10n.youActivityTitle,
                l10n.youFormsTitle,
                l10n.youPaymentsTitle,
              ])
                CatchIndexRow(
                  title: title,
                  subtitle: l10n.youSettingsSubtitle,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
