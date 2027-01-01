// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'onboarding_draft.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$OnboardingDraft {

 int get step; int get draftVersion; String get firstName; String get lastName;@NullableTimestampConverter() DateTime? get dateOfBirth; String get phoneNumber; String get countryCode; Gender? get gender; List<Gender> get interestedInGenders; String? get instagramHandle; List<ProfilePromptAnswer> get profilePrompts;/// What they'd go to and when they're usually free, by the names setup
/// gives them.
 List<String> get formats; List<String> get freeTimes;/// The market they picked; null for somewhere else or not picked yet.
 String? get city; bool get ticketReminders; bool get followedOrganizerUpdates;
/// Create a copy of OnboardingDraft
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OnboardingDraftCopyWith<OnboardingDraft> get copyWith => _$OnboardingDraftCopyWithImpl<OnboardingDraft>(this as OnboardingDraft, _$identity);

  /// Serializes this OnboardingDraft to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OnboardingDraft;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OnboardingDraft&&(identical(other.step, _this.step) || other.step == _this.step)&&(identical(other.draftVersion, _this.draftVersion) || other.draftVersion == _this.draftVersion)&&(identical(other.firstName, _this.firstName) || other.firstName == _this.firstName)&&(identical(other.lastName, _this.lastName) || other.lastName == _this.lastName)&&(identical(other.dateOfBirth, _this.dateOfBirth) || other.dateOfBirth == _this.dateOfBirth)&&(identical(other.phoneNumber, _this.phoneNumber) || other.phoneNumber == _this.phoneNumber)&&(identical(other.countryCode, _this.countryCode) || other.countryCode == _this.countryCode)&&(identical(other.gender, _this.gender) || other.gender == _this.gender)&&const DeepCollectionEquality().equals(other.interestedInGenders, _this.interestedInGenders)&&(identical(other.instagramHandle, _this.instagramHandle) || other.instagramHandle == _this.instagramHandle)&&const DeepCollectionEquality().equals(other.profilePrompts, _this.profilePrompts)&&const DeepCollectionEquality().equals(other.formats, _this.formats)&&const DeepCollectionEquality().equals(other.freeTimes, _this.freeTimes)&&(identical(other.city, _this.city) || other.city == _this.city)&&(identical(other.ticketReminders, _this.ticketReminders) || other.ticketReminders == _this.ticketReminders)&&(identical(other.followedOrganizerUpdates, _this.followedOrganizerUpdates) || other.followedOrganizerUpdates == _this.followedOrganizerUpdates));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OnboardingDraft;
  return Object.hash(runtimeType,_this.step,_this.draftVersion,_this.firstName,_this.lastName,_this.dateOfBirth,_this.phoneNumber,_this.countryCode,_this.gender,const DeepCollectionEquality().hash(_this.interestedInGenders),_this.instagramHandle,const DeepCollectionEquality().hash(_this.profilePrompts),const DeepCollectionEquality().hash(_this.formats),const DeepCollectionEquality().hash(_this.freeTimes),_this.city,_this.ticketReminders,_this.followedOrganizerUpdates);
}

@override
String toString() {
  final _this = this as OnboardingDraft;
  return 'OnboardingDraft(step: ${_this.step}, draftVersion: ${_this.draftVersion}, firstName: ${_this.firstName}, lastName: ${_this.lastName}, dateOfBirth: ${_this.dateOfBirth}, phoneNumber: ${_this.phoneNumber}, countryCode: ${_this.countryCode}, gender: ${_this.gender}, interestedInGenders: ${_this.interestedInGenders}, instagramHandle: ${_this.instagramHandle}, profilePrompts: ${_this.profilePrompts}, formats: ${_this.formats}, freeTimes: ${_this.freeTimes}, city: ${_this.city}, ticketReminders: ${_this.ticketReminders}, followedOrganizerUpdates: ${_this.followedOrganizerUpdates})';
}


}

/// @nodoc
abstract mixin class $OnboardingDraftCopyWith<$Res>  {
  factory $OnboardingDraftCopyWith(OnboardingDraft value, $Res Function(OnboardingDraft) _then) = _$OnboardingDraftCopyWithImpl;
@useResult
$Res call({
 int step, int draftVersion, String firstName, String lastName,@NullableTimestampConverter() DateTime? dateOfBirth, String phoneNumber, String countryCode, Gender? gender, List<Gender> interestedInGenders, String? instagramHandle, List<ProfilePromptAnswer> profilePrompts, List<String> formats, List<String> freeTimes, String? city, bool ticketReminders, bool followedOrganizerUpdates
});




}
/// @nodoc
class _$OnboardingDraftCopyWithImpl<$Res>
    implements $OnboardingDraftCopyWith<$Res> {
  _$OnboardingDraftCopyWithImpl(this._self, this._then);

  final OnboardingDraft _self;
  final $Res Function(OnboardingDraft) _then;

/// Create a copy of OnboardingDraft
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? step = null,Object? draftVersion = null,Object? firstName = null,Object? lastName = null,Object? dateOfBirth = freezed,Object? phoneNumber = null,Object? countryCode = null,Object? gender = freezed,Object? interestedInGenders = null,Object? instagramHandle = freezed,Object? profilePrompts = null,Object? formats = null,Object? freeTimes = null,Object? city = freezed,Object? ticketReminders = null,Object? followedOrganizerUpdates = null,}) {
  return _then(OnboardingDraft(
step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as int,draftVersion: null == draftVersion ? _self.draftVersion : draftVersion // ignore: cast_nullable_to_non_nullable
as int,firstName: null == firstName ? _self.firstName : firstName // ignore: cast_nullable_to_non_nullable
as String,lastName: null == lastName ? _self.lastName : lastName // ignore: cast_nullable_to_non_nullable
as String,dateOfBirth: freezed == dateOfBirth ? _self.dateOfBirth : dateOfBirth // ignore: cast_nullable_to_non_nullable
as DateTime?,phoneNumber: null == phoneNumber ? _self.phoneNumber : phoneNumber // ignore: cast_nullable_to_non_nullable
as String,countryCode: null == countryCode ? _self.countryCode : countryCode // ignore: cast_nullable_to_non_nullable
as String,gender: freezed == gender ? _self.gender : gender // ignore: cast_nullable_to_non_nullable
as Gender?,interestedInGenders: null == interestedInGenders ? _self.interestedInGenders : interestedInGenders // ignore: cast_nullable_to_non_nullable
as List<Gender>,instagramHandle: freezed == instagramHandle ? _self.instagramHandle : instagramHandle // ignore: cast_nullable_to_non_nullable
as String?,profilePrompts: null == profilePrompts ? _self.profilePrompts : profilePrompts // ignore: cast_nullable_to_non_nullable
as List<ProfilePromptAnswer>,formats: null == formats ? _self.formats : formats // ignore: cast_nullable_to_non_nullable
as List<String>,freeTimes: null == freeTimes ? _self.freeTimes : freeTimes // ignore: cast_nullable_to_non_nullable
as List<String>,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,ticketReminders: null == ticketReminders ? _self.ticketReminders : ticketReminders // ignore: cast_nullable_to_non_nullable
as bool,followedOrganizerUpdates: null == followedOrganizerUpdates ? _self.followedOrganizerUpdates : followedOrganizerUpdates // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [OnboardingDraft].
extension OnboardingDraftPatterns on OnboardingDraft {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OnboardingDraft value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OnboardingDraft() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OnboardingDraft value)  $default,){
final _that = this;
switch (_that) {
case _OnboardingDraft():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OnboardingDraft value)?  $default,){
final _that = this;
switch (_that) {
case _OnboardingDraft() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int step,  int draftVersion,  String firstName,  String lastName, @NullableTimestampConverter()  DateTime? dateOfBirth,  String phoneNumber,  String countryCode,  Gender? gender,  List<Gender> interestedInGenders,  String? instagramHandle,  List<ProfilePromptAnswer> profilePrompts,  List<String> formats,  List<String> freeTimes,  String? city,  bool ticketReminders,  bool followedOrganizerUpdates)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OnboardingDraft() when $default != null:
return $default(_that.step,_that.draftVersion,_that.firstName,_that.lastName,_that.dateOfBirth,_that.phoneNumber,_that.countryCode,_that.gender,_that.interestedInGenders,_that.instagramHandle,_that.profilePrompts,_that.formats,_that.freeTimes,_that.city,_that.ticketReminders,_that.followedOrganizerUpdates);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int step,  int draftVersion,  String firstName,  String lastName, @NullableTimestampConverter()  DateTime? dateOfBirth,  String phoneNumber,  String countryCode,  Gender? gender,  List<Gender> interestedInGenders,  String? instagramHandle,  List<ProfilePromptAnswer> profilePrompts,  List<String> formats,  List<String> freeTimes,  String? city,  bool ticketReminders,  bool followedOrganizerUpdates)  $default,) {final _that = this;
switch (_that) {
case _OnboardingDraft():
return $default(_that.step,_that.draftVersion,_that.firstName,_that.lastName,_that.dateOfBirth,_that.phoneNumber,_that.countryCode,_that.gender,_that.interestedInGenders,_that.instagramHandle,_that.profilePrompts,_that.formats,_that.freeTimes,_that.city,_that.ticketReminders,_that.followedOrganizerUpdates);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int step,  int draftVersion,  String firstName,  String lastName, @NullableTimestampConverter()  DateTime? dateOfBirth,  String phoneNumber,  String countryCode,  Gender? gender,  List<Gender> interestedInGenders,  String? instagramHandle,  List<ProfilePromptAnswer> profilePrompts,  List<String> formats,  List<String> freeTimes,  String? city,  bool ticketReminders,  bool followedOrganizerUpdates)?  $default,) {final _that = this;
switch (_that) {
case _OnboardingDraft() when $default != null:
return $default(_that.step,_that.draftVersion,_that.firstName,_that.lastName,_that.dateOfBirth,_that.phoneNumber,_that.countryCode,_that.gender,_that.interestedInGenders,_that.instagramHandle,_that.profilePrompts,_that.formats,_that.freeTimes,_that.city,_that.ticketReminders,_that.followedOrganizerUpdates);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OnboardingDraft extends OnboardingDraft {
  const _OnboardingDraft({required this.step, this.draftVersion = 0, this.firstName = '', this.lastName = '', @NullableTimestampConverter() this.dateOfBirth, this.phoneNumber = '', this.countryCode = defaultCountryDialCode, this.gender,  List<Gender> interestedInGenders = const [], this.instagramHandle,  List<ProfilePromptAnswer> profilePrompts = const [],  List<String> formats = const [],  List<String> freeTimes = const [], this.city, this.ticketReminders = true, this.followedOrganizerUpdates = false}): _interestedInGenders = interestedInGenders,_profilePrompts = profilePrompts,_formats = formats,_freeTimes = freeTimes,super._();
  factory _OnboardingDraft.fromJson(Map<String, dynamic> json) => _$OnboardingDraftFromJson(json);

@override final  int step;
@override@JsonKey() final  int draftVersion;
@override@JsonKey() final  String firstName;
@override@JsonKey() final  String lastName;
@override@NullableTimestampConverter() final  DateTime? dateOfBirth;
@override@JsonKey() final  String phoneNumber;
@override@JsonKey() final  String countryCode;
@override final  Gender? gender;
 final  List<Gender> _interestedInGenders;
@override@JsonKey() List<Gender> get interestedInGenders {
  if (_interestedInGenders is EqualUnmodifiableListView) return _interestedInGenders;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_interestedInGenders);
}

@override final  String? instagramHandle;
 final  List<ProfilePromptAnswer> _profilePrompts;
@override@JsonKey() List<ProfilePromptAnswer> get profilePrompts {
  if (_profilePrompts is EqualUnmodifiableListView) return _profilePrompts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_profilePrompts);
}

/// What they'd go to and when they're usually free, by the names setup
/// gives them.
 final  List<String> _formats;
/// What they'd go to and when they're usually free, by the names setup
/// gives them.
@override@JsonKey() List<String> get formats {
  if (_formats is EqualUnmodifiableListView) return _formats;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_formats);
}

 final  List<String> _freeTimes;
@override@JsonKey() List<String> get freeTimes {
  if (_freeTimes is EqualUnmodifiableListView) return _freeTimes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_freeTimes);
}

/// The market they picked; null for somewhere else or not picked yet.
@override final  String? city;
@override@JsonKey() final  bool ticketReminders;
@override@JsonKey() final  bool followedOrganizerUpdates;

/// Create a copy of OnboardingDraft
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OnboardingDraftCopyWith<_OnboardingDraft> get copyWith => __$OnboardingDraftCopyWithImpl<_OnboardingDraft>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OnboardingDraftToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OnboardingDraft&&(identical(other.step, step) || other.step == step)&&(identical(other.draftVersion, draftVersion) || other.draftVersion == draftVersion)&&(identical(other.firstName, firstName) || other.firstName == firstName)&&(identical(other.lastName, lastName) || other.lastName == lastName)&&(identical(other.dateOfBirth, dateOfBirth) || other.dateOfBirth == dateOfBirth)&&(identical(other.phoneNumber, phoneNumber) || other.phoneNumber == phoneNumber)&&(identical(other.countryCode, countryCode) || other.countryCode == countryCode)&&(identical(other.gender, gender) || other.gender == gender)&&const DeepCollectionEquality().equals(other.interestedInGenders, _interestedInGenders)&&(identical(other.instagramHandle, instagramHandle) || other.instagramHandle == instagramHandle)&&const DeepCollectionEquality().equals(other.profilePrompts, _profilePrompts)&&const DeepCollectionEquality().equals(other.formats, _formats)&&const DeepCollectionEquality().equals(other.freeTimes, _freeTimes)&&(identical(other.city, city) || other.city == city)&&(identical(other.ticketReminders, ticketReminders) || other.ticketReminders == ticketReminders)&&(identical(other.followedOrganizerUpdates, followedOrganizerUpdates) || other.followedOrganizerUpdates == followedOrganizerUpdates));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,step,draftVersion,firstName,lastName,dateOfBirth,phoneNumber,countryCode,gender,const DeepCollectionEquality().hash(_interestedInGenders),instagramHandle,const DeepCollectionEquality().hash(_profilePrompts),const DeepCollectionEquality().hash(_formats),const DeepCollectionEquality().hash(_freeTimes),city,ticketReminders,followedOrganizerUpdates);
}

@override
String toString() {
    return 'OnboardingDraft(step: $step, draftVersion: $draftVersion, firstName: $firstName, lastName: $lastName, dateOfBirth: $dateOfBirth, phoneNumber: $phoneNumber, countryCode: $countryCode, gender: $gender, interestedInGenders: $interestedInGenders, instagramHandle: $instagramHandle, profilePrompts: $profilePrompts, formats: $formats, freeTimes: $freeTimes, city: $city, ticketReminders: $ticketReminders, followedOrganizerUpdates: $followedOrganizerUpdates)';
}


}

/// @nodoc
abstract mixin class _$OnboardingDraftCopyWith<$Res> implements $OnboardingDraftCopyWith<$Res> {
  factory _$OnboardingDraftCopyWith(_OnboardingDraft value, $Res Function(_OnboardingDraft) _then) = __$OnboardingDraftCopyWithImpl;
@override @useResult
$Res call({
 int step, int draftVersion, String firstName, String lastName,@NullableTimestampConverter() DateTime? dateOfBirth, String phoneNumber, String countryCode, Gender? gender, List<Gender> interestedInGenders, String? instagramHandle, List<ProfilePromptAnswer> profilePrompts, List<String> formats, List<String> freeTimes, String? city, bool ticketReminders, bool followedOrganizerUpdates
});




}
/// @nodoc
class __$OnboardingDraftCopyWithImpl<$Res>
    implements _$OnboardingDraftCopyWith<$Res> {
  __$OnboardingDraftCopyWithImpl(this._self, this._then);

  final _OnboardingDraft _self;
  final $Res Function(_OnboardingDraft) _then;

/// Create a copy of OnboardingDraft
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? step = null,Object? draftVersion = null,Object? firstName = null,Object? lastName = null,Object? dateOfBirth = freezed,Object? phoneNumber = null,Object? countryCode = null,Object? gender = freezed,Object? interestedInGenders = null,Object? instagramHandle = freezed,Object? profilePrompts = null,Object? formats = null,Object? freeTimes = null,Object? city = freezed,Object? ticketReminders = null,Object? followedOrganizerUpdates = null,}) {
  return _then(_OnboardingDraft(
step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as int,draftVersion: null == draftVersion ? _self.draftVersion : draftVersion // ignore: cast_nullable_to_non_nullable
as int,firstName: null == firstName ? _self.firstName : firstName // ignore: cast_nullable_to_non_nullable
as String,lastName: null == lastName ? _self.lastName : lastName // ignore: cast_nullable_to_non_nullable
as String,dateOfBirth: freezed == dateOfBirth ? _self.dateOfBirth : dateOfBirth // ignore: cast_nullable_to_non_nullable
as DateTime?,phoneNumber: null == phoneNumber ? _self.phoneNumber : phoneNumber // ignore: cast_nullable_to_non_nullable
as String,countryCode: null == countryCode ? _self.countryCode : countryCode // ignore: cast_nullable_to_non_nullable
as String,gender: freezed == gender ? _self.gender : gender // ignore: cast_nullable_to_non_nullable
as Gender?,interestedInGenders: null == interestedInGenders ? _self._interestedInGenders : interestedInGenders // ignore: cast_nullable_to_non_nullable
as List<Gender>,instagramHandle: freezed == instagramHandle ? _self.instagramHandle : instagramHandle // ignore: cast_nullable_to_non_nullable
as String?,profilePrompts: null == profilePrompts ? _self._profilePrompts : profilePrompts // ignore: cast_nullable_to_non_nullable
as List<ProfilePromptAnswer>,formats: null == formats ? _self._formats : formats // ignore: cast_nullable_to_non_nullable
as List<String>,freeTimes: null == freeTimes ? _self._freeTimes : freeTimes // ignore: cast_nullable_to_non_nullable
as List<String>,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,ticketReminders: null == ticketReminders ? _self.ticketReminders : ticketReminders // ignore: cast_nullable_to_non_nullable
as bool,followedOrganizerUpdates: null == followedOrganizerUpdates ? _self.followedOrganizerUpdates : followedOrganizerUpdates // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
