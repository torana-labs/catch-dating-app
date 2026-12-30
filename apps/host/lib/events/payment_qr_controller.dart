import 'package:catch_platform/device/qr_picture.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'payment_qr_controller.g.dart';

/// What came of choosing a picture: [chosen] is false when the host backed
/// out, and [text] is null when the picture holds no code.
typedef PaymentQrPicture = ({bool chosen, String? text});

/// Lets the host choose a picture and reads the QR code in it, or null where
/// pictures cannot be read (a browser).
@riverpod
Future<PaymentQrPicture> Function()? paymentQrPicture(Ref ref) {
  final read = ref.watch(qrPictureReaderProvider);
  if (read == null) return null;
  return () async {
    final picture = await ref.read(imageUploadRepositoryProvider).pickImage();
    return picture == null
        ? (chosen: false, text: null)
        : (chosen: true, text: await read(picture.path));
  };
}
