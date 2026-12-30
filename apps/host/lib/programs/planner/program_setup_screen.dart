import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_setup_body.dart';
import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_vendor_controller.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A hotel (RbProgHotelSetup), pickup point (RbProgPickupSetup) or car
/// vendor (RbProgVendorSetup) form.
///
/// Save runs `upsertProgramHotel`, `upsertProgramPickupPoint` (both fenced
/// by the record revision when editing) or `upsertTransportVendor` (a new
/// vendor bound to this program), then goes back.
class HostProgramSetupScreen extends ConsumerStatefulWidget {
  const HostProgramSetupScreen({
    super.key,
    required this.programId,
    required this.kind,
    this.id,
  });

  final String programId;
  final HostProgramSetupKind kind;

  /// The hotel or pickup point being edited; null adds one.
  final String? id;

  @override
  ConsumerState<HostProgramSetupScreen> createState() =>
      _HostProgramSetupScreenState();
}

class _HostProgramSetupScreenState
    extends ConsumerState<HostProgramSetupScreen> {
  HostProgramSetupDraft _draft = const HostProgramSetupDraft();
  int _revision = 0;
  bool _loaded = false;
  bool _saving = false;
  final _nameFocus = FocusNode();

  @override
  void dispose() {
    _nameFocus.dispose();
    super.dispose();
  }

  void _load(HostProgramState state) {
    if (_loaded || state.status != HostProgramStatus.ready) return;
    _loaded = true;
    final detail = state.detail!;
    final id = widget.id;
    if (id == null) return;
    switch (widget.kind) {
      case HostProgramSetupKind.hotel:
        final hotel = detail.hotels.where((h) => h.hotelId == id).firstOrNull;
        if (hotel == null) return;
        _draft = HostProgramSetupDraft(
          name: hotel.name,
          address: hotel.address ?? '',
          pin: switch ((hotel.latitude, hotel.longitude)) {
            (final latitude?, final longitude?) => ProgramVenuePin(
              name: hotel.name,
              address: hotel.address,
              latitude: latitude,
              longitude: longitude,
            ),
            _ => null,
          },
          contact: hotel.receptionContact ?? '',
        );
      case HostProgramSetupKind.pickup:
        final point = detail.pickupPoints
            .where((p) => p.pickupPointId == id)
            .firstOrNull;
        if (point == null) return;
        _draft = HostProgramSetupDraft(
          name: point.label,
          pickupKind:
              HostProgramPickupKind.values
                  .where((kind) => kind.name == point.kind)
                  .firstOrNull ??
              HostProgramPickupKind.other,
          code: point.iataCode ?? '',
          terminal: point.terminal ?? '',
          meetingZone: point.meetingZone ?? '',
          instructions: point.instructions ?? '',
        );
      case HostProgramSetupKind.vendor:
        return;
    }
    _revision++;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(hostProgramControllerProvider(widget.programId));
    _load(state);
    final program = state.program;
    final vendors =
        widget.kind == HostProgramSetupKind.vendor && program != null
        ? catchAsyncStateFromAsyncValue(
            ref.watch(programVendorsStreamProvider(widget.programId)),
          )
        : null;
    final title = switch (widget.kind) {
      HostProgramSetupKind.hotel => l10n.hostProgramSetupHotel,
      HostProgramSetupKind.pickup => l10n.hostProgramSetupPickupTitle,
      HostProgramSetupKind.vendor => l10n.hostProgramSetupVendorTitle,
    };
    return CatchRoot(
      format: programFormat(program),
      child: CatchScreen(
        key: ValueKey<String>('host-programme-setup-${widget.kind.name}'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: program?.title,
          title: title,
          action: CatchTopBarAction(
            label: l10n.hostProgramSave,
            onPressed:
                _saving || !_draft.readyFor(widget.kind) || program == null
                ? null
                : () => unawaited(_save(state)),
          ),
        ),
        body: state.status == HostProgramStatus.ready
            ? HostProgramSetupBody(
                kind: widget.kind,
                draft: _draft,
                revision: _revision,
                vendors: vendors?.value,
                vendorsError: vendors?.error,
                onRetryVendors: () => ref.invalidate(
                  programVendorsStreamProvider(widget.programId),
                ),
                nameFocus: _nameFocus,
                onChanged: (draft) => setState(() => _draft = draft),
                onPickPlace: () => unawaited(_pickPlace()),
              )
            : HostProgramStateBody(
                status: state.status,
                error: state.error,
                shape: CatchSkeletonBlock.form,
                onRetry: () => ref
                    .read(hostProgramReadActionsProvider)
                    .refresh(hostProgramReads(widget.programId)),
              ),
      ),
    );
  }

  /// A hotel found on the map fills in its name and address. What the planner
  /// typed stays.
  Future<void> _pickPlace() async {
    final name = _draft.name.trim();
    final pin = await pickHostProgramPlace(
      context,
      current: _draft.pin,
      label: name.isEmpty ? null : name,
    );
    if (pin == null || !mounted) return;
    setState(() {
      _draft = _draft.copyWith(
        pin: pin,
        name: name.isEmpty ? pin.name.characters.take(140).toString() : null,
        address:
            _draft.address.trim().isEmpty ||
                _draft.address == _draft.pin?.address
            ? pin.address?.characters.take(300).toString()
            : null,
      );
      _revision++;
    });
  }

  String? _text(String value) => value.trim().isEmpty ? null : value.trim();

  Future<void> _save(HostProgramState state) async {
    final detail = state.detail;
    if (detail == null) return;
    final draft = _draft;
    final id = widget.id;
    final programId = widget.programId;
    setState(() => _saving = true);
    final saved = await runHostProgramCommand(
      context,
      programId: programId,
      reason: 'save programme ${widget.kind.name} setup',
      done: context.l10n.hostProgramSetupSaved,
      run: (controller) => switch (widget.kind) {
        HostProgramSetupKind.hotel => controller.upsertHotel(
          programId: programId,
          hotelId: id,
          expectedRevision: detail.hotels
              .where((h) => h.hotelId == id)
              .firstOrNull
              ?.revision,
          name: draft.name.trim(),
          address: _text(draft.address),
          latitude: draft.pin?.latitude,
          longitude: draft.pin?.longitude,
          receptionContact: _text(draft.contact),
        ),
        HostProgramSetupKind.pickup => controller.upsertPickupPoint(
          programId: programId,
          pickupPointId: id,
          expectedRevision: detail.pickupPoints
              .where((p) => p.pickupPointId == id)
              .firstOrNull
              ?.revision,
          kind: draft.pickupKind.name,
          label: draft.name.trim(),
          iataCode: draft.pickupKind == HostProgramPickupKind.airport
              ? _text(draft.code)?.toUpperCase()
              : null,
          terminal: _text(draft.terminal),
          meetingZone: _text(draft.meetingZone),
          instructions: _text(draft.instructions),
        ),
        HostProgramSetupKind.vendor =>
          ref
              .read(hostProgramVendorCommandsProvider.notifier)
              .addVendor(
                organizerId: detail.program.organizerId,
                programId: programId,
                name: draft.name.trim(),
                contactName: _text(draft.contact),
                phoneE164: _text(draft.phone),
              ),
      },
    );
    if (!mounted) return;
    setState(() => _saving = false);
    // The vendor list is a listener and delivers the saved vendor itself.
    if (saved && context.canPop()) context.pop();
  }
}
