import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRoot,
  path: '[Core primitives]/Foundations',
)
Widget catchRootContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchRoot',
    contractId: 'catch.root',
    states: const [
      'day-compact',
      'day-medium',
      'day-expanded',
      'night-compact',
      'night-medium',
      'night-expanded',
      'auto',
      'format',
    ],
    children: [
      for (final theme in CatchThemeMode.values)
        for (final size in CatchWindowSize.values)
          WidgetbookContractStateCard(
            label: '${theme.name}-${size.name}',
            child: CatchRoot(
              theme: theme,
              size: size,
              child: const _RootReadout(),
            ),
          ),
      const WidgetbookContractStateCard(
        label: 'auto',
        description:
            "Follows the phone's dark-mode setting and measures "
            'its own width.',
        child: CatchRoot(child: _RootReadout()),
      ),
      const WidgetbookContractStateCard(
        label: 'format',
        child: CatchRoot(format: CatchFormat.dinner, child: _RootReadout()),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRootScope,
  path: '[Core primitives]/Foundations',
)
Widget catchRootScopeContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchRootScope',
    contractId: 'catch.root.scope',
    states: ['read'],
    children: [
      WidgetbookContractStateCard(
        label: 'read',
        description:
            'What a component reads: theme, size class, ground, format, '
            'register and reduced motion.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          size: CatchWindowSize.medium,
          format: CatchFormat.games,
          register: CatchRegister.quiet,
          child: _RootReadout(),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchCopyScope,
  path: '[Core primitives]/Foundations',
)
Widget catchCopyScopeContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchCopyScope',
    contractId: 'catch.root.copy_scope',
    states: const ['scoped', 'unscoped'],
    children: [
      WidgetbookContractStateCard(
        label: 'scoped',
        description: "Both fields say the scope's words.",
        child: CatchCopyScope(
          copy: CatchCopy(
            field: CatchCopy.english.field,
            search: CatchSearchFieldCopy(
              searchLabel: 'Rechercher',
              clearTooltip: (label) => 'Effacer $label',
              filterLabel: 'Filtrer',
              filterCountLabel: (count) => 'Filtrer, $count',
            ),
            datePicker: CatchCopy.english.datePicker,
            timePicker: CatchCopy.english.timePicker,
            cancel: 'Annuler',
            confirm: 'Confirmer',
            stepDone: 'Fait',
            stepNow: 'Maintenant',
            stepNext: 'Ensuite',
            fewer: CatchCopy.english.fewer,
            more: CatchCopy.english.more,
            noMatches: CatchCopy.english.noMatches,
            duration: CatchCopy.english.duration,
            noName: CatchCopy.english.noName,
            date: CatchCopy.english.date,
            chooseOne: 'Choisir',
            chooseDate: 'Choisir une date',
            chooseTime: 'Choisir une heure',
            chooseSeveral: 'Choisir',
            keepOne: CatchCopy.english.keepOne,
            pickUpTo: CatchCopy.english.pickUpTo,
            outsideLimits: CatchCopy.english.outsideLimits,
          ),
          child: CatchStack(
            children: [
              const CatchSearchField(),
              CatchSearchField(onFilter: () {}),
            ],
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'unscoped',
        description: 'Plain English, so a test or a story needs no setup.',
        child: CatchSearchField(),
      ),
    ],
  );
}

/// What the root publishes, in its own ground, ink and type.
class _RootReadout extends StatelessWidget {
  const _RootReadout();

  @override
  Widget build(BuildContext context) {
    final scope = CatchRootScope.of(context);
    return CatchSurface(
      block: CatchSurfaceBlock.plain,
      padding: CatchSurfacePadding.md,
      child: CatchStack(
        gap: CatchStackGap.g6,
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            align: CatchStackAlign.center,
            gap: CatchStackGap.g8,
            children: [
              CatchIcon(CatchIcons.event),
              CatchText(
                [
                  scope.theme.name,
                  scope.sizeClass.name,
                  scope.ground.name,
                  ?scope.format?.name,
                ].join(' · '),
              ),
            ],
          ),
          const CatchText('Page title', variant: CatchTextVariant.pageTitle),
        ],
      ),
    );
  }
}
