---
name: kotoba-learning-content
description: Edit Kotoba's native Godot learning screens, SK/EN catalog and reading modes, or adapt its responsive navigation and practice flows.
---

Start with [the project map](../../documentation/STRUCTURE.md). Preserve source IDs when changing the catalog. Audio resources, custom overrides, and review progress use those IDs.

Route UI text through `Store.t(sk, en)`, vocabulary and topic text through `Store.localized(row)`, and Japanese readings through `Store.japanese(row)`. Keep native symbols visible where the screen teaches the symbols themselves.

Make corrections in `data/catalog_fixes.json` so they survive a fresh import. Put new terms in `data/extra_words.json`. Train levels use parallel `tiles` and `kana_tiles` arrays. Preserve the same boundaries and order in both.

For changes to training, check the normal entry through the navigation and keep the current exercise usable when the language or reading mode switches. For layout changes, check both desktop and narrow-window navigation.
