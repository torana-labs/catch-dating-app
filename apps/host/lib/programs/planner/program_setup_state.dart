import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:flutter/foundation.dart';

/// Which setup page: a hotel, a pickup point or a car vendor.
enum HostProgramSetupKind { hotel, pickup, vendor }

/// The pickup point kinds `upsertProgramPickupPoint` takes.
enum HostProgramPickupKind { airport, railway, venue, other }

/// What a setup page has typed so far. One shape holds all three: a hotel
/// uses name, address and contact; a pickup point uses kind, name, code,
/// terminal, meeting zone and instructions; a vendor uses name, contact and
/// phone.
@immutable
class HostProgramSetupDraft {
  const HostProgramSetupDraft({
    this.name = '',
    this.address = '',
    this.contact = '',
    this.phone = '',
    this.pickupKind = HostProgramPickupKind.airport,
    this.code = '',
    this.terminal = '',
    this.meetingZone = '',
    this.instructions = '',
  });

  final String name;
  final String address;
  final String contact;
  final String phone;
  final HostProgramPickupKind pickupKind;
  final String code;
  final String terminal;
  final String meetingZone;
  final String instructions;

  /// An airport's code is empty or three letters, as in IDR.
  bool get codeReady =>
      pickupKind != HostProgramPickupKind.airport ||
      code.trim().isEmpty ||
      RegExp(r'^[A-Za-z]{3}$').hasMatch(code.trim());

  bool get ready =>
      name.trim().isNotEmpty && codeReady && programPhoneReady(phone);

  HostProgramSetupDraft copyWith({
    String? name,
    String? address,
    String? contact,
    String? phone,
    HostProgramPickupKind? pickupKind,
    String? code,
    String? terminal,
    String? meetingZone,
    String? instructions,
  }) => HostProgramSetupDraft(
    name: name ?? this.name,
    address: address ?? this.address,
    contact: contact ?? this.contact,
    phone: phone ?? this.phone,
    pickupKind: pickupKind ?? this.pickupKind,
    code: code ?? this.code,
    terminal: terminal ?? this.terminal,
    meetingZone: meetingZone ?? this.meetingZone,
    instructions: instructions ?? this.instructions,
  );
}
