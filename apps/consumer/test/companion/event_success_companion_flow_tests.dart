part of 'event_success_live_screens_test.dart';

void _registerEventSuccessCompanionFlowTests() {
  testWidgets(
    'companion screen lets checked-in attendees ask the host for help',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final firestore = FakeFirebaseFirestore();
      final start = DateTime(2026, 5, 18, 7);
      final event = buildEvent(
        startTime: start,
        endTime: start.add(const Duration(hours: 2)),
      );
      final plan = EventSuccessPlan.defaultForEvent(
        event,
        now: event.startTime,
      ).copyWith(activeStepIndex: 4);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('runner-1')),
            eventSuccessRepositoryProvider.overrideWithValue(
              EventSuccessRepository(
                firestore,
                functions: _WingmanTestFirebaseFunctions(
                  firestore,
                  requesterUid: 'runner-1',
                ),
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              ref.watch(uidProvider);
              return MaterialApp(
                theme: AppTheme.light,
                home: EventSuccessCompanionScreen(
                  onSaveCompatibilityAnswers: (_) async {},
                  event: event,
                  plan: plan,
                  userProfile: buildUser(),
                  participation: buildEventParticipation(
                    event: event,
                    uid: 'runner-1',
                    status: EventParticipationStatus.attended,
                  ),
                  wingmanRequestCandidates: [
                    buildPublicProfile(
                      uid: 'runner-2',
                      name: 'Rhea',
                      gender: Gender.woman,
                    ),
                  ],
                  now: start.add(const Duration(hours: 1)),
                  onSaveWingmanRequest: (target, note) async {
                    await EventSuccessController.wingmanRequestMutation.run(
                      ref,
                      (tx) => tx
                          .get(eventSuccessControllerProvider.notifier)
                          .saveWingmanRequest(
                            event: event,
                            target: target,
                            note: note,
                          ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Want to meet someone here?'),
        400,
        scrollable: verticalScroll(EventSuccessCompanionKeys.scrollView),
      );
      expect(find.textContaining('Only the host sees'), findsOneWidget);
      expect(find.text('Rhea'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Ask'),
        200,
        scrollable: verticalScroll(EventSuccessCompanionKeys.scrollView),
      );
      await tester.tap(find.text('Ask'));
      await pumpFeatureUi(tester);

      final request = await firestore
          .collection('eventSuccessWingmanRequests')
          .doc('event-1_runner-1')
          .get();
      expect(request.data()?['targetUid'], 'runner-2');
      expect(request.data()?['status'], 'active');
      expect(request.data()?['hostVisibleConsent'], isTrue);
      // The person asked for carries the way to take it back.
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Ask'), findsNothing);
    },
  );

  testWidgets(
    'companion filters host-help candidates to the attendee interested-in genders',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1500);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final start = DateTime(2026, 5, 18, 7);
      final event = buildEvent(
        startTime: start,
        endTime: start.add(const Duration(hours: 2)),
      );
      final plan = EventSuccessPlan.defaultForEvent(
        event,
        now: event.startTime,
      ).copyWith(activeStepIndex: 4);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: EventSuccessCompanionScreen(
              onSaveCompatibilityAnswers: (_) async {},
              event: event,
              plan: plan,
              userProfile: buildUser(
                gender: Gender.woman,
                interestedInGenders: const [Gender.man],
              ),
              participation: buildEventParticipation(
                event: event,
                uid: 'runner-1',
                status: EventParticipationStatus.attended,
              ),
              wingmanRequestCandidates: [
                buildPublicProfile(uid: 'runner-2', name: 'Arjun'),
                buildPublicProfile(
                  uid: 'runner-3',
                  name: 'Rhea',
                  gender: Gender.woman,
                ),
              ],
              now: start.add(const Duration(hours: 1)),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Want to meet someone here?'),
        400,
        scrollable: verticalScroll(EventSuccessCompanionKeys.scrollView),
      );

      expect(find.text('Arjun'), findsOneWidget);
      expect(find.text('Rhea'), findsNothing);
    },
  );

  testWidgets('companion keeps booked attendees in pre-arrival mode', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final start = DateTime(2026, 5, 18, 7);
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 1)),
    );
    final plan = _withLiveReveal(
      _withGuidedRotations(
        EventSuccessPlan.defaultForEvent(event, now: event.startTime),
      ),
    );
    final assignment = _rotationAssignment(
      event: event,
      uid: 'runner-1',
      peerUid: 'runner-2',
      now: start,
      roundCount: 1,
    );
    final completedArrivalMission = EventSuccessArrivalMission(
      id: eventSuccessArrivalMissionId(eventId: event.id, uid: 'runner-1'),
      eventId: event.id,
      organizerId: event.organizerId,
      observerUid: 'runner-1',
      targetUid: 'runner-2',
      targetDisplayName: 'Rhea',
      targetContext: 'Completed before the reveal.',
      question: 'What made the event easy to join?',
      answerOptions: const [],
      status: EventSuccessArrivalMissionStatus.completed,
      createdAt: start.subtract(const Duration(minutes: 10)),
      updatedAt: start,
      completedAt: start,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionScreen(
            onSaveCompatibilityAnswers: (_) async {},
            event: event,
            plan: plan,
            userProfile: buildUser(),
            participation: buildEventParticipation(
              event: event,
              uid: 'runner-1',
            ),
            wingmanRequestCandidates: const [],
            arrivalMission: completedArrivalMission,
            rotationAssignment: assignment,
            rotationPeerProfiles: [
              buildPublicProfile(
                uid: 'runner-2',
                name: 'Rhea',
                gender: Gender.woman,
              ),
            ],
            now: start.subtract(const Duration(hours: 1)),
          ),
        ),
      ),
    );

    expect(find.text('What to expect'), findsOneWidget);
    // The ticket is the heading: it alone names the event and the place, and
    // the plan's own name stays out of it.
    expect(find.text(event.title), findsOneWidget);
    expect(find.textContaining(event.locationName), findsOneWidget);
    expect(find.textContaining(plan.playbook.title), findsNothing);
    expect(find.text('Event guide'), findsOneWidget);
    expect(find.text('You’ll get a new partner every round.'), findsOneWidget);
    expect(find.text('Something to talk about'), findsNothing);
    expect(find.text('Things you could ask'), findsNothing);
    expect(find.text('Your partner'), findsNothing);
    expect(find.text('Waiting for the host'), findsNothing);
    expect(find.textContaining('Rhea'), findsNothing);
  });

  testWidgets('a live step is said once, under the event and its place', (
    tester,
  ) async {
    final event = EventSuccessCompanionFixtures.racketEvent;
    final plan = EventSuccessCompanionFixtures.liveStepContextPlan;
    final step = plan.playbook.runOfShow[plan.activeStepIndex];

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionScreen(
            onSaveCompatibilityAnswers: (_) async {},
            event: event,
            plan: plan,
            userProfile: buildUser(),
            participation: EventSuccessCompanionFixtures.attendedParticipation(
              event: event,
            ),
            wingmanRequestCandidates: const [],
            now: EventSuccessCompanionFixtures.racketStart.add(
              const Duration(minutes: 25),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(step.title), findsOneWidget);
    expect(find.text(step.attendeeExperience), findsOneWidget);
    expect(find.text(event.title), findsOneWidget);
    expect(find.text(event.locationName), findsOneWidget);
    expect(find.textContaining(plan.playbook.title), findsNothing);
  });

  testWidgets('a prompt leads the screen until the guest skips it', (
    tester,
  ) async {
    final event = EventSuccessCompanionFixtures.socialEvent;
    final plan = EventSuccessCompanionFixtures.socialPromptPlan;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionScreen(
            onSaveCompatibilityAnswers: (_) async {},
            event: event,
            plan: plan,
            userProfile: buildUser(),
            participation: EventSuccessCompanionFixtures.attendedParticipation(
              event: event,
            ),
            wingmanRequestCandidates: const [],
            now: event.startTime.add(const Duration(minutes: 12)),
          ),
        ),
      ),
    );
    await tester.pump();

    final prompt = plan.attendeePromptFor(event);
    expect(find.text(prompt), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('companionPromptSkip')));
    await pumpFeatureUi(tester);

    expect(find.text(prompt), findsNothing);
    expect(find.text('The host is leading this part'), findsOneWidget);
  });

  testWidgets('a typed note stays when the host moves on or a notice comes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 2400);
    addTearDown(tester.view.reset);
    final event = EventSuccessCompanionFixtures.socialEvent;
    final plan = EventSuccessCompanionFixtures.basePlan;
    Future<void> show({required int step, bool late = false}) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: EventSuccessCompanionScreen(
              onSaveCompatibilityAnswers: (_) async {},
              event: event,
              plan: plan.copyWith(activeStepIndex: step),
              userProfile: EventSuccessCompanionFixtures.viewer,
              participation:
                  EventSuccessCompanionFixtures.attendedParticipation(
                    event: event,
                  ),
              lateArrivalResolution: late
                  ? const EventSuccessLateArrivalResolution(
                      status:
                          EventSuccessLateArrivalStatus.insertedIntoOpenPair,
                      targetRoundIndex: 9,
                      assignmentDraftRevision: 1,
                      reason: 'You join from the next round.',
                    )
                  : null,
              wingmanRequestCandidates: const [],
              now: event.endTime,
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
    }

    await show(step: 3);
    // The form's other box, People I met, is one line.
    final note = find.byWidgetPredicate(
      (widget) => widget is EditableText && widget.maxLines != 1,
    );
    await tester.enterText(note, 'The coffee stop was lovely');
    for (final (step, late) in [(4, false), (4, true), (4, false)]) {
      await show(step: step, late: late);
      expect(
        find.text('You join from the next round.'),
        findsNWidgets(late ? 1 : 0),
      );
      expect(
        tester.widget<EditableText>(note).controller.text,
        'The coffee stop was lovely',
      );
    }
  });

  testWidgets('the reveal counts down by the clock and then shows', (
    tester,
  ) async {
    final event = EventSuccessCompanionFixtures.racketEvent;
    final plan = EventSuccessCompanionFixtures.revealCountingDownPlan;
    var now = plan.revealStartedAt!.add(const Duration(seconds: 2));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionScreen(
            onSaveCompatibilityAnswers: (_) async {},
            event: event,
            plan: plan,
            userProfile: EventSuccessCompanionFixtures.viewer,
            participation: EventSuccessCompanionFixtures.attendedParticipation(
              event: event,
            ),
            standings: EventSuccessCompanionFixtures.racketStandings,
            wingmanRequestCandidates: const [],
            now: now,
            clock: () => now,
          ),
        ),
      ),
    );
    await tester.pump();
    int seconds() => tester
        .widget<EventSuccessCountdownIndicator>(
          find.byType(EventSuccessCountdownIndicator),
        )
        .seconds;
    final first = seconds();

    now = now.add(const Duration(seconds: 3));
    await tester.pump(CatchMotion.liveRevealClockTick);
    expect(seconds(), first - 3);

    now = plan.revealEndsAt!;
    await tester.pump(CatchMotion.liveRevealClockTick);
    expect(find.byType(EventSuccessCountdownIndicator), findsNothing);
    expect(find.byType(EventSuccessAttendeeRevealSurface), findsOneWidget);
  });

  testWidgets('companion screen shows assigned First Hello mission', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final start = DateTime(2026, 5, 18, 19);
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
    );
    final plan = EventSuccessPlan.defaultForEvent(event, now: event.startTime)
        .copyWith(
          selectedModuleIds: [
            EventSuccessModuleCatalog.checkIn.id,
            EventSuccessModuleCatalog.firstHelloCheckIn.id,
            EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
          ],
        );
    final mission = EventSuccessArrivalMission(
      id: eventSuccessArrivalMissionId(eventId: event.id, uid: 'runner-1'),
      eventId: event.id,
      organizerId: event.organizerId,
      observerUid: 'runner-1',
      targetUid: 'runner-2',
      targetDisplayName: 'Arjun',
      targetContext: 'Look for Arjun near the host table.',
      question: 'Ask what kind of partner makes an event feel easy to join.',
      answerOptions: const [
        EventSuccessArrivalMissionAnswerOption(
          id: 'warm_intro',
          label: 'Warm intro',
        ),
        EventSuccessArrivalMissionAnswerOption(
          id: 'playful_energy',
          label: 'Playful energy',
        ),
      ],
      status: EventSuccessArrivalMissionStatus.active,
      createdAt: start.subtract(const Duration(minutes: 1)),
      updatedAt: start.subtract(const Duration(minutes: 1)),
    );
    EventSuccessArrivalMission? completedMission;
    String? completedAnswerId;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionScreen(
            onSaveCompatibilityAnswers: (_) async {},
            event: event,
            plan: plan,
            userProfile: buildUser(),
            participation: buildEventParticipation(
              event: event,
              uid: 'runner-1',
            ),
            wingmanRequestCandidates: const [],
            arrivalMission: mission,
            now: start.subtract(const Duration(minutes: 5)),
            onCompleteArrivalMission: (mission, answerId) async {
              completedMission = mission;
              completedAnswerId = answerId;
            },
          ),
        ),
      ),
    );

    // The person leads; the line that only announced them is gone.
    expect(find.text('Say hello to check in'), findsNothing);
    expect(find.text('Find Arjun'), findsOneWidget);
    expect(
      find.text('Ask what kind of partner makes an event feel easy to join.'),
      findsOneWidget,
    );
    expect(find.textContaining('Question 1 of'), findsNothing);

    await tester.tap(find.text('Playful energy'));
    await tester.pump();
    await tester.tap(find.widgetWithText(CatchButton, 'Check in'));
    await tester.pump();

    expect(completedMission, same(mission));
    expect(completedAnswerId, 'playful_energy');
  });

  testWidgets('companion screen can start First Hello before mission exists', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final start = DateTime(2026, 5, 18, 19);
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
    );
    final plan = EventSuccessPlan.defaultForEvent(event, now: event.startTime)
        .copyWith(
          selectedModuleIds: [
            EventSuccessModuleCatalog.checkIn.id,
            EventSuccessModuleCatalog.firstHelloCheckIn.id,
          ],
        );
    var startCalls = 0;
    var skipCalls = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionScreen(
            onSaveCompatibilityAnswers: (_) async {},
            event: event,
            plan: plan,
            userProfile: buildUser(),
            participation: buildEventParticipation(
              event: event,
              uid: 'runner-1',
            ),
            wingmanRequestCandidates: const [],
            now: start.subtract(const Duration(minutes: 5)),
            onStartArrivalMission: () async => startCalls++,
            onSkipArrivalMission: () => skipCalls++,
          ),
        ),
      ),
    );

    expect(find.text('Say hello to check in'), findsOneWidget);
    expect(find.textContaining('Question 1 of'), findsNothing);

    await tester.tap(find.widgetWithText(CatchButton, 'Start First Hello'));
    await tester.pump();
    await tester.tap(find.widgetWithText(CatchButton, 'Check in without it'));
    await tester.pump();

    expect(startCalls, 1);
    expect(skipCalls, 1);
  });

  testWidgets('companion screen saves compatibility questionnaire answers', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final firestore = FakeFirebaseFirestore();
    final start = DateTime(2026, 5, 18, 7);
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
    );
    final plan = EventSuccessPlan.defaultForEvent(event, now: event.startTime)
        .copyWith(
          selectedModuleIds: [
            EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
          ],
          compatibilityAffectsRanking: true,
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          eventSuccessRepositoryProvider.overrideWithValue(
            EventSuccessRepository(firestore),
          ),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            ref.watch(uidProvider);
            return MaterialApp(
              theme: AppTheme.light,
              home: EventSuccessCompanionScreen(
                event: event,
                plan: plan,
                userProfile: buildUser(),
                participation: buildEventParticipation(
                  event: event,
                  uid: 'runner-1',
                ),
                wingmanRequestCandidates: const [],
                now: start.add(const Duration(minutes: 30)),
                onSaveCompatibilityAnswers: (answerIds) async {
                  await EventSuccessController.compatibilityResponseMutation
                      .run(
                        ref,
                        (tx) => tx
                            .get(eventSuccessControllerProvider.notifier)
                            .saveCompatibilityResponse(
                              event: event,
                              answerIds: answerIds,
                              questionnaireConfig: plan.questionnaireConfig,
                            ),
                      );
                },
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('eventSuccessCompanionStage')),
      findsOneWidget,
    );
    expect(find.textContaining('Question 1 of '), findsOneWidget);
    // Who can see the answers, and what they change, is said once.
    expect(find.textContaining('who you’re paired with'), findsOneWidget);

    await tester.tap(find.text('Playful competition'));
    await tester.pump();
    await _goToLastQuestion(tester);
    await tester.tap(find.text('Save answers'));
    await pumpFeatureUi(tester);

    final saved = await firestore
        .collection('eventSuccessCompatibilityResponses')
        .doc('event-1_runner-1')
        .get();
    expect(saved.data()?['answerIds'], ['event_energy_playful_competition']);
  });

  testWidgets('companion route shows unanswered questionnaire after check-in', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final firestore = FakeFirebaseFirestore();
    final start = DateTime.now().add(const Duration(minutes: 20));
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
    );
    final plan = EventSuccessPlan.defaultForEvent(event, now: event.startTime)
        .copyWith(
          selectedModuleIds: [
            EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
          ],
          compatibilityAffectsRanking: true,
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          watchEventProvider(
            event.id,
          ).overrideWith((ref) => Stream.value(event)),
          watchUserProfileProvider.overrideWith(
            (ref) => Stream.value(buildUser()),
          ),
          watchEventParticipationProvider(event.id, 'runner-1').overrideWith(
            (ref) => Stream.value(
              buildEventParticipation(
                event: event,
                uid: 'runner-1',
                status: EventParticipationStatus.attended,
              ),
            ),
          ),
          watchEventSuccessPlanProvider(
            event.id,
          ).overrideWith((ref) => Stream.value(plan)),
          eventSuccessRepositoryProvider.overrideWithValue(
            EventSuccessRepository(firestore),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionRouteScreen(
            eventId: event.id,
            initialEvent: event,
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.textContaining('Question 1 of '), findsOneWidget);
    // Who can see the answers, and what they change, is said once.
    expect(find.textContaining('who you’re paired with'), findsOneWidget);
    expect(find.text('The host is leading this part'), findsNothing);
  });

  // The second question set is one whose answers the default set does not
  // know: Save has to turn on for it, and keep its answer.
  for (final (name, config, answer, answerId) in const [
    (
      'the default questions',
      EventSuccessQuestionnaireConfig.defaultTemplate(),
      'Playful competition',
      'event_energy_playful_competition',
    ),
    (
      'another question set',
      EventSuccessQuestionnaireConfig(
        templateId: EventSuccessQuestionnairePackLibrary.intentionalId,
      ),
      'Slowly',
      'intentional_pace_slow',
    ),
  ]) {
    testWidgets('companion route saves the answers to $name', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final firestore = FakeFirebaseFirestore();
      final start = DateTime.now().add(const Duration(minutes: 20));
      final event = buildEvent(
        startTime: start,
        endTime: start.add(const Duration(hours: 2)),
      );
      final plan = EventSuccessPlan.defaultForEvent(event, now: event.startTime)
          .copyWith(
            selectedModuleIds: [
              EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
            ],
            questionnaireConfig: config,
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('runner-1')),
            // Nobody else is here; the list would load for ever without this.
            wingmanRequestCandidatesProvider.overrideWith(
              (ref, _) async => const [],
            ),
            watchEventProvider(
              event.id,
            ).overrideWith((ref) => Stream.value(event)),
            watchUserProfileProvider.overrideWith(
              (ref) => Stream.value(buildUser()),
            ),
            watchEventParticipationProvider(event.id, 'runner-1').overrideWith(
              (ref) => Stream.value(
                buildEventParticipation(
                  event: event,
                  uid: 'runner-1',
                  status: EventParticipationStatus.attended,
                ),
              ),
            ),
            watchEventSuccessPlanProvider(
              event.id,
            ).overrideWith((ref) => Stream.value(plan)),
            eventSuccessRepositoryProvider.overrideWithValue(
              EventSuccessRepository(firestore),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: EventSuccessCompanionRouteScreen(
              eventId: event.id,
              initialEvent: event,
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);

      await tester.tap(find.text(answer));
      await pumpFeatureUi(tester);
      await _goToLastQuestion(tester);
      await tester.tap(find.text('Save answers'));
      await pumpFeatureUi(tester);

      final saved = await firestore
          .collection('eventSuccessCompatibilityResponses')
          .doc('${event.id}_runner-1')
          .get();
      expect(saved.data()?['answerIds'], [answerId]);
    });
  }

  testWidgets('companion route refreshes when event clock crosses end time', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final firestore = FakeFirebaseFirestore();
    final clock = StreamController<DateTime>();
    addTearDown(clock.close);
    final start = DateTime(2026, 5, 18, 7);
    var now = start;
    void tick(Duration sinceStart) => clock.add(now = start.add(sinceStart));
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 1)),
    );
    final plan = EventSuccessPlan.defaultForEvent(event, now: event.startTime);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          watchEventProvider(
            event.id,
          ).overrideWith((ref) => Stream.value(event)),
          watchUserProfileProvider.overrideWith(
            (ref) => Stream.value(buildUser()),
          ),
          watchEventParticipationProvider(event.id, 'runner-1').overrideWith(
            (ref) => Stream.value(
              buildEventParticipation(
                event: event,
                uid: 'runner-1',
                status: EventParticipationStatus.attended,
              ),
            ),
          ),
          watchEventSuccessPlanProvider(
            event.id,
          ).overrideWith((ref) => Stream.value(plan)),
          appClockProvider.overrideWithValue(AppClock.custom(() => now)),
          eventSuccessCompanionClockProvider.overrideWith(
            (ref) => clock.stream,
          ),
          eventSuccessRepositoryProvider.overrideWithValue(
            EventSuccessRepository(firestore),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionRouteScreen(
            eventId: event.id,
            initialEvent: event,
          ),
        ),
      ),
    );

    tick(const Duration(minutes: 30));
    await tester.pump();
    await tester.pump();
    expect(find.text('First messages you could send'), findsNothing);

    tick(const Duration(hours: 2));
    await tester.pump();
    await tester.pump();
    expect(find.text('First messages you could send'), findsOneWidget);
    expect(find.textContaining('compare routes'), findsOneWidget);
  });

  testWidgets(
    'companion route keeps its bar and loads in the shape of a moment',
    (tester) async {
      final event = buildEvent(id: 'event-loading-companion');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(const AsyncData<String?>('runner-1')),
            watchEventProvider(
              event.id,
            ).overrideWithValue(const AsyncLoading<Event?>()),
            watchUserProfileProvider.overrideWithValue(AsyncData(buildUser())),
            watchEventParticipationProvider(
              event.id,
              'runner-1',
            ).overrideWithValue(
              AsyncData<EventParticipation?>(
                buildEventParticipation(
                  event: event,
                  uid: 'runner-1',
                  status: EventParticipationStatus.attended,
                ),
              ),
            ),
            watchEventSuccessPlanProvider(event.id).overrideWithValue(
              AsyncData(
                EventSuccessPlan.defaultForEvent(event, now: event.startTime),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: EventSuccessCompanionRouteScreen(eventId: event.id),
          ),
        ),
      );

      await tester.pump();

      expect(find.byType(CatchScreen), findsOneWidget);
      expect(find.text('Event guide'), findsOneWidget);
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );

  testWidgets('companion route shows loading while uid resolves', (
    tester,
  ) async {
    final event = buildEvent(id: 'event-uid-loading-companion');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(const AsyncLoading<String?>()),
          watchEventProvider(
            event.id,
          ).overrideWithValue(AsyncData<Event?>(event)),
          watchEventSuccessPlanProvider(event.id).overrideWithValue(
            AsyncData(
              EventSuccessPlan.defaultForEvent(event, now: event.startTime),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionRouteScreen(eventId: event.id),
        ),
      ),
    );

    await tester.pump();

    expect(find.text(event.title), findsOneWidget);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.text('Sign in to see this'), findsNothing);
  });

  testWidgets('companion route shows auth errors before signed-out copy', (
    tester,
  ) async {
    final event = buildEvent(id: 'event-uid-error-companion');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(
            AsyncError<String?>(Exception('auth failed'), StackTrace.empty),
          ),
          watchEventProvider(
            event.id,
          ).overrideWithValue(AsyncData<Event?>(event)),
          watchEventSuccessPlanProvider(event.id).overrideWithValue(
            AsyncData(
              EventSuccessPlan.defaultForEvent(event, now: event.startTime),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: EventSuccessCompanionRouteScreen(eventId: event.id),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('Your event guide didn’t load'), findsOneWidget);
    expect(find.text('Sign in to see this'), findsNothing);
  });
}

/// Goes past the questions the test does not answer: Save sits on the last.
Future<void> _goToLastQuestion(WidgetTester tester) async {
  while (find.text('Next').evaluate().isNotEmpty) {
    await tester.tap(find.text('Next'));
    await pumpFeatureUi(tester);
  }
}
