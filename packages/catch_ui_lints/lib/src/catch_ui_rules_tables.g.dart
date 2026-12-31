// GENERATED CODE - DO NOT MODIFY BY HAND.
//
// Regenerate with:
//   node tool/design/build_lint_enforcement_tables.mjs

// Source: design/components/catch.components.json

// This file is deliberately dependency-free so the analyzer plugin can load it
// in a fresh isolate without importing application code.

const catchRawControlConstructors = <String>{
  'ActionChip',
  'AlertDialog',
  'AppBar',
  'Badge',
  'Card',
  'Checkbox',
  'CheckboxListTile',
  'Chip',
  'ChoiceChip',
  'CircularProgressIndicator',
  'CupertinoActivityIndicator',
  'CupertinoAlertDialog',
  'CupertinoCheckbox',
  'CupertinoNavigationBar',
  'FilterChip',
  'InputChip',
  'LinearProgressIndicator',
  'ListTile',
  'NavigationBar',
  'RawChip',
  'SliverAppBar',
  'TabBar',
};

const catchRawControlReplacements = <String, String>{
  'ActionChip': 'CatchChip',
  'AlertDialog': 'CatchDialog or showCatchAdaptiveDialog',
  'AppBar': 'CatchTopBar inside a CatchScreen',
  'Badge': 'CatchBadge',
  'Card': 'CatchSurface or CatchSectionCard',
  'Checkbox': 'CatchCheckboxInput',
  'CheckboxListTile': 'CatchCheckboxInput',
  'Chip': 'CatchChip',
  'ChoiceChip': 'CatchChip',
  'CircularProgressIndicator': 'CatchLoadingIndicator',
  'CupertinoActivityIndicator': 'CatchLoadingIndicator',
  'CupertinoAlertDialog': 'CatchDialog or showCatchAdaptiveDialog',
  'CupertinoCheckbox': 'CatchCheckboxInput',
  'CupertinoNavigationBar': 'CatchTopBar inside a CatchScreen',
  'FilterChip': 'CatchChip',
  'InputChip': 'CatchChip',
  'LinearProgressIndicator': 'CatchLoadingIndicator',
  'ListTile': 'CatchIndexRow',
  'NavigationBar': 'CatchPageTabBar or CatchTabBar',
  'RawChip': 'CatchChip',
  'SliverAppBar': 'a registered media-hero sliver or a subject CatchTopBar',
  'TabBar': 'CatchPageTabBar or CatchTabBar',
};

const catchRawButtonControlConstructors = <String>{
  'CupertinoButton',
  'CupertinoRadio',
  'CupertinoSearchTextField',
  'CupertinoSegmentedControl',
  'CupertinoSlider',
  'CupertinoSlidingSegmentedControl',
  'CupertinoSwitch',
  'CupertinoTextField',
  'CupertinoTextFormFieldRow',
  'DropdownButton',
  'DropdownButtonFormField',
  'DropdownMenu',
  'ElevatedButton',
  'FilledButton',
  'FloatingActionButton',
  'MenuAnchor',
  'OutlinedButton',
  'PopupMenuButton',
  'Radio',
  'RadioListTile',
  'RangeSlider',
  'SegmentedButton',
  'Slider',
  'Switch',
  'SwitchListTile',
  'TextButton',
  'TextField',
  'TextFormField',
};
