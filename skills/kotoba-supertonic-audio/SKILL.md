---
name: kotoba-supertonic-audio
description: Add or regenerate Kotoba's Japanese audio samples with the local Supertonic CLI and connect them to learning rows and the listening game.
---

Read [the audio guide](../../documentation/AUDIO.md). Keep the Japanese input and any reviewed hiragana tied to the catalog ID. Check the source phrase before generating a clip.

Use `tools/generate_audio.py` to synthesize clips and `tools/pack_audio.py` to update `assets/audio/kotoba.pak`. Keep assigned voices for targeted revisions and use `--randomize` when a new distribution is requested. Mark a concrete realization of a placeholder pattern with `example` so listening exercises can skip it. Confirm that Godot can play the corresponding clip from the pack.
