import 'package:catch_host_app/create/create_basics_body.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/widgets/create_step_layout.dart';
import 'package:flutter/widgets.dart';

/// Step one on a phone: What are you hosting?
class CreateBasicsScreen extends StatelessWidget {
  const CreateBasicsScreen({
    super.key,
    required this.state,
    required this.handlers,
  });

  final CreateFlowState state;
  final CreateHandlers handlers;

  /// The step's body, also the desktop editor's form.
  static Widget bodyFor(
    CreateFlowState state,
    CreateHandlers handlers, {
    bool showTitle = false,
  }) => CreateBasicsBody(
    state: state,
    showTitle: showTitle,
    onName: handlers.onName,
    onFormat: handlers.onFormat,
    onDescription: handlers.onDescription,
    onDistance: handlers.onDistance,
    onPace: handlers.onPace,
    onAddPhoto: handlers.onAddPhoto,
    onPhoto: handlers.onPhoto,
    onRetryPhotos: handlers.onRetryPhotos,
    onKindName: handlers.onKindName,
    onRunStyle: handlers.onRunStyle,
    onResult: handlers.onResult,
    onIncluded: handlers.onIncluded,
    onAccessibility: handlers.onAccessibility,
  );

  @override
  Widget build(BuildContext context) => CreateStepLayout(
    state: state,
    handlers: handlers,
    body: bodyFor(state, handlers),
  );
}
