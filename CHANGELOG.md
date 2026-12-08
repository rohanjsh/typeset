# Changelog

All notable changes to this project are documented in this file.

## 3.0.0

First stable 3.x release: a rewrite of the parser and configuration API. **Upgrading from 2.x?** Follow the [Migration Guide](MIGRATION.md).

### Breaking changes since 2.3.0

- Underline is `__text__` (was `#text#`) and the escape character is `\` (was `¦`).
- `§text|url§` links and `text<24>` font sizes are removed. Raw URLs are linked automatically.
- Style and link parameters of `TypeSet` and `TypeSetEditingController` moved into `TypeSetConfig`.
- `StyleTypeEnum` is replaced by `TypesetFormatAction`; `TypesetReserved` is no longer exported.
- The `url_launcher` dependency is removed: handle taps with `linkRecognizerBuilder`.
- `*`, `_`, `__` and `~` no longer format inside a word: `snake_case_name` and `2*3*4` are shown as typed. Chinese, Japanese, Korean, Thai, Lao, Khmer and Myanmar text is exempt. This also differs from the 3.0.0 betas.
- TypeSet no longer depends on Material, so it behaves the same with `material_ui` and the SDK's Material library. Default link, code and marker colors follow the surrounding text color, not the theme.
- `TypeSetStyle.fromTheme(ThemeData)` from the betas is replaced by `TypeSetStyle.fromColors(...)`.
- Requires Flutter 3.22 / Dart 3.4.

### Fixed since 3.0.0-beta.4

- The Monospace menu action no longer inserts backslashes that show up in the code, and is hidden when the selection contains a backtick.
- Formatting a selection that contains a URL no longer breaks the link.
- The context menu offers only Monospace for part of a word.

## 3.0.0-beta.4

### Changed

- The parser reads formatting and AutoLink URLs in a single left-to-right pass (previously a second pass over the parsed text). A URL containing `*`, `_`, `~`, `` ` `` or `\` is now kept whole: `https://x.com/a_b_c` and `https://en.wikipedia.org/wiki/Foo_(bar)` are one link instead of a link plus formatting. A style marker right after a URL still closes an open style (`*see www.flutter.dev*`).
- AutoLink matches schemes case-insensitively (`Https://`, `HTTP://`, `WWW.`), as phone keyboards capitalise the first word.
- AutoLink trims a trailing `'` and `…`, and ends a URL at full-width/CJK punctuation (`https://x.dev，然后`).

### Fixed

- The text field (`TypeSetEditingController`) no longer stores every keystroke's text in the shared document cache, which filled it with half-typed messages and pushed out the ones that are shown again. It keeps only its own last result.
- Tapping an autolink now fires its recognizer, and links are exposed to screen readers (the recognizer is set on each text leaf).
- The editing controller paints exactly `controller.text` when it contains escapes (`\*`), so the caret no longer drifts.
- A rejected AutoLink URL no longer repeats its trailing punctuation (`www.flutter.dev.` → `..`).
- Linear time on adversarial input: runs of literal markers or escapes, runs of `**`/`__`, a URL followed by many `)`, and editor rendering of many escapes were quadratic.

### Notes

- Nested underline, strikethrough and links share one decoration thickness, colour and style (a Flutter `TextStyle` limit): a `decorationThickness` in `underlineStyle` also thickens a nested strikethrough. Documented on `TypeSetStyle.underlineStyle`; the example app no longer sets one.
- An inline `customValidator` closure (or a `TypeSetAutoLinkConfig` built inside `build()` with one) is a new object on every build, so the document cache can't reuse the parse. Create the config once, outside `build()`.

## 3.0.0-beta.3

Complete architecture rewrite with AST-based parser, config cascade, AutoLink, and LRU caching.

**Upgrading from v2.x?** Follow the [Migration Guide](MIGRATION.md).

## 2.3.0

### Added

- `TypeSetEditingController` for editing with inline formatting preview.
- Updated example app to include editing and context menu flows.

### Changed

- Added default URL launcher behavior for links.

## 2.2.0

### Added

- Link recognition callback support.

### Breaking changes

- `recognizer` renamed to `linkRecognizerBuilder`.

## 2.1.2

### Changed

- Dependency updates.

## 2.1.1

### Fixed

- Moved `mocktail` to `dev_dependencies`.

## 2.1.0

### Added

- `getTypesetContextMenus()` helper for text selection toolbars.

### Changed

- Default monospace font set to `Courier`.

### Breaking changes

- `TypeSet(inputText: "Foo")` changed to `TypeSet("Foo")`.

## 2.0.0

### Added

- Dynamic font sizing support.
- Explicit literal escaping support.

### Fixed

- Formatting behavior for strings with spaces.

### Breaking changes

- Underline marker changed from `//` to `#`.
- Link marker changed from `[]` style to `§text|url§`.
- Reserved-character escaping behavior updated.

## 1.0.3

### Changed

- Dependency updates.

## 1.0.2

### Changed

- Dependency and CI updates.

## 1.0.1+1

### Added

- `linkStyle`, `monospaceStyle`, and `recognizer` options.

## 1.0.0+4

### Changed

- README updates.

## 1.0.0+1

### Added

- First stable release.

## 0.1.0+23

### Added

- Asterisk-based bold support.

## 0.1.0+22

### Changed

- Screenshot update.

## 0.1.0+21

### Changed

- License set to Apache-2.0.

## 0.1.0+20

### Added

- `textAlign` support.

## 0.1.0+19

### Added

- String extension API.

## 0.1.0+18

### Added

- Initial WhatsApp-style formatting support.
