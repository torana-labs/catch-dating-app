part of 'catch_primitives_test.dart';

void _registerCatchPrimitivesCompositionTests() {
  testWidgets('CatchCodeInputRow renders handoff cells and active caret', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const CatchCodeInputRow(length: 4, value: '12', active: 3, height: 72),
      ),
    );

    final tokens = CatchTokens.of(
      tester.element(find.byType(CatchCodeInputRow)),
    );
    final activeCellFinder = find.byKey(const ValueKey('code_digit_3'));
    final activeContainerFinder = find.descendant(
      of: activeCellFinder,
      matching: find.byType(AnimatedContainer),
    );
    final activeCell = tester.widget<AnimatedContainer>(activeContainerFinder);
    final decoration = activeCell.decoration! as BoxDecoration;
    final border = decoration.border! as Border;

    expect(find.byType(CatchCodeInputRow), findsOneWidget);
    expect(find.byType(CatchCodeDigitSurface), findsNWidgets(4));
    expect(find.byType(CatchCodeCaretIndicator), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('code_digit_3'))).height,
      72,
    );
    expect(decoration.color, tokens.surface);
    expect(
      decoration.borderRadius,
      BorderRadius.circular(CatchRadius.interactiveTile),
    );
    expect(border.top.color, tokens.ink);
    expect(border.top.width, 1.5);
    expect(
      find.descendant(
        of: find.byType(CatchCodeInputRow),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SizedBox && widget.width == CatchLayout.otpDigitGap,
        ),
      ),
      findsNWidgets(3),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('code_digit_3')),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SizedBox &&
              widget.width == CatchLayout.otpCaretWidth &&
              widget.height == CatchLayout.otpCaretHeight,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('CatchRangeInput hides tick marks while preserving divisions', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        CatchRangeInput(
          values: const RangeValues(18, 60),
          min: 18,
          max: 60,
          divisions: 42,
          minLabel: '18',
          maxLabel: '60+',
          onChanged: (_) {},
        ),
      ),
    );

    final theme = tester.widget<SliderTheme>(
      find.ancestor(
        of: find.byType(RangeSlider),
        matching: find.byType(SliderTheme),
      ),
    );
    final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));

    expect(theme.data.inactiveTickMarkColor, Colors.transparent);
    expect(slider.divisions, 42);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('60+'), findsOneWidget);
  });

  testWidgets('CatchStepper formats and clamps numeric changes', (
    tester,
  ) async {
    num value = 170;

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) => CatchStepper(
            value: value,
            min: 169,
            max: 171,
            decreaseSemanticLabel: 'Decrease height',
            increaseSemanticLabel: 'Increase height',
            valueLabelBuilder: (next) => '${next.round()} cm',
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );

    expect(find.text('170 cm'), findsOneWidget);

    await tester.tap(findByTooltip('Increase height'));
    await tester.pump();
    expect(find.text('171 cm'), findsOneWidget);

    final disabledIncrease = tester.widget<CatchStepperRepeatButton>(
      find.widgetWithIcon(CatchStepperRepeatButton, CatchIcons.add),
    );
    expect(disabledIncrease.enabled, isFalse);

    await tester.tap(findByTooltip('Decrease height'));
    await tester.pump();
    expect(find.text('170 cm'), findsOneWidget);
  });

  testWidgets('standalone controls preserve their canonical target heights', (
    tester,
  ) async {
    CityOption? selected;

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CatchField<CityOption>.select(
                copy: catchFieldCopy(AppLocalizationsEn()),
                key: const Key('control-select-menu'),
                title: 'City',
                values: defaultCityOptions,
                value: selected,
                itemLabelBuilder: (city) => city.label,
                hintText: 'Select city',
                showLabel: false,
                onChanged: (value) => selected = value,
              ),
              CatchField.input(
                copy: catchFieldCopy(AppLocalizationsEn()),
                key: const Key('control-text-input'),
                title: 'Name',
                labelMode: CatchFieldLabelTextMode.hidden,
              ),
              const SizedBox(height: 12),
              CatchStepper(
                decreaseSemanticLabel: 'Decrease',
                increaseSemanticLabel: 'Increase',
                key: const Key('control-number-stepper'),
                value: 60,
                min: 30,
                max: 120,
                valueLabelBuilder: (value) => '${value.round()} min',
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    // Without its label a select is still the text input's box.
    expect(
      tester.getSize(find.byKey(const Key('control-select-menu'))).height,
      tester.getSize(find.byKey(const Key('control-text-input'))).height,
    );
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byKey(const Key('control-select-menu')),
              matching: find.byKey(const ValueKey('catch-field-input-box')),
            ),
          )
          .height,
      CatchFieldTokens.boxMinHeight,
    );
    expect(
      tester.getSize(find.byKey(const Key('control-number-stepper'))).height,
      CatchStepperRepeatButton.hitExtent,
    );
  });

  testWidgets('CatchChip.removable uses one whole-chip removal action', (
    tester,
  ) async {
    var removals = 0;

    await tester.pumpWidget(
      _wrap(CatchChip.removable(label: 'Easy', onRemove: () => removals += 1)),
    );

    final chipFinder = find.byType(CatchChip);
    final tokens = CatchTokens.of(tester.element(chipFinder));
    final container = tester.widget<AnimatedContainer>(
      find.descendant(of: chipFinder, matching: find.byType(AnimatedContainer)),
    );
    final decoration = container.decoration as BoxDecoration;
    final foregroundDecoration =
        container.foregroundDecoration as BoxDecoration;

    expect(decoration.color, tokens.surface);
    final restingBorder = CatchBorder.interactive(
      tokens,
      CatchInteractiveBorderState.resting,
    );
    expect(foregroundDecoration.border?.top.color, restingBorder.color);
    expect(foregroundDecoration.border?.top.width, restingBorder.width);
    expect(find.byIcon(CatchIcons.close), findsOneWidget);

    await tester.tap(find.text('Easy'));
    await tester.pump();
    expect(removals, 1);

    await tester.tap(find.byIcon(CatchIcons.close));
    await tester.pump();
    expect(removals, 2);
  });

  testWidgets('CatchFieldLabelText renders optional badge leaf', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        CatchFieldLabelText(
          copy: catchFieldLabelTextCopy(AppLocalizationsEn()),
          label: 'Instagram',
          mode: CatchFieldLabelTextMode.optional,
        ),
      ),
    );

    expect(find.text('Instagram'), findsOneWidget);
    expect(find.byType(CatchBadge), findsOneWidget);
    expect(find.text('Optional'), findsOneWidget);
  });

  testWidgets('CatchChoiceInput composes public option items', (tester) async {
    var selected = 'all';

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) => CatchChoiceInput<String>.segmented(
            selected: selected,
            onChanged: (value) => setState(() => selected = value),
            options: const [
              CatchOption(value: 'all', label: 'All'),
              CatchOption(value: 'saved', label: 'Saved'),
              CatchOption(value: 'nearby', label: 'Nearby'),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(CatchChoiceButton<String>), findsNWidgets(3));
    await tester.tap(find.text('Saved'));
    await tester.pump();
    expect(selected, 'saved');
  });

  testWidgets('CatchChoiceInput keeps option labels on a stable axis', (
    tester,
  ) async {
    var selected = 'first';

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) => CatchChoiceInput<String>.segmented(
            selected: selected,
            onChanged: (value) => setState(() => selected = value),
            options: const [
              CatchOption(value: 'first', label: 'First'),
              CatchOption(value: 'second', label: 'Second'),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.getTopLeft(find.text('First')).dy,
      closeTo(tester.getTopLeft(find.text('Second')).dy, 0.1),
    );

    await tester.tap(find.text('Second'));
    await tester.pump(CatchMotion.fast);

    expect(
      tester.getTopLeft(find.text('First')).dy,
      closeTo(tester.getTopLeft(find.text('Second')).dy, 0.1),
    );
  });

  testWidgets('CatchChoiceButton renders mono uppercase label and tap', (
    tester,
  ) async {
    var tapped = false;

    await tester.pumpWidget(
      _wrap(
        CatchChoiceButton<String>(
          option: const CatchOption(value: 'mine', label: 'Mine'),
          selected: true,
          selectedRule: Colors.black,
          variant: CatchChoiceInputVariant.mono,
          onTap: () => tapped = true,
        ),
      ),
    );

    expect(find.text('Mine'), findsOneWidget);
    await tester.tap(find.text('Mine'));
    expect(tapped, isTrue);
  });

  testWidgets('CatchChoiceInput single select keeps a selected chip selected', (
    tester,
  ) async {
    Set<CityOption> selected = {cityOptionByName('indore')!};

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) => CatchChoiceInput<CityOption>.form(
            copy: catchFieldLabelTextCopy(AppLocalizationsEn()),
            label: 'City',
            values: defaultCityOptions.take(10).toList(),
            selected: selected,
            onChanged: (next) => setState(() => selected = next),
            mode: CatchChipMode.single,
            itemLabelBuilder: (value) => value.label,
          ),
        ),
      ),
    );

    await tester.tap(find.text(cityLabel('indore')));
    await tester.pump();

    expect(selected, {cityOptionByName('indore')!});
  });

  testWidgets(
    'CatchChoiceInput optional single select clears a selected chip when enabled',
    (tester) async {
      Set<CityOption> selected = {cityOptionByName('indore')!};

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => CatchChoiceInput<CityOption>.form(
              copy: catchFieldLabelTextCopy(AppLocalizationsEn()),
              label: 'City',
              values: defaultCityOptions.take(10).toList(),
              selected: selected,
              isOptional: true,
              onChanged: (next) => setState(() => selected = next),
              mode: CatchChipMode.single,
              itemLabelBuilder: (value) => value.label,
              allowEmptySelection: true,
            ),
          ),
        ),
      );

      await tester.tap(find.text(cityLabel('indore')));
      await tester.pump();

      expect(selected, isEmpty);
    },
  );

  testWidgets(
    'CatchChoiceInput single select keeps chips inactive when selected is empty',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          CatchChoiceInput<CityOption>.form(
            copy: catchFieldLabelTextCopy(AppLocalizationsEn()),
            label: 'City',
            values: defaultCityOptions.take(10).toList(),
            selected: const {},
            onChanged: (_) {},
            mode: CatchChipMode.single,
            itemLabelBuilder: (value) => value.label,
          ),
        ),
      );

      final firstChip = find.widgetWithText(
        CatchChip,
        defaultCityOptions.first.label,
      );
      expect(_chipSelected(tester, firstChip), isFalse);
    },
  );

  testWidgets(
    'CatchChoiceInput multi select marks selected chips with a check',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          CatchChoiceInput<CityOption>.form(
            copy: catchFieldLabelTextCopy(AppLocalizationsEn()),
            label: 'Cities',
            values: [cityOptionByName('mumbai')!, cityOptionByName('delhi')!],
            selected: {cityOptionByName('mumbai')!},
            onChanged: (_) {},
            mode: CatchChipMode.multiple,
            itemLabelBuilder: (value) => value.label,
          ),
        ),
      );

      final selectedChip = find.widgetWithText(CatchChip, cityLabel('mumbai'));
      final unselectedChip = find.widgetWithText(CatchChip, cityLabel('delhi'));

      expect(_chipSelected(tester, selectedChip), isTrue);
      expect(_chipSelected(tester, unselectedChip), isFalse);
      // A selected chip shows by its fill, with no tick.
      expect(find.byIcon(CatchIcons.check), findsNothing);
    },
  );

  testWidgets(
    'CatchChoiceInput required multi select keeps the last chip selected',
    (tester) async {
      Set<CityOption> selected = {cityOptionByName('mumbai')!};

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => CatchChoiceInput<CityOption>.form(
              copy: catchFieldLabelTextCopy(AppLocalizationsEn()),
              label: 'Cities',
              values: defaultCityOptions.take(2).toList(),
              selected: selected,
              onChanged: (next) => setState(() => selected = next),
              mode: CatchChipMode.multiple,
              itemLabelBuilder: (value) => value.label,
            ),
          ),
        ),
      );

      await tester.tap(find.text(cityLabel('mumbai')));
      await tester.pump();

      expect(selected, {cityOptionByName('mumbai')!});
    },
  );

  testWidgets('CatchBadge renders status tones and typed typography', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Wrap(
          children: [
            const CatchBadge(label: 'pending'),
            const CatchBadge(label: 'paid', tone: CatchBadgeTone.success),
            const CatchBadge.live(label: 'live - 6h left'),
            CatchBadge(
              label: 'reward',
              tone: CatchBadgeTone.gold,
              icon: CatchIcons.rating,
            ),
            CatchBadge(
              label: 'checked in',
              size: CatchBadgeSize.action,
              accentColor: Colors.deepPurple,
              icon: CatchIcons.check,
            ),
          ],
        ),
      ),
    );

    expect(find.text('pending'), findsOneWidget);
    expect(find.text('paid'), findsOneWidget);
    expect(find.text('live - 6h left'), findsOneWidget);
    expect(find.text('reward'), findsOneWidget);
    expect(find.text('checked in'), findsOneWidget);
    expect(
      tester.getSize(find.widgetWithText(CatchBadge, 'checked in')).height,
      33,
    );
    expect(find.byIcon(CatchIcons.check), findsOneWidget);
  });

  testWidgets('CatchAvatar composes obscured initials fallback renderers', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const CatchAvatar(size: 48, name: 'Private guest', obscured: true)),
    );

    expect(find.text('PG'), findsOneWidget);
    expect(find.byType(CatchAvatarViewport), findsNWidgets(2));
    expect(
      tester
          .widgetList<CatchAvatarViewport>(find.byType(CatchAvatarViewport))
          .where(
            (viewport) => viewport.mode == CatchAvatarViewportMode.obscured,
          ),
      hasLength(1),
    );
    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.byType(CatchAvatarInitialsSurface), findsOneWidget);
  });

  testWidgets('CatchAvatar keeps its initials when a supplied logo fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const CatchAvatar(
          size: 48,
          name: 'Sea Face Social',
          imageUrl: 'assets/fixtures/does-not-exist.png',
          initials: 'SF',
        ),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.byType(CatchAvatarInitialsSurface), findsOneWidget);
    expect(find.text('SF'), findsOneWidget);
  });

  testWidgets('CatchAvatarRow renders initials and overflow', (tester) async {
    await tester.pumpWidget(
      _wrap(
        CatchAvatarRow(
          countLabelBuilder: (count) => '+$count',
          items: const [CatchPersonAvatarItem(name: 'Asha Shah')],
          totalCount: 4,
          size: 42,
          limit: 3,
        ),
      ),
    );

    expect(find.text('AS'), findsOneWidget);
    expect(find.byType(CatchAvatar), findsNWidgets(2));
    expect(find.byType(CatchAvatarInitialsSurface), findsOneWidget);
    expect(find.text('+3'), findsOneWidget);
  });

  testWidgets('ActivityMapPin draws its label on the activity format colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const ActivityMapPin(
          activityKind: ActivityKind.socialRun,
          selected: true,
          label: 'Social run · Wed',
        ),
      ),
    );

    expect(find.text('Social run · Wed'), findsOneWidget);
    expect(
      tester.widget<CatchMapMarker>(find.byType(CatchMapMarker)).format,
      CatchFormat.run,
    );
    // The old teardrop glyph is gone.
    expect(find.byIcon(CatchIcons.location), findsNothing);
  });

  testWidgets('CatchDistanceOverlay renders tappable map radius label', (
    tester,
  ) async {
    var taps = 0;

    await tester.pumpWidget(
      _wrap(CatchDistanceOverlay(label: 'WITHIN 3 KM', onTap: () => taps++)),
    );

    expect(find.text('WITHIN 3 KM'), findsOneWidget);

    await tester.tap(find.text('WITHIN 3 KM'));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('CatchDistanceOverlay is reusable over native maps', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        CatchDistanceOverlay.label(
          label: 'Within 5 km · tap to change',
          onTap: () => taps += 1,
        ),
      ),
    );

    expect(find.text('Within 5 km · tap to change'), findsOneWidget);
    await tester.tap(find.text('Within 5 km · tap to change'));
    expect(taps, 1);
  });

  testWidgets('CatchNetworkImage composes branded fallback renderer', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const SizedBox.square(
          dimension: 48,
          child: CatchNetworkImage('assets/branding/not-found.png'),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CatchImageFallbackSurface), findsOneWidget);
    expect(find.byIcon(CatchIcons.photo), findsOneWidget);
  });
}
