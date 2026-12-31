part of 'ordered_photo_picker.dart';

enum OrderedPhotoStatus { ready, queued, uploading, failed }

class OrderedPhotoPreview {
  const OrderedPhotoPreview({
    required this.id,
    this.bytes,
    this.imageUrl,
    this.status = OrderedPhotoStatus.ready,
    this.progress,
    this.error,
  });

  final String id;
  final Uint8List? bytes;
  final String? imageUrl;
  final OrderedPhotoStatus status;
  final double? progress;
  final Object? error;
}
