// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'organizer_note.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$OrganizerNote {

 String get id; String get text;/// Shown first; a page has at most one.
 bool get pinned;@TimestampConverter() DateTime get createdAt;
/// Create a copy of OrganizerNote
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrganizerNoteCopyWith<OrganizerNote> get copyWith => _$OrganizerNoteCopyWithImpl<OrganizerNote>(this as OrganizerNote, _$identity);

  /// Serializes this OrganizerNote to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OrganizerNote;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrganizerNote&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.pinned, _this.pinned) || other.pinned == _this.pinned)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OrganizerNote;
  return Object.hash(runtimeType,_this.id,_this.text,_this.pinned,_this.createdAt);
}

@override
String toString() {
  final _this = this as OrganizerNote;
  return 'OrganizerNote(id: ${_this.id}, text: ${_this.text}, pinned: ${_this.pinned}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $OrganizerNoteCopyWith<$Res>  {
  factory $OrganizerNoteCopyWith(OrganizerNote value, $Res Function(OrganizerNote) _then) = _$OrganizerNoteCopyWithImpl;
@useResult
$Res call({
 String id, String text, bool pinned,@TimestampConverter() DateTime createdAt
});




}
/// @nodoc
class _$OrganizerNoteCopyWithImpl<$Res>
    implements $OrganizerNoteCopyWith<$Res> {
  _$OrganizerNoteCopyWithImpl(this._self, this._then);

  final OrganizerNote _self;
  final $Res Function(OrganizerNote) _then;

/// Create a copy of OrganizerNote
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? text = null,Object? pinned = null,Object? createdAt = null,}) {
  return _then(OrganizerNote(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,pinned: null == pinned ? _self.pinned : pinned // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [OrganizerNote].
extension OrganizerNotePatterns on OrganizerNote {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrganizerNote value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrganizerNote() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrganizerNote value)  $default,){
final _that = this;
switch (_that) {
case _OrganizerNote():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrganizerNote value)?  $default,){
final _that = this;
switch (_that) {
case _OrganizerNote() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String text,  bool pinned, @TimestampConverter()  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrganizerNote() when $default != null:
return $default(_that.id,_that.text,_that.pinned,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String text,  bool pinned, @TimestampConverter()  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _OrganizerNote():
return $default(_that.id,_that.text,_that.pinned,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String text,  bool pinned, @TimestampConverter()  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _OrganizerNote() when $default != null:
return $default(_that.id,_that.text,_that.pinned,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OrganizerNote implements OrganizerNote {
  const _OrganizerNote({required this.id, required this.text, required this.pinned, @TimestampConverter() required this.createdAt});
  factory _OrganizerNote.fromJson(Map<String, dynamic> json) => _$OrganizerNoteFromJson(json);

@override final  String id;
@override final  String text;
/// Shown first; a page has at most one.
@override final  bool pinned;
@override@TimestampConverter() final  DateTime createdAt;

/// Create a copy of OrganizerNote
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrganizerNoteCopyWith<_OrganizerNote> get copyWith => __$OrganizerNoteCopyWithImpl<_OrganizerNote>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrganizerNoteToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrganizerNote&&(identical(other.id, id) || other.id == id)&&(identical(other.text, text) || other.text == text)&&(identical(other.pinned, pinned) || other.pinned == pinned)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,text,pinned,createdAt);
}

@override
String toString() {
    return 'OrganizerNote(id: $id, text: $text, pinned: $pinned, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$OrganizerNoteCopyWith<$Res> implements $OrganizerNoteCopyWith<$Res> {
  factory _$OrganizerNoteCopyWith(_OrganizerNote value, $Res Function(_OrganizerNote) _then) = __$OrganizerNoteCopyWithImpl;
@override @useResult
$Res call({
 String id, String text, bool pinned,@TimestampConverter() DateTime createdAt
});




}
/// @nodoc
class __$OrganizerNoteCopyWithImpl<$Res>
    implements _$OrganizerNoteCopyWith<$Res> {
  __$OrganizerNoteCopyWithImpl(this._self, this._then);

  final _OrganizerNote _self;
  final $Res Function(_OrganizerNote) _then;

/// Create a copy of OrganizerNote
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? text = null,Object? pinned = null,Object? createdAt = null,}) {
  return _then(_OrganizerNote(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,pinned: null == pinned ? _self.pinned : pinned // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
