// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_note.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_OrganizerNote _$OrganizerNoteFromJson(Map<String, dynamic> json) =>
    _OrganizerNote(
      id: json['id'] as String,
      text: json['text'] as String,
      pinned: json['pinned'] as bool,
      createdAt: const TimestampConverter().fromJson(json['createdAt']),
    );

Map<String, dynamic> _$OrganizerNoteToJson(_OrganizerNote instance) =>
    <String, dynamic>{
      'id': instance.id,
      'text': instance.text,
      'pinned': instance.pinned,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
    };
