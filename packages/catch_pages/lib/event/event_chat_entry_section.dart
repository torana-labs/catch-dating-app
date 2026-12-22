import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the guest has an event chat to open, or a failed read to retry.
/// Someone without a place is refused, and sees nothing about it.
bool eventChatEntryShows(AsyncValue<EventChatAccess> access) =>
    access.hasValue || (access.hasError && !_isRefused(access.error));

bool _isRefused(Object? error) =>
    error is PermissionException || error is DocumentNotFoundException;

class EventChatEntrySection extends ConsumerWidget {
  const EventChatEntrySection({super.key, required this.eventId});
  final String eventId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = eventChatAccessProvider(eventId);
    return CatchAsyncBoundary<EventChatAccess>(
      value: ref.watch(provider),
      retainDataOn: const {},
      loadingBuilder: (_) => const SizedBox.shrink(),
      errorBuilder: (_, error, _, retry) => _isRefused(error)
          ? const SizedBox.shrink()
          : CatchLocalizedErrorState(
              error,
              mode: CatchErrorStateMode.compact,
              onRetry: retry,
              retryLabel: context.l10n.eventChatRefresh,
            ),
      onRetry: () => ref.invalidate(provider),
      builder: (context, access) => CatchSection.fieldRows(
        children: [
          CatchField.nav(
            copy: catchFieldCopy(context.l10n),
            title: context.l10n.eventChatTitle,
            body: access.isRoomOpen
                ? context.l10n.eventChatEntryBody
                : context.l10n.eventChatGuestWaiting,
            emphasis: CatchFieldEmphasis.title,
            icon: CatchIcons.chat,
            onTap: () => context.pushNamed(
              Routes.eventChatScreen.name,
              pathParameters: {'eventId': eventId},
            ),
          ),
        ],
      ),
    );
  }
}
