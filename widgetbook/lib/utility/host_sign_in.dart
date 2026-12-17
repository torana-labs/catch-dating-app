import 'package:catch_host_app/onboarding/sign_in_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';

import '../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/Onboarding/Sign in';

Widget _phone(Widget body, {double textScale = 1}) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: CatchRoot(child: CatchScreen(bodyScrolls: false, body: body)),
    ),
  ),
);

HostSignInBody _body({
  String phone = '',
  bool canSend = false,
  bool sending = false,
  String? phoneError,
  String? sendError,
  bool codeSent = false,
  String code = '',
  int secondsUntilResend = 0,
  bool resending = false,
  bool verifying = false,
  String? verifyError,
  String? resendError,
}) => HostSignInBody(
  countryCode: '+91',
  phoneController: TextEditingController(text: phone),
  canSend: canSend,
  sending: sending,
  phoneError: phoneError,
  sendError: sendError,
  onCountryChanged: (_) {},
  onPhoneChanged: (_) {},
  onSend: () {},
  onGetCatch: () {},
  termsUri: Uri.parse('https://example.com/terms'),
  privacyUri: Uri.parse('https://example.com/privacy'),
  onOpenLink: (_) {},
  codeSent: codeSent,
  displayPhoneNumber: '+91 98765 43210',
  codeController: TextEditingController(text: code),
  secondsUntilResend: secondsUntilResend,
  canResend: codeSent && secondsUntilResend == 0 && !resending,
  resending: resending,
  verifying: verifying,
  verifyError: verifyError,
  resendError: resendError,
  onCodeChanged: (_) {},
  onCodeSubmitted: (_) {},
  onResend: () {},
  onChangeNumber: verifying ? null : () {},
);

@widgetbook.UseCase(
  name: 'The number, before a code is sent',
  type: HostSignInBody,
  path: _path,
)
Widget hostSignInPhoneStates(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'HostSignInBody',
      catalogId: 'host.sign_in_phone',
      children: [
        WidgetbookPageStateCard(label: 'Empty', child: _phone(_body())),
        WidgetbookPageStateCard(
          label: 'A number that can be sent',
          child: _phone(_body(phone: '9876543210', canSend: true)),
        ),
        WidgetbookPageStateCard(
          label: 'Not a number yet',
          child: _phone(
            _body(phone: '98765', phoneError: 'Enter a valid phone number.'),
          ),
        ),
        WidgetbookPageStateCard(
          label: 'Sending',
          child: _phone(_body(phone: '9876543210', sending: true)),
        ),
        WidgetbookPageStateCard(
          label: 'The send failed',
          child: _phone(
            _body(
              phone: '9876543210',
              canSend: true,
              sendError: 'Too many tries. Wait a minute and try again.',
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'The code, once it is on its way',
  type: HostSignInBody,
  path: _path,
)
Widget hostSignInCodeStates(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'HostSignInBody',
      catalogId: 'host.sign_in_code',
      children: [
        WidgetbookPageStateCard(
          label: 'Counting down',
          child: _phone(_body(codeSent: true, secondsUntilResend: 42)),
        ),
        WidgetbookPageStateCard(
          label: 'Send again ready',
          child: _phone(_body(codeSent: true, code: '137')),
        ),
        WidgetbookPageStateCard(
          label: 'Checking',
          child: _phone(_body(codeSent: true, code: '137289', verifying: true)),
        ),
        WidgetbookPageStateCard(
          label: 'The code was refused',
          child: _phone(
            _body(
              codeSent: true,
              code: '137289',
              verifyError: 'That code did not match. Try again.',
            ),
          ),
        ),
        WidgetbookPageStateCard(
          label: 'A new code could not be sent',
          child: _phone(
            _body(
              codeSent: true,
              resendError: 'Too many tries. Wait a minute and try again.',
            ),
          ),
        ),
        WidgetbookPageStateCard(
          label: 'Counting down at 2× text',
          child: _phone(
            _body(codeSent: true, secondsUntilResend: 42),
            textScale: 2,
          ),
        ),
      ],
    );
