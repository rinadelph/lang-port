# lang-port

Universal language-to-language code porting skill using a Draft→Verify→Fix pipeline with per-pair type/idiom/module maps. Derived from Bun's Zig→Rust port (705K LOC).

## Usage

This project is a skill/reference library. To use it:
1. Read the skill definition in `.agents/skills/lang-port/SKILL.md`
2. Load the appropriate pair config from `references/<source>-to-<target>.md`
3. Follow the Draft→Verify→Fix pipeline for each file

## Quick reference

- Pair configs: `references/<source>-to-<target>.md`
- Template for new pairs: `references/_template-pair.md`
- Available pairs: zig→rust, go→rust, python→go
- File discovery: `scripts/port-batch.sh`

## Conventions

- New language pairs: copy `_template-pair.md`, fill in sections, save as `<source>-to-<target>.md`
- All pair configs are markdown — no code execution required
