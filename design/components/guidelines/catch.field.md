Text, phone, number, choice and code entry with the label, help and error built in.

**Registry:** `catch.field` · Flutter and React: `CatchField` · In this system: `Catch.Field`

## When to use
Always give a `label` (search fields excepted). Put help under the field, not in the placeholder. Errors say what to do.

## Which one
In Flutter each kind of value has its own field, with `label`, `help`, `error` and `optional` on all of them and `onChanged: null` to lock it:

- `CatchTextField` for words. Say what it is for with `mode` (a name, an email, a web address, a handle, a code); `CatchTextField.paragraph` for more than a line.
- `CatchNumberField` for a number, with its `unit`; `signed` where it may be below zero.
- `CatchMoneyField` for an amount, in the currency's smallest coin.
- `CatchStepperField` for a small count people step through.
- `CatchDateField` and `CatchTimeField` for a day and a time. They open the phone's own picker, so neither can be typed.
- `CatchDurationField` for how long something takes, from steps that make sense for it. Its label never names a unit.
- `CatchChoiceField` for one of 3 or more choices in a list. A list over 15 opens with a search.
- `CatchMultiChoiceField` for several choices at once. Up to 8 stay in view as chips; a longer list opens in a sheet.
- `CatchPickerField` for a value with a picker of its own, such as a place on a map.
- `CurrencyField`, `TimeZoneField` and `PhoneNumberField`, in `catch_platform/forms`, for a currency picked by name, a time zone picked by its city and a phone number. `PhoneNumberField` draws the kit's `CatchPhoneField`.
- `CatchControlField` for a control that is no box: a strip of days, a row of choices, a set of photos. It gives it the same label, help and error.

A form puts one `CatchFormScope` around its fields with the limits of each, and a field finds its own by `field:`. In the apps the limits come from the data contract through `.limits` (`catch_platform/forms/contract_limits.dart`); a page adds `.needed` or `.whenGiven` where it asks for more or less than its draft does. The standard words (Cancel, Saving…) come from the app's root, so a field takes no `copy`.

`CatchField.input` and its relatives still work and are being replaced.

## What you provide
`label`, `help`, `error`, `kind` (text, phone, number, email, textarea, select, date, search, code), `size` (lg 52, md 44), `prefix`, `suffix`, `leadingIcon`, `counter` with `maxLength`, `options`, `length`, plus the usual input props.

## How it adapts
White on day and on tiles, the raised night tile on dark. Search fields are pills on the grey tile.

## States and motion
Rest, focus (2 px ink ring), filled, error (coral ring and message), disabled.

<!-- generated:flutter:start -->
## Flutter

`catch.field`:
- `CatchField.read`
- `CatchField.content`
- `CatchField.nav`
- `CatchField.action`
- `CatchField.toggle`
- `CatchField.input`
- `CatchField.inputActions`
- `CatchField.control`
- `CatchField.choices`
- `CatchField.optionCards`
- `CatchField.stepper`
- `CatchField.add`
- `CatchField.select`
`catch.search_field`:
- `CatchSearchField`
- `CatchSearchField.expanding`
<!-- generated:flutter:end -->

## Replaces
43 hand-drawn inputs in 22 looks; catch.search_field and catch.code_input become kinds.
