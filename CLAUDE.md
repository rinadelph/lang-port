# lang-port

Universal language-to-language code porting skill using a Draft→Verify→Fix pipeline with per-pair type/idiom/module maps.

## What this is

A methodology and reference library for translating codebases from one language to another. Derived from Bun's Zig→Rust port (705K LOC, 99.8% test pass rate).

## Usage

- Invoke `/lang-port` to activate the skill
- Or: the skill auto-loads when you mention porting, translating, or migrating code

## Quick reference

- Pair configs: `references/<source>-to-<target>.md`
- Template for new pairs: `references/_template-pair.md`
- Available pairs: zig→rust, go→rust, python→go
- File discovery: `scripts/port-batch.sh`

## Conventions

- Keep pair configs under 300 lines; move large type/idiom maps into separate reference files if needed
- New language pairs: copy `_template-pair.md`, fill in sections, save as `<source>-to-<target>.md`
- All pair configs are markdown — no code execution required
