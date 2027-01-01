// GENERATED CODE - DO NOT MODIFY BY HAND.
//
// Regenerate with:
//   node tool/design/build_lint_enforcement_tables.mjs

// Source: design/components/catch.components.json

// This file is deliberately dependency-free so the analyzer plugin can load it
// in a fresh isolate without importing application code.

const catchRawControlConstructors = <String>{
  'ActionChip',
  'AppBar',
  'Badge',
  'Card',
  'Checkbox',
  'CheckboxListTile',
  'Chip',
  'ChoiceChip',
  'CircularProgressIndicator',
  'CupertinoActivityIndicator',
  'CupertinoCheckbox',
  'CupertinoNavigationBar',
  'FilterChip',
  'InputChip',
  'RawChip',
  'SliverAppBar',
};

const catchRawControlReplacements = <String, String>{
  'ActionChip': 'CatchChip',
  'AppBar': 'CatchTopBar inside a CatchScreen',
  'Badge': 'CatchBadge',
  'Card': 'CatchSurface or CatchSectionCard',
  'Checkbox': 'CatchCheckboxInput',
  'CheckboxListTile': 'CatchCheckboxInput',
  'Chip': 'CatchChip',
  'ChoiceChip': 'CatchChip',
  'CircularProgressIndicator': 'CatchLoadingIndicator',
  'CupertinoActivityIndicator': 'CatchLoadingIndicator',
  'CupertinoCheckbox': 'CatchCheckboxInput',
  'CupertinoNavigationBar': 'CatchTopBar inside a CatchScreen',
  'FilterChip': 'CatchChip',
  'InputChip': 'CatchChip',
  'RawChip': 'CatchChip',
  'SliverAppBar': 'a registered media-hero sliver or a subject CatchTopBar',
};

const catchRawButtonControlConstructors = <String>{
  'CupertinoButton',
  'CupertinoSearchTextField',
  'CupertinoSwitch',
  'CupertinoTextField',
  'CupertinoTextFormFieldRow',
  'DropdownButton',
  'ElevatedButton',
  'FilledButton',
  'FloatingActionButton',
  'MenuAnchor',
  'OutlinedButton',
  'PopupMenuButton',
  'Radio',
  'RangeSlider',
  'SegmentedButton',
  'Slider',
  'Switch',
  'SwitchListTile',
  'TextButton',
  'TextField',
  'TextFormField',
};
