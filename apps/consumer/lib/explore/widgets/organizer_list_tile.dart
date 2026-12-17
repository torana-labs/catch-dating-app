import 'dart:async';

import 'package:catch_consumer_app/explore/explore_organizer_display_state.dart';
import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/organizers/actions/organizer_follow_controller.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/pages/organizer/organizer_authority_badge.dart';
import 'package:catch_dating_app/pages/organizer/organizer_host_identity_row.dart';
import 'package:catch_dating_app/pages/organizer/organizer_placeholder_cover.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

part 'organizer_list_tile_parts/avatar_chip.dart';
part 'organizer_list_tile_parts/directory_card.dart';
part 'organizer_list_tile_parts/organizer_image.dart';
