// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'event_attendee.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$EventAttendee {

@JsonKey(includeToJson: false) String get id; String get eventId; String get organizerId; String get displayName; String get searchName; EventAttendeeSource get source; EventAttendeeStatus get status; String? get linkedUid; String? get phoneE164; String? get email; String? get externalReference;/// Where the team has put their request to join; null while it is still
/// to sort, once it is answered, or in a pile this build does not know.
@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) EventRequestPile? get requestPile; String? get arrivalGroup; String? get ticketType;/// Places this row holds at the door; rows without one hold one.
 int get partySize; int? get revenueAmountMinor; String? get revenueCurrency;@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) EventAttendeeRevenueSource? get revenueSource; EventAttendeeRevenueAllocation? get revenueAllocation; String? get revenueOrderReference; int? get revenueOrderAmountMinor; String? get importId; String? get sourceRowId; ExternalBookingProvider? get provider; String? get providerConnectionId; String? get providerGuestId;@NullableTimestampConverter() DateTime? get providerSyncedAt; int get providerDataRevision;@TimestampConverter() DateTime get createdAt;@TimestampConverter() DateTime get updatedAt;@NullableTimestampConverter() DateTime? get registeredAt;@NullableTimestampConverter() DateTime? get waitlistedAt;@NullableTimestampConverter() DateTime? get checkedInAt;@NullableTimestampConverter() DateTime? get cancelledAt; String? get checkedInBy;@NullableTimestampConverter() DateTime? get linkedAt; int get attendanceRevision; EventAttendeeStatus? get preCheckInStatus; EventSuccessAccountabilityResolution? get accountabilityResolution;@NullableTimestampConverter() DateTime? get accountabilityResolvedForCheckInAt;@NullableTimestampConverter() DateTime? get accountabilityResolvedAt; String? get accountabilityResolvedBy;
/// Create a copy of EventAttendee
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EventAttendeeCopyWith<EventAttendee> get copyWith => _$EventAttendeeCopyWithImpl<EventAttendee>(this as EventAttendee, _$identity);

  /// Serializes this EventAttendee to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as EventAttendee;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EventAttendee&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.eventId, _this.eventId) || other.eventId == _this.eventId)&&(identical(other.organizerId, _this.organizerId) || other.organizerId == _this.organizerId)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.searchName, _this.searchName) || other.searchName == _this.searchName)&&(identical(other.source, _this.source) || other.source == _this.source)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.linkedUid, _this.linkedUid) || other.linkedUid == _this.linkedUid)&&(identical(other.phoneE164, _this.phoneE164) || other.phoneE164 == _this.phoneE164)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.externalReference, _this.externalReference) || other.externalReference == _this.externalReference)&&(identical(other.requestPile, _this.requestPile) || other.requestPile == _this.requestPile)&&(identical(other.arrivalGroup, _this.arrivalGroup) || other.arrivalGroup == _this.arrivalGroup)&&(identical(other.ticketType, _this.ticketType) || other.ticketType == _this.ticketType)&&(identical(other.partySize, _this.partySize) || other.partySize == _this.partySize)&&(identical(other.revenueAmountMinor, _this.revenueAmountMinor) || other.revenueAmountMinor == _this.revenueAmountMinor)&&(identical(other.revenueCurrency, _this.revenueCurrency) || other.revenueCurrency == _this.revenueCurrency)&&(identical(other.revenueSource, _this.revenueSource) || other.revenueSource == _this.revenueSource)&&(identical(other.revenueAllocation, _this.revenueAllocation) || other.revenueAllocation == _this.revenueAllocation)&&(identical(other.revenueOrderReference, _this.revenueOrderReference) || other.revenueOrderReference == _this.revenueOrderReference)&&(identical(other.revenueOrderAmountMinor, _this.revenueOrderAmountMinor) || other.revenueOrderAmountMinor == _this.revenueOrderAmountMinor)&&(identical(other.importId, _this.importId) || other.importId == _this.importId)&&(identical(other.sourceRowId, _this.sourceRowId) || other.sourceRowId == _this.sourceRowId)&&(identical(other.provider, _this.provider) || other.provider == _this.provider)&&(identical(other.providerConnectionId, _this.providerConnectionId) || other.providerConnectionId == _this.providerConnectionId)&&(identical(other.providerGuestId, _this.providerGuestId) || other.providerGuestId == _this.providerGuestId)&&(identical(other.providerSyncedAt, _this.providerSyncedAt) || other.providerSyncedAt == _this.providerSyncedAt)&&(identical(other.providerDataRevision, _this.providerDataRevision) || other.providerDataRevision == _this.providerDataRevision)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.registeredAt, _this.registeredAt) || other.registeredAt == _this.registeredAt)&&(identical(other.waitlistedAt, _this.waitlistedAt) || other.waitlistedAt == _this.waitlistedAt)&&(identical(other.checkedInAt, _this.checkedInAt) || other.checkedInAt == _this.checkedInAt)&&(identical(other.cancelledAt, _this.cancelledAt) || other.cancelledAt == _this.cancelledAt)&&(identical(other.checkedInBy, _this.checkedInBy) || other.checkedInBy == _this.checkedInBy)&&(identical(other.linkedAt, _this.linkedAt) || other.linkedAt == _this.linkedAt)&&(identical(other.attendanceRevision, _this.attendanceRevision) || other.attendanceRevision == _this.attendanceRevision)&&(identical(other.preCheckInStatus, _this.preCheckInStatus) || other.preCheckInStatus == _this.preCheckInStatus)&&(identical(other.accountabilityResolution, _this.accountabilityResolution) || other.accountabilityResolution == _this.accountabilityResolution)&&(identical(other.accountabilityResolvedForCheckInAt, _this.accountabilityResolvedForCheckInAt) || other.accountabilityResolvedForCheckInAt == _this.accountabilityResolvedForCheckInAt)&&(identical(other.accountabilityResolvedAt, _this.accountabilityResolvedAt) || other.accountabilityResolvedAt == _this.accountabilityResolvedAt)&&(identical(other.accountabilityResolvedBy, _this.accountabilityResolvedBy) || other.accountabilityResolvedBy == _this.accountabilityResolvedBy));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as EventAttendee;
  return Object.hashAll([runtimeType,_this.id,_this.eventId,_this.organizerId,_this.displayName,_this.searchName,_this.source,_this.status,_this.linkedUid,_this.phoneE164,_this.email,_this.externalReference,_this.requestPile,_this.arrivalGroup,_this.ticketType,_this.partySize,_this.revenueAmountMinor,_this.revenueCurrency,_this.revenueSource,_this.revenueAllocation,_this.revenueOrderReference,_this.revenueOrderAmountMinor,_this.importId,_this.sourceRowId,_this.provider,_this.providerConnectionId,_this.providerGuestId,_this.providerSyncedAt,_this.providerDataRevision,_this.createdAt,_this.updatedAt,_this.registeredAt,_this.waitlistedAt,_this.checkedInAt,_this.cancelledAt,_this.checkedInBy,_this.linkedAt,_this.attendanceRevision,_this.preCheckInStatus,_this.accountabilityResolution,_this.accountabilityResolvedForCheckInAt,_this.accountabilityResolvedAt,_this.accountabilityResolvedBy]);
}

@override
String toString() {
  final _this = this as EventAttendee;
  return 'EventAttendee(id: ${_this.id}, eventId: ${_this.eventId}, organizerId: ${_this.organizerId}, displayName: ${_this.displayName}, searchName: ${_this.searchName}, source: ${_this.source}, status: ${_this.status}, linkedUid: ${_this.linkedUid}, phoneE164: ${_this.phoneE164}, email: ${_this.email}, externalReference: ${_this.externalReference}, requestPile: ${_this.requestPile}, arrivalGroup: ${_this.arrivalGroup}, ticketType: ${_this.ticketType}, partySize: ${_this.partySize}, revenueAmountMinor: ${_this.revenueAmountMinor}, revenueCurrency: ${_this.revenueCurrency}, revenueSource: ${_this.revenueSource}, revenueAllocation: ${_this.revenueAllocation}, revenueOrderReference: ${_this.revenueOrderReference}, revenueOrderAmountMinor: ${_this.revenueOrderAmountMinor}, importId: ${_this.importId}, sourceRowId: ${_this.sourceRowId}, provider: ${_this.provider}, providerConnectionId: ${_this.providerConnectionId}, providerGuestId: ${_this.providerGuestId}, providerSyncedAt: ${_this.providerSyncedAt}, providerDataRevision: ${_this.providerDataRevision}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt}, registeredAt: ${_this.registeredAt}, waitlistedAt: ${_this.waitlistedAt}, checkedInAt: ${_this.checkedInAt}, cancelledAt: ${_this.cancelledAt}, checkedInBy: ${_this.checkedInBy}, linkedAt: ${_this.linkedAt}, attendanceRevision: ${_this.attendanceRevision}, preCheckInStatus: ${_this.preCheckInStatus}, accountabilityResolution: ${_this.accountabilityResolution}, accountabilityResolvedForCheckInAt: ${_this.accountabilityResolvedForCheckInAt}, accountabilityResolvedAt: ${_this.accountabilityResolvedAt}, accountabilityResolvedBy: ${_this.accountabilityResolvedBy})';
}


}

/// @nodoc
abstract mixin class $EventAttendeeCopyWith<$Res>  {
  factory $EventAttendeeCopyWith(EventAttendee value, $Res Function(EventAttendee) _then) = _$EventAttendeeCopyWithImpl;
@useResult
$Res call({
@JsonKey(includeToJson: false) String id, String eventId, String organizerId, String displayName, String searchName, EventAttendeeSource source, EventAttendeeStatus status, String? linkedUid, String? phoneE164, String? email, String? externalReference,@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) EventRequestPile? requestPile, String? arrivalGroup, String? ticketType, int partySize, int? revenueAmountMinor, String? revenueCurrency,@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) EventAttendeeRevenueSource? revenueSource, EventAttendeeRevenueAllocation? revenueAllocation, String? revenueOrderReference, int? revenueOrderAmountMinor, String? importId, String? sourceRowId, ExternalBookingProvider? provider, String? providerConnectionId, String? providerGuestId,@NullableTimestampConverter() DateTime? providerSyncedAt, int providerDataRevision,@TimestampConverter() DateTime createdAt,@TimestampConverter() DateTime updatedAt,@NullableTimestampConverter() DateTime? registeredAt,@NullableTimestampConverter() DateTime? waitlistedAt,@NullableTimestampConverter() DateTime? checkedInAt,@NullableTimestampConverter() DateTime? cancelledAt, String? checkedInBy,@NullableTimestampConverter() DateTime? linkedAt, int attendanceRevision, EventAttendeeStatus? preCheckInStatus, EventSuccessAccountabilityResolution? accountabilityResolution,@NullableTimestampConverter() DateTime? accountabilityResolvedForCheckInAt,@NullableTimestampConverter() DateTime? accountabilityResolvedAt, String? accountabilityResolvedBy
});




}
/// @nodoc
class _$EventAttendeeCopyWithImpl<$Res>
    implements $EventAttendeeCopyWith<$Res> {
  _$EventAttendeeCopyWithImpl(this._self, this._then);

  final EventAttendee _self;
  final $Res Function(EventAttendee) _then;

/// Create a copy of EventAttendee
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? eventId = null,Object? organizerId = null,Object? displayName = null,Object? searchName = null,Object? source = null,Object? status = null,Object? linkedUid = freezed,Object? phoneE164 = freezed,Object? email = freezed,Object? externalReference = freezed,Object? requestPile = freezed,Object? arrivalGroup = freezed,Object? ticketType = freezed,Object? partySize = null,Object? revenueAmountMinor = freezed,Object? revenueCurrency = freezed,Object? revenueSource = freezed,Object? revenueAllocation = freezed,Object? revenueOrderReference = freezed,Object? revenueOrderAmountMinor = freezed,Object? importId = freezed,Object? sourceRowId = freezed,Object? provider = freezed,Object? providerConnectionId = freezed,Object? providerGuestId = freezed,Object? providerSyncedAt = freezed,Object? providerDataRevision = null,Object? createdAt = null,Object? updatedAt = null,Object? registeredAt = freezed,Object? waitlistedAt = freezed,Object? checkedInAt = freezed,Object? cancelledAt = freezed,Object? checkedInBy = freezed,Object? linkedAt = freezed,Object? attendanceRevision = null,Object? preCheckInStatus = freezed,Object? accountabilityResolution = freezed,Object? accountabilityResolvedForCheckInAt = freezed,Object? accountabilityResolvedAt = freezed,Object? accountabilityResolvedBy = freezed,}) {
  return _then(EventAttendee(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,eventId: null == eventId ? _self.eventId : eventId // ignore: cast_nullable_to_non_nullable
as String,organizerId: null == organizerId ? _self.organizerId : organizerId // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,searchName: null == searchName ? _self.searchName : searchName // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as EventAttendeeSource,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as EventAttendeeStatus,linkedUid: freezed == linkedUid ? _self.linkedUid : linkedUid // ignore: cast_nullable_to_non_nullable
as String?,phoneE164: freezed == phoneE164 ? _self.phoneE164 : phoneE164 // ignore: cast_nullable_to_non_nullable
as String?,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,externalReference: freezed == externalReference ? _self.externalReference : externalReference // ignore: cast_nullable_to_non_nullable
as String?,requestPile: freezed == requestPile ? _self.requestPile : requestPile // ignore: cast_nullable_to_non_nullable
as EventRequestPile?,arrivalGroup: freezed == arrivalGroup ? _self.arrivalGroup : arrivalGroup // ignore: cast_nullable_to_non_nullable
as String?,ticketType: freezed == ticketType ? _self.ticketType : ticketType // ignore: cast_nullable_to_non_nullable
as String?,partySize: null == partySize ? _self.partySize : partySize // ignore: cast_nullable_to_non_nullable
as int,revenueAmountMinor: freezed == revenueAmountMinor ? _self.revenueAmountMinor : revenueAmountMinor // ignore: cast_nullable_to_non_nullable
as int?,revenueCurrency: freezed == revenueCurrency ? _self.revenueCurrency : revenueCurrency // ignore: cast_nullable_to_non_nullable
as String?,revenueSource: freezed == revenueSource ? _self.revenueSource : revenueSource // ignore: cast_nullable_to_non_nullable
as EventAttendeeRevenueSource?,revenueAllocation: freezed == revenueAllocation ? _self.revenueAllocation : revenueAllocation // ignore: cast_nullable_to_non_nullable
as EventAttendeeRevenueAllocation?,revenueOrderReference: freezed == revenueOrderReference ? _self.revenueOrderReference : revenueOrderReference // ignore: cast_nullable_to_non_nullable
as String?,revenueOrderAmountMinor: freezed == revenueOrderAmountMinor ? _self.revenueOrderAmountMinor : revenueOrderAmountMinor // ignore: cast_nullable_to_non_nullable
as int?,importId: freezed == importId ? _self.importId : importId // ignore: cast_nullable_to_non_nullable
as String?,sourceRowId: freezed == sourceRowId ? _self.sourceRowId : sourceRowId // ignore: cast_nullable_to_non_nullable
as String?,provider: freezed == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as ExternalBookingProvider?,providerConnectionId: freezed == providerConnectionId ? _self.providerConnectionId : providerConnectionId // ignore: cast_nullable_to_non_nullable
as String?,providerGuestId: freezed == providerGuestId ? _self.providerGuestId : providerGuestId // ignore: cast_nullable_to_non_nullable
as String?,providerSyncedAt: freezed == providerSyncedAt ? _self.providerSyncedAt : providerSyncedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,providerDataRevision: null == providerDataRevision ? _self.providerDataRevision : providerDataRevision // ignore: cast_nullable_to_non_nullable
as int,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,registeredAt: freezed == registeredAt ? _self.registeredAt : registeredAt // ignore: cast_nullable_to_non_nullable
as DateTime?,waitlistedAt: freezed == waitlistedAt ? _self.waitlistedAt : waitlistedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,checkedInAt: freezed == checkedInAt ? _self.checkedInAt : checkedInAt // ignore: cast_nullable_to_non_nullable
as DateTime?,cancelledAt: freezed == cancelledAt ? _self.cancelledAt : cancelledAt // ignore: cast_nullable_to_non_nullable
as DateTime?,checkedInBy: freezed == checkedInBy ? _self.checkedInBy : checkedInBy // ignore: cast_nullable_to_non_nullable
as String?,linkedAt: freezed == linkedAt ? _self.linkedAt : linkedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,attendanceRevision: null == attendanceRevision ? _self.attendanceRevision : attendanceRevision // ignore: cast_nullable_to_non_nullable
as int,preCheckInStatus: freezed == preCheckInStatus ? _self.preCheckInStatus : preCheckInStatus // ignore: cast_nullable_to_non_nullable
as EventAttendeeStatus?,accountabilityResolution: freezed == accountabilityResolution ? _self.accountabilityResolution : accountabilityResolution // ignore: cast_nullable_to_non_nullable
as EventSuccessAccountabilityResolution?,accountabilityResolvedForCheckInAt: freezed == accountabilityResolvedForCheckInAt ? _self.accountabilityResolvedForCheckInAt : accountabilityResolvedForCheckInAt // ignore: cast_nullable_to_non_nullable
as DateTime?,accountabilityResolvedAt: freezed == accountabilityResolvedAt ? _self.accountabilityResolvedAt : accountabilityResolvedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,accountabilityResolvedBy: freezed == accountabilityResolvedBy ? _self.accountabilityResolvedBy : accountabilityResolvedBy // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [EventAttendee].
extension EventAttendeePatterns on EventAttendee {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EventAttendee value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EventAttendee() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EventAttendee value)  $default,){
final _that = this;
switch (_that) {
case _EventAttendee():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EventAttendee value)?  $default,){
final _that = this;
switch (_that) {
case _EventAttendee() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(includeToJson: false)  String id,  String eventId,  String organizerId,  String displayName,  String searchName,  EventAttendeeSource source,  EventAttendeeStatus status,  String? linkedUid,  String? phoneE164,  String? email,  String? externalReference, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  EventRequestPile? requestPile,  String? arrivalGroup,  String? ticketType,  int partySize,  int? revenueAmountMinor,  String? revenueCurrency, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  EventAttendeeRevenueSource? revenueSource,  EventAttendeeRevenueAllocation? revenueAllocation,  String? revenueOrderReference,  int? revenueOrderAmountMinor,  String? importId,  String? sourceRowId,  ExternalBookingProvider? provider,  String? providerConnectionId,  String? providerGuestId, @NullableTimestampConverter()  DateTime? providerSyncedAt,  int providerDataRevision, @TimestampConverter()  DateTime createdAt, @TimestampConverter()  DateTime updatedAt, @NullableTimestampConverter()  DateTime? registeredAt, @NullableTimestampConverter()  DateTime? waitlistedAt, @NullableTimestampConverter()  DateTime? checkedInAt, @NullableTimestampConverter()  DateTime? cancelledAt,  String? checkedInBy, @NullableTimestampConverter()  DateTime? linkedAt,  int attendanceRevision,  EventAttendeeStatus? preCheckInStatus,  EventSuccessAccountabilityResolution? accountabilityResolution, @NullableTimestampConverter()  DateTime? accountabilityResolvedForCheckInAt, @NullableTimestampConverter()  DateTime? accountabilityResolvedAt,  String? accountabilityResolvedBy)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EventAttendee() when $default != null:
return $default(_that.id,_that.eventId,_that.organizerId,_that.displayName,_that.searchName,_that.source,_that.status,_that.linkedUid,_that.phoneE164,_that.email,_that.externalReference,_that.requestPile,_that.arrivalGroup,_that.ticketType,_that.partySize,_that.revenueAmountMinor,_that.revenueCurrency,_that.revenueSource,_that.revenueAllocation,_that.revenueOrderReference,_that.revenueOrderAmountMinor,_that.importId,_that.sourceRowId,_that.provider,_that.providerConnectionId,_that.providerGuestId,_that.providerSyncedAt,_that.providerDataRevision,_that.createdAt,_that.updatedAt,_that.registeredAt,_that.waitlistedAt,_that.checkedInAt,_that.cancelledAt,_that.checkedInBy,_that.linkedAt,_that.attendanceRevision,_that.preCheckInStatus,_that.accountabilityResolution,_that.accountabilityResolvedForCheckInAt,_that.accountabilityResolvedAt,_that.accountabilityResolvedBy);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(includeToJson: false)  String id,  String eventId,  String organizerId,  String displayName,  String searchName,  EventAttendeeSource source,  EventAttendeeStatus status,  String? linkedUid,  String? phoneE164,  String? email,  String? externalReference, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  EventRequestPile? requestPile,  String? arrivalGroup,  String? ticketType,  int partySize,  int? revenueAmountMinor,  String? revenueCurrency, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  EventAttendeeRevenueSource? revenueSource,  EventAttendeeRevenueAllocation? revenueAllocation,  String? revenueOrderReference,  int? revenueOrderAmountMinor,  String? importId,  String? sourceRowId,  ExternalBookingProvider? provider,  String? providerConnectionId,  String? providerGuestId, @NullableTimestampConverter()  DateTime? providerSyncedAt,  int providerDataRevision, @TimestampConverter()  DateTime createdAt, @TimestampConverter()  DateTime updatedAt, @NullableTimestampConverter()  DateTime? registeredAt, @NullableTimestampConverter()  DateTime? waitlistedAt, @NullableTimestampConverter()  DateTime? checkedInAt, @NullableTimestampConverter()  DateTime? cancelledAt,  String? checkedInBy, @NullableTimestampConverter()  DateTime? linkedAt,  int attendanceRevision,  EventAttendeeStatus? preCheckInStatus,  EventSuccessAccountabilityResolution? accountabilityResolution, @NullableTimestampConverter()  DateTime? accountabilityResolvedForCheckInAt, @NullableTimestampConverter()  DateTime? accountabilityResolvedAt,  String? accountabilityResolvedBy)  $default,) {final _that = this;
switch (_that) {
case _EventAttendee():
return $default(_that.id,_that.eventId,_that.organizerId,_that.displayName,_that.searchName,_that.source,_that.status,_that.linkedUid,_that.phoneE164,_that.email,_that.externalReference,_that.requestPile,_that.arrivalGroup,_that.ticketType,_that.partySize,_that.revenueAmountMinor,_that.revenueCurrency,_that.revenueSource,_that.revenueAllocation,_that.revenueOrderReference,_that.revenueOrderAmountMinor,_that.importId,_that.sourceRowId,_that.provider,_that.providerConnectionId,_that.providerGuestId,_that.providerSyncedAt,_that.providerDataRevision,_that.createdAt,_that.updatedAt,_that.registeredAt,_that.waitlistedAt,_that.checkedInAt,_that.cancelledAt,_that.checkedInBy,_that.linkedAt,_that.attendanceRevision,_that.preCheckInStatus,_that.accountabilityResolution,_that.accountabilityResolvedForCheckInAt,_that.accountabilityResolvedAt,_that.accountabilityResolvedBy);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(includeToJson: false)  String id,  String eventId,  String organizerId,  String displayName,  String searchName,  EventAttendeeSource source,  EventAttendeeStatus status,  String? linkedUid,  String? phoneE164,  String? email,  String? externalReference, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  EventRequestPile? requestPile,  String? arrivalGroup,  String? ticketType,  int partySize,  int? revenueAmountMinor,  String? revenueCurrency, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  EventAttendeeRevenueSource? revenueSource,  EventAttendeeRevenueAllocation? revenueAllocation,  String? revenueOrderReference,  int? revenueOrderAmountMinor,  String? importId,  String? sourceRowId,  ExternalBookingProvider? provider,  String? providerConnectionId,  String? providerGuestId, @NullableTimestampConverter()  DateTime? providerSyncedAt,  int providerDataRevision, @TimestampConverter()  DateTime createdAt, @TimestampConverter()  DateTime updatedAt, @NullableTimestampConverter()  DateTime? registeredAt, @NullableTimestampConverter()  DateTime? waitlistedAt, @NullableTimestampConverter()  DateTime? checkedInAt, @NullableTimestampConverter()  DateTime? cancelledAt,  String? checkedInBy, @NullableTimestampConverter()  DateTime? linkedAt,  int attendanceRevision,  EventAttendeeStatus? preCheckInStatus,  EventSuccessAccountabilityResolution? accountabilityResolution, @NullableTimestampConverter()  DateTime? accountabilityResolvedForCheckInAt, @NullableTimestampConverter()  DateTime? accountabilityResolvedAt,  String? accountabilityResolvedBy)?  $default,) {final _that = this;
switch (_that) {
case _EventAttendee() when $default != null:
return $default(_that.id,_that.eventId,_that.organizerId,_that.displayName,_that.searchName,_that.source,_that.status,_that.linkedUid,_that.phoneE164,_that.email,_that.externalReference,_that.requestPile,_that.arrivalGroup,_that.ticketType,_that.partySize,_that.revenueAmountMinor,_that.revenueCurrency,_that.revenueSource,_that.revenueAllocation,_that.revenueOrderReference,_that.revenueOrderAmountMinor,_that.importId,_that.sourceRowId,_that.provider,_that.providerConnectionId,_that.providerGuestId,_that.providerSyncedAt,_that.providerDataRevision,_that.createdAt,_that.updatedAt,_that.registeredAt,_that.waitlistedAt,_that.checkedInAt,_that.cancelledAt,_that.checkedInBy,_that.linkedAt,_that.attendanceRevision,_that.preCheckInStatus,_that.accountabilityResolution,_that.accountabilityResolvedForCheckInAt,_that.accountabilityResolvedAt,_that.accountabilityResolvedBy);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _EventAttendee extends EventAttendee {
  const _EventAttendee({@JsonKey(includeToJson: false) required this.id, required this.eventId, required this.organizerId, required this.displayName, required this.searchName, required this.source, required this.status, this.linkedUid, this.phoneE164, this.email, this.externalReference, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) this.requestPile, this.arrivalGroup, this.ticketType, this.partySize = 1, this.revenueAmountMinor, this.revenueCurrency, @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) this.revenueSource, this.revenueAllocation, this.revenueOrderReference, this.revenueOrderAmountMinor, this.importId, this.sourceRowId, this.provider, this.providerConnectionId, this.providerGuestId, @NullableTimestampConverter() this.providerSyncedAt, this.providerDataRevision = 0, @TimestampConverter() required this.createdAt, @TimestampConverter() required this.updatedAt, @NullableTimestampConverter() this.registeredAt, @NullableTimestampConverter() this.waitlistedAt, @NullableTimestampConverter() this.checkedInAt, @NullableTimestampConverter() this.cancelledAt, this.checkedInBy, @NullableTimestampConverter() this.linkedAt, this.attendanceRevision = 0, this.preCheckInStatus, this.accountabilityResolution, @NullableTimestampConverter() this.accountabilityResolvedForCheckInAt, @NullableTimestampConverter() this.accountabilityResolvedAt, this.accountabilityResolvedBy}): super._();
  factory _EventAttendee.fromJson(Map<String, dynamic> json) => _$EventAttendeeFromJson(json);

@override@JsonKey(includeToJson: false) final  String id;
@override final  String eventId;
@override final  String organizerId;
@override final  String displayName;
@override final  String searchName;
@override final  EventAttendeeSource source;
@override final  EventAttendeeStatus status;
@override final  String? linkedUid;
@override final  String? phoneE164;
@override final  String? email;
@override final  String? externalReference;
/// Where the team has put their request to join; null while it is still
/// to sort, once it is answered, or in a pile this build does not know.
@override@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) final  EventRequestPile? requestPile;
@override final  String? arrivalGroup;
@override final  String? ticketType;
/// Places this row holds at the door; rows without one hold one.
@override@JsonKey() final  int partySize;
@override final  int? revenueAmountMinor;
@override final  String? revenueCurrency;
@override@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) final  EventAttendeeRevenueSource? revenueSource;
@override final  EventAttendeeRevenueAllocation? revenueAllocation;
@override final  String? revenueOrderReference;
@override final  int? revenueOrderAmountMinor;
@override final  String? importId;
@override final  String? sourceRowId;
@override final  ExternalBookingProvider? provider;
@override final  String? providerConnectionId;
@override final  String? providerGuestId;
@override@NullableTimestampConverter() final  DateTime? providerSyncedAt;
@override@JsonKey() final  int providerDataRevision;
@override@TimestampConverter() final  DateTime createdAt;
@override@TimestampConverter() final  DateTime updatedAt;
@override@NullableTimestampConverter() final  DateTime? registeredAt;
@override@NullableTimestampConverter() final  DateTime? waitlistedAt;
@override@NullableTimestampConverter() final  DateTime? checkedInAt;
@override@NullableTimestampConverter() final  DateTime? cancelledAt;
@override final  String? checkedInBy;
@override@NullableTimestampConverter() final  DateTime? linkedAt;
@override@JsonKey() final  int attendanceRevision;
@override final  EventAttendeeStatus? preCheckInStatus;
@override final  EventSuccessAccountabilityResolution? accountabilityResolution;
@override@NullableTimestampConverter() final  DateTime? accountabilityResolvedForCheckInAt;
@override@NullableTimestampConverter() final  DateTime? accountabilityResolvedAt;
@override final  String? accountabilityResolvedBy;

/// Create a copy of EventAttendee
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EventAttendeeCopyWith<_EventAttendee> get copyWith => __$EventAttendeeCopyWithImpl<_EventAttendee>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$EventAttendeeToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EventAttendee&&(identical(other.id, id) || other.id == id)&&(identical(other.eventId, eventId) || other.eventId == eventId)&&(identical(other.organizerId, organizerId) || other.organizerId == organizerId)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.searchName, searchName) || other.searchName == searchName)&&(identical(other.source, source) || other.source == source)&&(identical(other.status, status) || other.status == status)&&(identical(other.linkedUid, linkedUid) || other.linkedUid == linkedUid)&&(identical(other.phoneE164, phoneE164) || other.phoneE164 == phoneE164)&&(identical(other.email, email) || other.email == email)&&(identical(other.externalReference, externalReference) || other.externalReference == externalReference)&&(identical(other.requestPile, requestPile) || other.requestPile == requestPile)&&(identical(other.arrivalGroup, arrivalGroup) || other.arrivalGroup == arrivalGroup)&&(identical(other.ticketType, ticketType) || other.ticketType == ticketType)&&(identical(other.partySize, partySize) || other.partySize == partySize)&&(identical(other.revenueAmountMinor, revenueAmountMinor) || other.revenueAmountMinor == revenueAmountMinor)&&(identical(other.revenueCurrency, revenueCurrency) || other.revenueCurrency == revenueCurrency)&&(identical(other.revenueSource, revenueSource) || other.revenueSource == revenueSource)&&(identical(other.revenueAllocation, revenueAllocation) || other.revenueAllocation == revenueAllocation)&&(identical(other.revenueOrderReference, revenueOrderReference) || other.revenueOrderReference == revenueOrderReference)&&(identical(other.revenueOrderAmountMinor, revenueOrderAmountMinor) || other.revenueOrderAmountMinor == revenueOrderAmountMinor)&&(identical(other.importId, importId) || other.importId == importId)&&(identical(other.sourceRowId, sourceRowId) || other.sourceRowId == sourceRowId)&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.providerConnectionId, providerConnectionId) || other.providerConnectionId == providerConnectionId)&&(identical(other.providerGuestId, providerGuestId) || other.providerGuestId == providerGuestId)&&(identical(other.providerSyncedAt, providerSyncedAt) || other.providerSyncedAt == providerSyncedAt)&&(identical(other.providerDataRevision, providerDataRevision) || other.providerDataRevision == providerDataRevision)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.registeredAt, registeredAt) || other.registeredAt == registeredAt)&&(identical(other.waitlistedAt, waitlistedAt) || other.waitlistedAt == waitlistedAt)&&(identical(other.checkedInAt, checkedInAt) || other.checkedInAt == checkedInAt)&&(identical(other.cancelledAt, cancelledAt) || other.cancelledAt == cancelledAt)&&(identical(other.checkedInBy, checkedInBy) || other.checkedInBy == checkedInBy)&&(identical(other.linkedAt, linkedAt) || other.linkedAt == linkedAt)&&(identical(other.attendanceRevision, attendanceRevision) || other.attendanceRevision == attendanceRevision)&&(identical(other.preCheckInStatus, preCheckInStatus) || other.preCheckInStatus == preCheckInStatus)&&(identical(other.accountabilityResolution, accountabilityResolution) || other.accountabilityResolution == accountabilityResolution)&&(identical(other.accountabilityResolvedForCheckInAt, accountabilityResolvedForCheckInAt) || other.accountabilityResolvedForCheckInAt == accountabilityResolvedForCheckInAt)&&(identical(other.accountabilityResolvedAt, accountabilityResolvedAt) || other.accountabilityResolvedAt == accountabilityResolvedAt)&&(identical(other.accountabilityResolvedBy, accountabilityResolvedBy) || other.accountabilityResolvedBy == accountabilityResolvedBy));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,id,eventId,organizerId,displayName,searchName,source,status,linkedUid,phoneE164,email,externalReference,requestPile,arrivalGroup,ticketType,partySize,revenueAmountMinor,revenueCurrency,revenueSource,revenueAllocation,revenueOrderReference,revenueOrderAmountMinor,importId,sourceRowId,provider,providerConnectionId,providerGuestId,providerSyncedAt,providerDataRevision,createdAt,updatedAt,registeredAt,waitlistedAt,checkedInAt,cancelledAt,checkedInBy,linkedAt,attendanceRevision,preCheckInStatus,accountabilityResolution,accountabilityResolvedForCheckInAt,accountabilityResolvedAt,accountabilityResolvedBy]);
}

@override
String toString() {
    return 'EventAttendee(id: $id, eventId: $eventId, organizerId: $organizerId, displayName: $displayName, searchName: $searchName, source: $source, status: $status, linkedUid: $linkedUid, phoneE164: $phoneE164, email: $email, externalReference: $externalReference, requestPile: $requestPile, arrivalGroup: $arrivalGroup, ticketType: $ticketType, partySize: $partySize, revenueAmountMinor: $revenueAmountMinor, revenueCurrency: $revenueCurrency, revenueSource: $revenueSource, revenueAllocation: $revenueAllocation, revenueOrderReference: $revenueOrderReference, revenueOrderAmountMinor: $revenueOrderAmountMinor, importId: $importId, sourceRowId: $sourceRowId, provider: $provider, providerConnectionId: $providerConnectionId, providerGuestId: $providerGuestId, providerSyncedAt: $providerSyncedAt, providerDataRevision: $providerDataRevision, createdAt: $createdAt, updatedAt: $updatedAt, registeredAt: $registeredAt, waitlistedAt: $waitlistedAt, checkedInAt: $checkedInAt, cancelledAt: $cancelledAt, checkedInBy: $checkedInBy, linkedAt: $linkedAt, attendanceRevision: $attendanceRevision, preCheckInStatus: $preCheckInStatus, accountabilityResolution: $accountabilityResolution, accountabilityResolvedForCheckInAt: $accountabilityResolvedForCheckInAt, accountabilityResolvedAt: $accountabilityResolvedAt, accountabilityResolvedBy: $accountabilityResolvedBy)';
}


}

/// @nodoc
abstract mixin class _$EventAttendeeCopyWith<$Res> implements $EventAttendeeCopyWith<$Res> {
  factory _$EventAttendeeCopyWith(_EventAttendee value, $Res Function(_EventAttendee) _then) = __$EventAttendeeCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(includeToJson: false) String id, String eventId, String organizerId, String displayName, String searchName, EventAttendeeSource source, EventAttendeeStatus status, String? linkedUid, String? phoneE164, String? email, String? externalReference,@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) EventRequestPile? requestPile, String? arrivalGroup, String? ticketType, int partySize, int? revenueAmountMinor, String? revenueCurrency,@JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue) EventAttendeeRevenueSource? revenueSource, EventAttendeeRevenueAllocation? revenueAllocation, String? revenueOrderReference, int? revenueOrderAmountMinor, String? importId, String? sourceRowId, ExternalBookingProvider? provider, String? providerConnectionId, String? providerGuestId,@NullableTimestampConverter() DateTime? providerSyncedAt, int providerDataRevision,@TimestampConverter() DateTime createdAt,@TimestampConverter() DateTime updatedAt,@NullableTimestampConverter() DateTime? registeredAt,@NullableTimestampConverter() DateTime? waitlistedAt,@NullableTimestampConverter() DateTime? checkedInAt,@NullableTimestampConverter() DateTime? cancelledAt, String? checkedInBy,@NullableTimestampConverter() DateTime? linkedAt, int attendanceRevision, EventAttendeeStatus? preCheckInStatus, EventSuccessAccountabilityResolution? accountabilityResolution,@NullableTimestampConverter() DateTime? accountabilityResolvedForCheckInAt,@NullableTimestampConverter() DateTime? accountabilityResolvedAt, String? accountabilityResolvedBy
});




}
/// @nodoc
class __$EventAttendeeCopyWithImpl<$Res>
    implements _$EventAttendeeCopyWith<$Res> {
  __$EventAttendeeCopyWithImpl(this._self, this._then);

  final _EventAttendee _self;
  final $Res Function(_EventAttendee) _then;

/// Create a copy of EventAttendee
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? eventId = null,Object? organizerId = null,Object? displayName = null,Object? searchName = null,Object? source = null,Object? status = null,Object? linkedUid = freezed,Object? phoneE164 = freezed,Object? email = freezed,Object? externalReference = freezed,Object? requestPile = freezed,Object? arrivalGroup = freezed,Object? ticketType = freezed,Object? partySize = null,Object? revenueAmountMinor = freezed,Object? revenueCurrency = freezed,Object? revenueSource = freezed,Object? revenueAllocation = freezed,Object? revenueOrderReference = freezed,Object? revenueOrderAmountMinor = freezed,Object? importId = freezed,Object? sourceRowId = freezed,Object? provider = freezed,Object? providerConnectionId = freezed,Object? providerGuestId = freezed,Object? providerSyncedAt = freezed,Object? providerDataRevision = null,Object? createdAt = null,Object? updatedAt = null,Object? registeredAt = freezed,Object? waitlistedAt = freezed,Object? checkedInAt = freezed,Object? cancelledAt = freezed,Object? checkedInBy = freezed,Object? linkedAt = freezed,Object? attendanceRevision = null,Object? preCheckInStatus = freezed,Object? accountabilityResolution = freezed,Object? accountabilityResolvedForCheckInAt = freezed,Object? accountabilityResolvedAt = freezed,Object? accountabilityResolvedBy = freezed,}) {
  return _then(_EventAttendee(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,eventId: null == eventId ? _self.eventId : eventId // ignore: cast_nullable_to_non_nullable
as String,organizerId: null == organizerId ? _self.organizerId : organizerId // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,searchName: null == searchName ? _self.searchName : searchName // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as EventAttendeeSource,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as EventAttendeeStatus,linkedUid: freezed == linkedUid ? _self.linkedUid : linkedUid // ignore: cast_nullable_to_non_nullable
as String?,phoneE164: freezed == phoneE164 ? _self.phoneE164 : phoneE164 // ignore: cast_nullable_to_non_nullable
as String?,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,externalReference: freezed == externalReference ? _self.externalReference : externalReference // ignore: cast_nullable_to_non_nullable
as String?,requestPile: freezed == requestPile ? _self.requestPile : requestPile // ignore: cast_nullable_to_non_nullable
as EventRequestPile?,arrivalGroup: freezed == arrivalGroup ? _self.arrivalGroup : arrivalGroup // ignore: cast_nullable_to_non_nullable
as String?,ticketType: freezed == ticketType ? _self.ticketType : ticketType // ignore: cast_nullable_to_non_nullable
as String?,partySize: null == partySize ? _self.partySize : partySize // ignore: cast_nullable_to_non_nullable
as int,revenueAmountMinor: freezed == revenueAmountMinor ? _self.revenueAmountMinor : revenueAmountMinor // ignore: cast_nullable_to_non_nullable
as int?,revenueCurrency: freezed == revenueCurrency ? _self.revenueCurrency : revenueCurrency // ignore: cast_nullable_to_non_nullable
as String?,revenueSource: freezed == revenueSource ? _self.revenueSource : revenueSource // ignore: cast_nullable_to_non_nullable
as EventAttendeeRevenueSource?,revenueAllocation: freezed == revenueAllocation ? _self.revenueAllocation : revenueAllocation // ignore: cast_nullable_to_non_nullable
as EventAttendeeRevenueAllocation?,revenueOrderReference: freezed == revenueOrderReference ? _self.revenueOrderReference : revenueOrderReference // ignore: cast_nullable_to_non_nullable
as String?,revenueOrderAmountMinor: freezed == revenueOrderAmountMinor ? _self.revenueOrderAmountMinor : revenueOrderAmountMinor // ignore: cast_nullable_to_non_nullable
as int?,importId: freezed == importId ? _self.importId : importId // ignore: cast_nullable_to_non_nullable
as String?,sourceRowId: freezed == sourceRowId ? _self.sourceRowId : sourceRowId // ignore: cast_nullable_to_non_nullable
as String?,provider: freezed == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as ExternalBookingProvider?,providerConnectionId: freezed == providerConnectionId ? _self.providerConnectionId : providerConnectionId // ignore: cast_nullable_to_non_nullable
as String?,providerGuestId: freezed == providerGuestId ? _self.providerGuestId : providerGuestId // ignore: cast_nullable_to_non_nullable
as String?,providerSyncedAt: freezed == providerSyncedAt ? _self.providerSyncedAt : providerSyncedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,providerDataRevision: null == providerDataRevision ? _self.providerDataRevision : providerDataRevision // ignore: cast_nullable_to_non_nullable
as int,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,registeredAt: freezed == registeredAt ? _self.registeredAt : registeredAt // ignore: cast_nullable_to_non_nullable
as DateTime?,waitlistedAt: freezed == waitlistedAt ? _self.waitlistedAt : waitlistedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,checkedInAt: freezed == checkedInAt ? _self.checkedInAt : checkedInAt // ignore: cast_nullable_to_non_nullable
as DateTime?,cancelledAt: freezed == cancelledAt ? _self.cancelledAt : cancelledAt // ignore: cast_nullable_to_non_nullable
as DateTime?,checkedInBy: freezed == checkedInBy ? _self.checkedInBy : checkedInBy // ignore: cast_nullable_to_non_nullable
as String?,linkedAt: freezed == linkedAt ? _self.linkedAt : linkedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,attendanceRevision: null == attendanceRevision ? _self.attendanceRevision : attendanceRevision // ignore: cast_nullable_to_non_nullable
as int,preCheckInStatus: freezed == preCheckInStatus ? _self.preCheckInStatus : preCheckInStatus // ignore: cast_nullable_to_non_nullable
as EventAttendeeStatus?,accountabilityResolution: freezed == accountabilityResolution ? _self.accountabilityResolution : accountabilityResolution // ignore: cast_nullable_to_non_nullable
as EventSuccessAccountabilityResolution?,accountabilityResolvedForCheckInAt: freezed == accountabilityResolvedForCheckInAt ? _self.accountabilityResolvedForCheckInAt : accountabilityResolvedForCheckInAt // ignore: cast_nullable_to_non_nullable
as DateTime?,accountabilityResolvedAt: freezed == accountabilityResolvedAt ? _self.accountabilityResolvedAt : accountabilityResolvedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,accountabilityResolvedBy: freezed == accountabilityResolvedBy ? _self.accountabilityResolvedBy : accountabilityResolvedBy // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
