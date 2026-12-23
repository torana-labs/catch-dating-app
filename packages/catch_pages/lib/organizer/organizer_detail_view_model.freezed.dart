// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'organizer_detail_view_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$OrganizerDetailViewModel {

/// What every reader sees: the record the website draws from.
 OrganizerPage get page;/// Who runs it and how to reach them, which the record leaves out; null
/// when it could not be read.
 Organizer? get organizer; bool get isHost; bool get isMember; List<PageEvent> get upcomingEvents; UserProfile? get userProfile; String? get uid; bool get isAuthenticated;
/// Create a copy of OrganizerDetailViewModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrganizerDetailViewModelCopyWith<OrganizerDetailViewModel> get copyWith => _$OrganizerDetailViewModelCopyWithImpl<OrganizerDetailViewModel>(this as OrganizerDetailViewModel, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as OrganizerDetailViewModel;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrganizerDetailViewModel&&(identical(other.page, _this.page) || other.page == _this.page)&&(identical(other.organizer, _this.organizer) || other.organizer == _this.organizer)&&(identical(other.isHost, _this.isHost) || other.isHost == _this.isHost)&&(identical(other.isMember, _this.isMember) || other.isMember == _this.isMember)&&const DeepCollectionEquality().equals(other.upcomingEvents, _this.upcomingEvents)&&(identical(other.userProfile, _this.userProfile) || other.userProfile == _this.userProfile)&&(identical(other.uid, _this.uid) || other.uid == _this.uid)&&(identical(other.isAuthenticated, _this.isAuthenticated) || other.isAuthenticated == _this.isAuthenticated));
}


@override
int get hashCode {
  final _this = this as OrganizerDetailViewModel;
  return Object.hash(runtimeType,_this.page,_this.organizer,_this.isHost,_this.isMember,const DeepCollectionEquality().hash(_this.upcomingEvents),_this.userProfile,_this.uid,_this.isAuthenticated);
}

@override
String toString() {
  final _this = this as OrganizerDetailViewModel;
  return 'OrganizerDetailViewModel(page: ${_this.page}, organizer: ${_this.organizer}, isHost: ${_this.isHost}, isMember: ${_this.isMember}, upcomingEvents: ${_this.upcomingEvents}, userProfile: ${_this.userProfile}, uid: ${_this.uid}, isAuthenticated: ${_this.isAuthenticated})';
}


}

/// @nodoc
abstract mixin class $OrganizerDetailViewModelCopyWith<$Res>  {
  factory $OrganizerDetailViewModelCopyWith(OrganizerDetailViewModel value, $Res Function(OrganizerDetailViewModel) _then) = _$OrganizerDetailViewModelCopyWithImpl;
@useResult
$Res call({
 OrganizerPage page, Organizer? organizer, bool isHost, bool isMember, List<PageEvent> upcomingEvents, UserProfile? userProfile, String? uid, bool isAuthenticated
});


$OrganizerCopyWith<$Res>? get organizer;$UserProfileCopyWith<$Res>? get userProfile;

}
/// @nodoc
class _$OrganizerDetailViewModelCopyWithImpl<$Res>
    implements $OrganizerDetailViewModelCopyWith<$Res> {
  _$OrganizerDetailViewModelCopyWithImpl(this._self, this._then);

  final OrganizerDetailViewModel _self;
  final $Res Function(OrganizerDetailViewModel) _then;

/// Create a copy of OrganizerDetailViewModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? page = null,Object? organizer = freezed,Object? isHost = null,Object? isMember = null,Object? upcomingEvents = null,Object? userProfile = freezed,Object? uid = freezed,Object? isAuthenticated = null,}) {
  return _then(OrganizerDetailViewModel(
page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as OrganizerPage,organizer: freezed == organizer ? _self.organizer : organizer // ignore: cast_nullable_to_non_nullable
as Organizer?,isHost: null == isHost ? _self.isHost : isHost // ignore: cast_nullable_to_non_nullable
as bool,isMember: null == isMember ? _self.isMember : isMember // ignore: cast_nullable_to_non_nullable
as bool,upcomingEvents: null == upcomingEvents ? _self.upcomingEvents : upcomingEvents // ignore: cast_nullable_to_non_nullable
as List<PageEvent>,userProfile: freezed == userProfile ? _self.userProfile : userProfile // ignore: cast_nullable_to_non_nullable
as UserProfile?,uid: freezed == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as String?,isAuthenticated: null == isAuthenticated ? _self.isAuthenticated : isAuthenticated // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of OrganizerDetailViewModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrganizerCopyWith<$Res>? get organizer {
    if (_self.organizer == null) {
    return null;
  }

  return $OrganizerCopyWith<$Res>(_self.organizer!, (value) {
    return _then(_self.copyWith(organizer: value));
  });
}/// Create a copy of OrganizerDetailViewModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserProfileCopyWith<$Res>? get userProfile {
    if (_self.userProfile == null) {
    return null;
  }

  return $UserProfileCopyWith<$Res>(_self.userProfile!, (value) {
    return _then(_self.copyWith(userProfile: value));
  });
}
}


/// Adds pattern-matching-related methods to [OrganizerDetailViewModel].
extension OrganizerDetailViewModelPatterns on OrganizerDetailViewModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrganizerDetailViewModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrganizerDetailViewModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrganizerDetailViewModel value)  $default,){
final _that = this;
switch (_that) {
case _OrganizerDetailViewModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrganizerDetailViewModel value)?  $default,){
final _that = this;
switch (_that) {
case _OrganizerDetailViewModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( OrganizerPage page,  Organizer? organizer,  bool isHost,  bool isMember,  List<PageEvent> upcomingEvents,  UserProfile? userProfile,  String? uid,  bool isAuthenticated)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrganizerDetailViewModel() when $default != null:
return $default(_that.page,_that.organizer,_that.isHost,_that.isMember,_that.upcomingEvents,_that.userProfile,_that.uid,_that.isAuthenticated);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( OrganizerPage page,  Organizer? organizer,  bool isHost,  bool isMember,  List<PageEvent> upcomingEvents,  UserProfile? userProfile,  String? uid,  bool isAuthenticated)  $default,) {final _that = this;
switch (_that) {
case _OrganizerDetailViewModel():
return $default(_that.page,_that.organizer,_that.isHost,_that.isMember,_that.upcomingEvents,_that.userProfile,_that.uid,_that.isAuthenticated);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( OrganizerPage page,  Organizer? organizer,  bool isHost,  bool isMember,  List<PageEvent> upcomingEvents,  UserProfile? userProfile,  String? uid,  bool isAuthenticated)?  $default,) {final _that = this;
switch (_that) {
case _OrganizerDetailViewModel() when $default != null:
return $default(_that.page,_that.organizer,_that.isHost,_that.isMember,_that.upcomingEvents,_that.userProfile,_that.uid,_that.isAuthenticated);case _:
  return null;

}
}

}

/// @nodoc


class _OrganizerDetailViewModel implements OrganizerDetailViewModel {
  const _OrganizerDetailViewModel({required this.page, required this.organizer, required this.isHost, required this.isMember, required  List<PageEvent> upcomingEvents, required this.userProfile, required this.uid, required this.isAuthenticated}): _upcomingEvents = upcomingEvents;
  

/// What every reader sees: the record the website draws from.
@override final  OrganizerPage page;
/// Who runs it and how to reach them, which the record leaves out; null
/// when it could not be read.
@override final  Organizer? organizer;
@override final  bool isHost;
@override final  bool isMember;
 final  List<PageEvent> _upcomingEvents;
@override List<PageEvent> get upcomingEvents {
  if (_upcomingEvents is EqualUnmodifiableListView) return _upcomingEvents;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_upcomingEvents);
}

@override final  UserProfile? userProfile;
@override final  String? uid;
@override final  bool isAuthenticated;

/// Create a copy of OrganizerDetailViewModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrganizerDetailViewModelCopyWith<_OrganizerDetailViewModel> get copyWith => __$OrganizerDetailViewModelCopyWithImpl<_OrganizerDetailViewModel>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrganizerDetailViewModel&&(identical(other.page, page) || other.page == page)&&(identical(other.organizer, organizer) || other.organizer == organizer)&&(identical(other.isHost, isHost) || other.isHost == isHost)&&(identical(other.isMember, isMember) || other.isMember == isMember)&&const DeepCollectionEquality().equals(other.upcomingEvents, _upcomingEvents)&&(identical(other.userProfile, userProfile) || other.userProfile == userProfile)&&(identical(other.uid, uid) || other.uid == uid)&&(identical(other.isAuthenticated, isAuthenticated) || other.isAuthenticated == isAuthenticated));
}


@override
int get hashCode {
    return Object.hash(runtimeType,page,organizer,isHost,isMember,const DeepCollectionEquality().hash(_upcomingEvents),userProfile,uid,isAuthenticated);
}

@override
String toString() {
    return 'OrganizerDetailViewModel(page: $page, organizer: $organizer, isHost: $isHost, isMember: $isMember, upcomingEvents: $upcomingEvents, userProfile: $userProfile, uid: $uid, isAuthenticated: $isAuthenticated)';
}


}

/// @nodoc
abstract mixin class _$OrganizerDetailViewModelCopyWith<$Res> implements $OrganizerDetailViewModelCopyWith<$Res> {
  factory _$OrganizerDetailViewModelCopyWith(_OrganizerDetailViewModel value, $Res Function(_OrganizerDetailViewModel) _then) = __$OrganizerDetailViewModelCopyWithImpl;
@override @useResult
$Res call({
 OrganizerPage page, Organizer? organizer, bool isHost, bool isMember, List<PageEvent> upcomingEvents, UserProfile? userProfile, String? uid, bool isAuthenticated
});


@override $OrganizerCopyWith<$Res>? get organizer;@override $UserProfileCopyWith<$Res>? get userProfile;

}
/// @nodoc
class __$OrganizerDetailViewModelCopyWithImpl<$Res>
    implements _$OrganizerDetailViewModelCopyWith<$Res> {
  __$OrganizerDetailViewModelCopyWithImpl(this._self, this._then);

  final _OrganizerDetailViewModel _self;
  final $Res Function(_OrganizerDetailViewModel) _then;

/// Create a copy of OrganizerDetailViewModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? page = null,Object? organizer = freezed,Object? isHost = null,Object? isMember = null,Object? upcomingEvents = null,Object? userProfile = freezed,Object? uid = freezed,Object? isAuthenticated = null,}) {
  return _then(_OrganizerDetailViewModel(
page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as OrganizerPage,organizer: freezed == organizer ? _self.organizer : organizer // ignore: cast_nullable_to_non_nullable
as Organizer?,isHost: null == isHost ? _self.isHost : isHost // ignore: cast_nullable_to_non_nullable
as bool,isMember: null == isMember ? _self.isMember : isMember // ignore: cast_nullable_to_non_nullable
as bool,upcomingEvents: null == upcomingEvents ? _self._upcomingEvents : upcomingEvents // ignore: cast_nullable_to_non_nullable
as List<PageEvent>,userProfile: freezed == userProfile ? _self.userProfile : userProfile // ignore: cast_nullable_to_non_nullable
as UserProfile?,uid: freezed == uid ? _self.uid : uid // ignore: cast_nullable_to_non_nullable
as String?,isAuthenticated: null == isAuthenticated ? _self.isAuthenticated : isAuthenticated // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of OrganizerDetailViewModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrganizerCopyWith<$Res>? get organizer {
    if (_self.organizer == null) {
    return null;
  }

  return $OrganizerCopyWith<$Res>(_self.organizer!, (value) {
    return _then(_self.copyWith(organizer: value));
  });
}/// Create a copy of OrganizerDetailViewModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserProfileCopyWith<$Res>? get userProfile {
    if (_self.userProfile == null) {
    return null;
  }

  return $UserProfileCopyWith<$Res>(_self.userProfile!, (value) {
    return _then(_self.copyWith(userProfile: value));
  });
}
}

// dart format on
