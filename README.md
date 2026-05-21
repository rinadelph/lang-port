# lang-port

Universal language-to-language code porting methodology with a Draft→Verify→Fix pipeline and per-pair type/idiom/module maps.

**Derived from Bun's Zig→Rust rewrite** — the same methodology that ported 705K LOC of Zig to Rust with a 99.8% test pass rate.

## How it works

lang-port uses a **3-phase pipeline per file**, proven at scale:

| Phase | Purpose | Output |
|-------|---------|--------|
| **Draft** | Faithful translation matching source structure | `.rs`/`.go`/etc. file next to source — does NOT need to compile |
| **Verify** | Adversarial check against pair config rules | Structured findings: must-fix / should-fix / nit |
| **Fix** | Surgical edits for verifier findings | Updated file with PORT STATUS trailer |

Every translated file ends with a **PORT STATUS trailer** — machine-readable, diff-friendly metadata:

```
// ──────────────────────────────────────────────────────────────────
// PORT STATUS
//   source:      src/http/server.zig (342 lines)
//   pair:        zig → rust
//   confidence:  high
//   todos:       2
//   notes:       arena allocator replaced with global, profile in Phase B
// ──────────────────────────────────────────────────────────────────
```

## Supported language pairs

| Source → Target | Status | Reference file |
|----------------|--------|---------------|
| Zig → Rust | Complete | `references/zig-to-rust.md` |
| Go → Rust | Starter | `references/go-to-rust.md` |
| Python → Go | Starter | `references/python-to-go.md` |

Add new pairs by copying `references/_template-pair.md`.

## What's in a pair config

Each pair config defines:

- **Module map** — how source imports map to target modules
- **Type map** — how source types map to target types
- **Idiom map** — how source patterns translate (e.g., `defer` → `impl Drop`, `comptime` → generics)
- **Forbidden patterns** — things that must NEVER appear in target code
- **Naming conventions** — how to adapt naming across languages
- **Memory/ownership model** — how the source's memory model adapts
- **Concurrency model** — how async/threading maps
- **FFI/interop** — how extern declarations translate
- **Platform conditionals** — compile-time OS checks → target conditionals
- **Don't translate** — source patterns to drop, not translate
- **Target-specific additions** — things the target requires that the source doesn't have

## Quick start

### With Claude Code

```bash
# The skill auto-activates on keywords: port, translate, migrate, rewrite
# Or invoke it directly:
/lang-port
```

### With OpenAI Codex

```bash
# AGENTS.md is auto-loaded; skill available at:
.agents/skills/lang-port/SKILL.md
```

### With Open Code

```bash
# AGENTS.md + opencode.json auto-loaded; instruction files configured
```

### With GitHub Copilot

```bash
# .github/copilot-instructions.md auto-loaded for the repository
```

### Manual usage

1. Read `references/<source>-to-<target>.md` for your language pair
2. Follow the Draft→Verify→Fix pipeline from the pair config
3. End each file with a PORT STATUS trailer

## Batch porting

```bash
# Discover all source files
./scripts/port-batch.sh src/ .zig

# Output: JSON array of { "source": "path", "loc": N }
```

## Project structure

```
lang-port/
├── CLAUDE.md                              # Claude Code project instructions
├── AGENTS.md                              # Codex / Open Code instructions
├── .claude/skills/lang-port/SKILL.md      # Claude Code skill definition
├── .agents/skills/lang-port/SKILL.md      # Codex skill definition
├── .github/copilot-instructions.md        # GitHub Copilot instructions
├── .github/instructions/                  # Path-specific Copilot instructions
├── opencode.json                          # Open Code configuration
├── references/
│   ├── _template-pair.md                  # Template for new language pairs
│   ├── zig-to-rust.md                     # Zig→Rust (derived from Bun's PORTING.md)
│   ├── go-to-rust.md                      # Go→Rust starter
│   └── python-to-go.md                    # Python→Go starter
└── scripts/
    └── port-batch.sh                      # File discovery helper
```

## Creating a new language pair

1. Copy `references/_template-pair.md` to `references/<source>-to-<target>.md`
2. Fill in each section based on your knowledge of both languages
3. Test with a small file first
4. Iterate on the config as you encounter patterns not yet mapped

## Contributing

Contributions welcome — especially new language pair configs. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT

## Acknowledgments

Methodology derived from [Bun](https://github.com/oven-sh/bun)'s Zig→Rust porting guide by Jarred Sumner and the Bun team. The original `PORTING.md` is available in the [Bun repository](https://github.com/oven-sh/bun/blob/claude/phase-a-port/docs/PORTING.md).
