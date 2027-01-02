part of 'host_operational_roster_section.dart';

extension _HostOperationalRosterActions on _HostOperationalRosterBodyState {
  static const _rosterIntakeJournal = HostRosterIntakeDraftJournal();

  bool get _listBusy => _busy.any((action) => action.onList);

  /// Marks [action] as running; false while it already runs, or while another
  /// one changes the list.
  bool _start(HostGuestIntakeAction action) {
    if (_busy.contains(action) || action.onList && _listBusy) return false;
    _setLocalState(() {
      _busy.add(action);
      _failure = null;
    });
    return true;
  }

  void _stop(HostGuestIntakeAction action) {
    if (mounted) _setLocalState(() => _busy.remove(action));
  }

  void _fail(HostGuestIntakeAction action, Object error) {
    if (!mounted) return;
    _setLocalState(() => _failure = (action: action, error: error));
  }

  /// The booking source's listener, for an event that books on a site this app
  /// knows. Any other list comes in through the rows above it. A setup whose
  /// connection view is missing or incomplete shows the error state.
  AsyncValue<HostProviderSetup>? _watchProviderSetup() {
    if (widget.bookingProvider
        case null ||
            ExternalBookingProvider.catchPlatform ||
            ExternalBookingProvider.generic) {
      return null;
    }
    final provider = hostProviderSetupProvider(
      widget.organizerId,
      widget.eventId,
    );
    ref.listen(provider, (previous, next) {
      if (next case AsyncError(
        :final error,
        :final stackTrace,
      ) when previous is! AsyncError) {
        app_ops.logAppError(
          error,
          stackTrace: stackTrace,
          context: const app_ops.AppErrorContext(
            operation: app_ops.AppOperation.ui,
            action: 'load organizer booking provider setup',
            resource: 'host_provider_setup',
          ),
          logError: ref.read(errorLoggerProvider),
        );
      }
    });
    return switch (ref.watch(provider)) {
      AsyncData(:final value)
          when value.sourceCoverage != HostProviderSetupCoverage.complete =>
        AsyncError(
          HostProviderSetupUnavailable(value.sourceCoverage),
          StackTrace.current,
        ),
      final setup => setup,
    };
  }

  /// Restarts the provider setup listener from the error state, which shows
  /// for a failed listener and for a connection view that is not complete.
  void _retryProviderSetup() => ref.invalidate(
    hostProviderSetupProvider(widget.organizerId, widget.eventId),
  );

  Future<void> _connectLuma() async {
    if (_busy.contains(HostGuestIntakeAction.connecting)) return;
    final input = await showCatchBottomSheet<HostLumaConnectionInput>(
      context: context,
      builder: (context) => HostLumaConnectionSheet(
        organizerId: widget.organizerId,
        eventId: widget.eventId,
        controller: ref.read(hostOperationalRosterControllerProvider),
      ),
    );
    if (input == null || !mounted) return;
    if (!_start(HostGuestIntakeAction.connecting)) return;
    try {
      final controller = ref.read(hostOperationalRosterControllerProvider);
      final (:organizerId, :eventId) = widget.scope;
      await _bookingSiteChanges.run(
        () => controller.connectLuma(
          organizerId: organizerId,
          eventId: eventId,
          externalEventId: input.externalEventId,
          apiKey: input.apiKey,
        ),
        action: HostGuestIntakeAction.connecting,
      );
      if (!mounted) return;
      showCatchNotice(
        context,
        context.l10n.hostsOperationalRosterProviderConnected,
      );
    } catch (error) {
      _fail(HostGuestIntakeAction.connecting, error);
    } finally {
      _stop(HostGuestIntakeAction.connecting);
    }
  }

  Future<void> _syncProvider() async {
    if (!_start(HostGuestIntakeAction.syncing)) return;
    final operationId = _providerSyncOperationId ??=
        _newProviderSyncOperationId();
    try {
      final controller = ref.read(hostOperationalRosterControllerProvider);
      final (:organizerId, :eventId) = widget.scope;
      late final HostProviderSyncResult result;
      await _bookingSiteChanges.run(
        () async => result = await controller.syncProvider(
          organizerId: organizerId,
          eventId: eventId,
          clientOperationId: operationId,
        ),
        action: HostGuestIntakeAction.syncing,
      );
      _providerSyncOperationId = null;
      if (!mounted) return;
      showCatchNotice(
        context,
        context.l10n.hostsOperationalRosterProviderSyncSuccess(
          created: result.createdCount,
          updated: result.updatedCount,
          skipped: result.skippedCount,
        ),
      );
    } catch (error) {
      _fail(HostGuestIntakeAction.syncing, error);
    } finally {
      _stop(HostGuestIntakeAction.syncing);
    }
  }

  Future<void> _disconnectProvider() async {
    final connection = ref
        .read(hostProviderSetupProvider(widget.organizerId, widget.eventId))
        .asData
        ?.value
        .mappedConnection;
    if (connection == null ||
        _busy.contains(HostGuestIntakeAction.disconnecting)) {
      return;
    }
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: context.l10n.hostsOperationalRosterProviderDisconnectTitle,
      message: context.l10n.hostsOperationalRosterProviderDisconnectBody,
      confirmLabel: context.l10n.hostsOperationalRosterProviderDisconnect,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    if (!_start(HostGuestIntakeAction.disconnecting)) return;
    try {
      final controller = ref.read(hostOperationalRosterControllerProvider);
      final (:organizerId, :eventId) = widget.scope;
      await _bookingSiteChanges.run(
        () => controller.disconnectProvider(
          organizerId: organizerId,
          eventId: eventId,
          connectionId: connection.connectionId,
        ),
        action: HostGuestIntakeAction.disconnecting,
      );
    } catch (error) {
      _fail(HostGuestIntakeAction.disconnecting, error);
    } finally {
      _stop(HostGuestIntakeAction.disconnecting);
    }
  }

  Future<void> _pickRoster() async {
    if (_listBusy) return;
    final operation = ++_importGeneration;
    final eventId = widget.eventId;
    final organizerId = widget.organizerId;
    final accountId = ref.read(uidProvider).asData?.value;
    if (accountId == null) return;
    bool sameScope() =>
        mounted &&
        _importGeneration == operation &&
        widget.eventId == eventId &&
        widget.organizerId == organizerId &&
        ref.read(uidProvider).asData?.value == accountId;
    _start(HostGuestIntakeAction.importing);
    try {
      // The file goes to guests.import-list as it is: the server reads it
      // and holds its rows in the review session the review sheet opens
      // (owner decision on #2061, question 6).
      final controller = ref.read(hostOperationalRosterControllerProvider);
      final file = await controller.pickGuestListFile();
      if (file == null || !sameScope() || !mounted) return;
      final idempotencyKey = newGuestListImportKey();
      Future<GuestListImportPreview> preview({
        Map<HostRosterField, int?>? mapping,
        GuestListFallbackRevenue? fallbackRevenue,
      }) {
        if (!sameScope()) throw StateError('Host event scope changed.');
        return controller.previewGuestList(
          eventId: eventId,
          file: file,
          idempotencyKey: idempotencyKey,
          mapping: mapping,
          fallbackRevenue: fallbackRevenue,
        );
      }

      final first = await preview();
      if (!sameScope() || !mounted) return;
      final chosen = await showHostGuestListColumns(
        context,
        initial: first,
        repreview: (mapping, fallbackRevenue) =>
            preview(mapping: mapping, fallbackRevenue: fallbackRevenue),
        suggestedRevenueAmountMinor: widget.suggestedRevenueAmountMinor,
        defaultRevenueCurrency: widget.revenueCurrency,
      );
      final sessionId = chosen?.sessionId;
      if (sessionId == null || !sameScope() || !mounted) return;
      final initial = await controller.resumeRosterIntake(sessionId);
      if (!sameScope() || !mounted) return;
      await _rosterIntakeJournal.save(
        userId: accountId,
        organizerId: organizerId,
        eventId: eventId,
        sessionId: initial.sessionId,
      );
      if (!sameScope() || !mounted) return;
      _setLocalState(() => _savedRosterIntakeSessionId = initial.sessionId);
      final applied = await _reviewRosterIntake(initial, sameScope: sameScope);
      if (applied == null || !sameScope() || !mounted) return;
      await _completeRosterIntake(
        eventId: eventId,
        organizerId: organizerId,
        accountId: accountId,
        applied: applied,
      );
    } catch (error) {
      if (sameScope()) _fail(HostGuestIntakeAction.importing, error);
    } finally {
      if (operation == _importGeneration) {
        _stop(HostGuestIntakeAction.importing);
      }
    }
  }

  Future<void> _loadRosterIntakeDraft() async {
    final eventId = widget.eventId;
    final organizerId = widget.organizerId;
    final accountId = ref.read(uidProvider).asData?.value;
    if (accountId == null) return;
    // A draft saved on this device first; otherwise one waiting on the
    // server, such as a guest list forwarded by email or WhatsApp.
    var sessionId = await _rosterIntakeJournal.load(
      userId: accountId,
      organizerId: organizerId,
      eventId: eventId,
    );
    if (sessionId == null) {
      try {
        sessionId = await ref
            .read(hostOperationalRosterControllerProvider)
            .latestRosterIntakeInReview(eventId: eventId);
      } on Object {
        // Resume stays hidden; importing a file still works.
        sessionId = null;
      }
    }
    if (!mounted ||
        widget.eventId != eventId ||
        widget.organizerId != organizerId ||
        ref.read(uidProvider).asData?.value != accountId) {
      return;
    }
    _setLocalState(() => _savedRosterIntakeSessionId = sessionId);
  }

  Future<void> _resumeRosterIntake() async {
    final sessionId = _savedRosterIntakeSessionId;
    final eventId = widget.eventId;
    final organizerId = widget.organizerId;
    final accountId = ref.read(uidProvider).asData?.value;
    if (sessionId == null || accountId == null || _listBusy) return;
    final operation = ++_importGeneration;
    bool sameScope() =>
        mounted &&
        _importGeneration == operation &&
        widget.eventId == eventId &&
        widget.organizerId == organizerId &&
        ref.read(uidProvider).asData?.value == accountId;
    _start(HostGuestIntakeAction.resuming);
    try {
      final review = await ref
          .read(hostOperationalRosterControllerProvider)
          .resumeRosterIntake(sessionId);
      if (!sameScope() || !mounted) return;
      final applied = await _reviewRosterIntake(review, sameScope: sameScope);
      if (applied == null || !sameScope() || !mounted) return;
      await _completeRosterIntake(
        eventId: eventId,
        organizerId: organizerId,
        accountId: accountId,
        applied: applied,
      );
    } catch (error) {
      if (sameScope()) _fail(HostGuestIntakeAction.resuming, error);
    } finally {
      if (operation == _importGeneration) {
        _stop(HostGuestIntakeAction.resuming);
      }
    }
  }

  Future<HostRosterIntakeReview?> _reviewRosterIntake(
    HostRosterIntakeReview initial, {
    required bool Function() sameScope,
  }) => showHostRosterIntakeReview(
    context,
    review: initial,
    scopeRevision: _rosterIntakeScopeRevision,
    onSetExcluded: (review, rowIds) {
      if (!sameScope()) throw StateError('Host event scope changed.');
      return ref
          .read(hostOperationalRosterControllerProvider)
          .setRosterIntakeExcludedRows(review, rowIds);
    },
    onApply: (review) {
      if (!sameScope()) throw StateError('Host event scope changed.');
      return ref
          .read(hostOperationalRosterControllerProvider)
          .applyRosterIntake(review, organizerId: widget.organizerId);
    },
  );

  Future<void> _completeRosterIntake({
    required String eventId,
    required String organizerId,
    required String accountId,
    required HostRosterIntakeReview applied,
  }) async {
    await _showAppliedRosterReceipt(eventId: eventId, review: applied);
    await _rosterIntakeJournal.clear(
      userId: accountId,
      organizerId: organizerId,
      eventId: eventId,
      sessionId: applied.sessionId,
    );
    if (mounted && widget.eventId == eventId) {
      _setLocalState(() => _savedRosterIntakeSessionId = null);
    }
  }

  Future<void> _showAppliedRosterReceipt({
    required String eventId,
    required HostRosterIntakeReview review,
  }) async {
    final result = review.result;
    if (result == null || !mounted || widget.eventId != eventId) return;
    await showCatchBottomSheet<void>(
      context: context,
      builder: (context) => HostGuestListSavedSheet(
        fileName: review.fileName,
        added: result.createdCount,
        changed: result.updatedCount,
        leftOut: review.excludedRowIds.length,
      ),
    );
  }

  /// Adds one guest by hand. Opens again with what was typed and the [problem]
  /// (the server's code, or the error) when the guest could not be added.
  Future<void> _showManualGuest({
    EventAttendeeImportRow? typed,
    Object? problem,
  }) async {
    if (_listBusy) return;
    final scopeGeneration = _importGeneration;
    final eventId = widget.eventId;
    final organizerId = widget.organizerId;
    final accountId = ref.read(uidProvider).asData?.value;
    if (accountId == null) return;
    final row = await showCatchBottomSheet<EventAttendeeImportRow>(
      context: context,
      builder: (context) =>
          HostManualAttendeeSheet(typed: typed, problem: problem),
    );
    if (row == null ||
        !mounted ||
        _importGeneration != scopeGeneration ||
        widget.eventId != eventId ||
        widget.organizerId != organizerId ||
        ref.read(uidProvider).asData?.value != accountId) {
      return;
    }
    final operation = ++_importGeneration;
    _start(HostGuestIntakeAction.addingGuest);
    Object? refused;
    try {
      refused = await _importRows(
        generation: operation,
        eventId: eventId,
        organizerId: organizerId,
        accountId: accountId,
        fileName: 'manual-entry',
        format: EventAttendeeImportFormat.manual,
        rows: [row],
      );
    } catch (error) {
      // The sheet opens again with what was typed and says why.
      refused = error;
    } finally {
      if (operation == _importGeneration) {
        _stop(HostGuestIntakeAction.addingGuest);
      }
    }
    if (refused != null && mounted && operation == _importGeneration) {
      await _showManualGuest(typed: row, problem: refused);
    }
  }

  Future<void> _showRosterHandoff() async {
    if (!_start(HostGuestIntakeAction.forwarding)) return;
    try {
      final instructions = await ref
          .read(hostOperationalRosterControllerProvider)
          .createRosterHandoff(eventId: widget.eventId);
      if (!mounted) return;
      await showCatchBottomSheet<void>(
        context: context,
        builder: (context) => HostRosterHandoffSheet(
          instructions: instructions,
          onCopy: (value) =>
              ref.read(clipboardControllerProvider).copyText(value),
        ),
      );
      // What was forwarded meanwhile can be checked from here.
      if (mounted) unawaited(_loadRosterIntakeDraft());
    } catch (error) {
      _fail(HostGuestIntakeAction.forwarding, error);
    } finally {
      _stop(HostGuestIntakeAction.forwarding);
    }
  }

  /// Adds [rows]; returns the code of the first one that was refused.
  Future<String?> _importRows({
    required int generation,
    required String eventId,
    required String organizerId,
    required String accountId,
    required String fileName,
    required EventAttendeeImportFormat format,
    required List<EventAttendeeImportRow> rows,
  }) async {
    bool sameScope() =>
        mounted &&
        _importGeneration == generation &&
        widget.eventId == eventId &&
        widget.organizerId == organizerId &&
        ref.read(uidProvider).asData?.value == accountId;
    if (!sameScope()) return null;
    final importKey = format == EventAttendeeImportFormat.manual
        ? _newImportKey()
        : hostRosterImportKey(format: format, rows: rows, fileName: fileName);
    final result = await ref
        .read(hostOperationalRosterControllerProvider)
        .importAttendees(
          eventId: eventId,
          importKey: importKey,
          fileName: fileName,
          format: format,
          rows: rows,
        );
    if (!sameScope() || !mounted) return null;
    if (result.errors.isNotEmpty) return result.errors.first.code;
    showCatchNotice(
      context,
      context.l10n.hostsOperationalRosterManualAdded(
        name: rows.first.displayName,
      ),
    );
    return null;
  }
}
