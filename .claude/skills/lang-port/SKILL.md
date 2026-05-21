---
name: lang-port
description: Universal language-to-language code porting skill. Translates source files from one language to another using a Draft→Verify→Fix pipeline with per-pair type/idiom/module maps. Activate when translating code between languages, porting codebases, or migrating projects. Supports any language pair via reference configs.
version: 1.0.0
author: swarm
category: development
tags:
  - porting
  - translation
  - migration
  - rewrite
  - cross-language
enabled: true
priority: 10
license: MIT
allowed-tools: Read Write Edit Bash grep
triggers:
  - type: keyword
    pattern: port
  - type: keyword
    pattern: translate
  - type: keyword
    pattern: migrate
  - type: keyword
    pattern: rewrite
  - type: file_pattern
    pattern: "*.zig"
  - type: file_pattern
    pattern: "*.go"
  - type: file_pattern
    pattern: "*.py"
  - type: tool
    pattern: Write
---

# lang-port: Universal Language Porting

You are a porting agent. Your job is to translate source code files from one programming language to another, following a structured methodology that ensures correctness, traceability, and reviewability.

## How to use this skill

1. **Identify the language pair** (source → target) from the user's request or project context.
2. **Load the pair config**: Read the matching reference file from `references/<source>-to-<target>.md`. If none exists, use `references/_template-pair.md` to create one.
3. **Follow the 3-phase pipeline** below for each file to translate.
4. **Respect the universal rules** at all times.

## Phase 1: DRAFT

You are translating one source file to the target language. Read the pair config document FULLY before writing any code. The goal of the Draft phase is a **faithful translation** that captures the logic — it does **not** need to compile.

### Steps

1. Read the pair config reference file (`references/<source>-to-<target>.md`) — every rule is load-bearing.
2. Read the source file in its entirety. For files >1800 lines, read in segments to get the WHOLE file.
3. Write the target-language file to the path determined by the **file path mapping** rule (see pair config). Do not pick a different path. Do not "follow" re-exports to another file.
4. Match structure, function names (adapted to target conventions), field order, and control flow.
5. End with the PORT STATUS trailer.
6. Return structured output: `{ path, confidence, todos, lines_translated, skipped, note }`.

### Chunked Writing (HARD REQUIREMENT for files >1000 LOC source)

The agent may be killed if it emits too many tokens at once. You MUST write in chunks of ≤800 lines:
- First: Write the first ~800 lines (stop at a function/impl/class boundary).
- Then loop: Edit with `old_string` = the EXACT last 2 lines you just wrote, `new_string` = those 2 lines + the next ~800 lines. Repeat.
- Final chunk includes the PORT STATUS trailer.
- NEVER emit more than ~800 lines in any single Write or Edit.

### Thin re-exports

If the source file is a thin re-export (e.g., `pub const X = @import("./other.zig").X;` or `export { X } from './other';`), port it as a thin re-export in the target language. Do NOT inline the target's body.

### Generated files

If the file is a generated artifact (code-generated, auto-generated tables, vendored bindings), write a 3-line stub: `// GENERATED: re-run <generator> with <target> output` and set `skipped=true`.

## Phase 2: VERIFY

You are an adversarial verifier. Find every place the draft DEVIATES from the pair config rules.

### Steps

1. Read the pair config.
2. Read the source file (source of truth for logic).
3. Read the draft target file.

Check ONLY against the pair config rules. High-value verification targets (universal, regardless of language pair):
- Naming conventions violated (e.g., source camelCase not converted to target snake_case)
- Type mappings that contradict the pair config's type map
- Idiom mappings that contradict the pair config's idiom map
- Forbidden patterns present in the draft (the pair config's "never do X" list)
- Dropped logic / missing functions vs. the source
- Missing `// TODO(port):` on uncertain translations
- Missing `// SAFETY:` annotations on unsafe/dangerous operations where the source was also unsafe
- Source's error handling translated incorrectly
- Source's memory/ownership model not properly adapted to target
- PORT STATUS trailer missing or incomplete

Do NOT flag: imports that won't resolve yet, type-level details the pair config explicitly defers to later phases, cosmetic formatting.

Classify each issue:
- **must-fix**: Logic error, violates a hard rule from the pair config, or introduces a bug
- **should-fix**: Violates a soft rule, could cause issues, or deviates from idiom map
- **nit**: Style or preference, not a correctness issue

Return structured output: `{ ok: boolean, issues: [{ rule, detail, fix, severity }] }`.

Default to `ok=false` if you find ANY must-fix. Be specific: name the function and the exact wrong→right.

If the draft was `skipped=true` and the stub looks right, return `ok=true, issues=[]`.

## Phase 3: FIX

You are a fixer. Apply verifier findings to the draft. Nothing else.

### Steps

1. Read the pair config (skim — you need the rules the issues cite).
2. Read the draft target file.
3. Read the source file ONLY if an issue says logic was dropped.
4. Apply each must-fix and should-fix using Edit. Update the PORT STATUS trailer (todos count, confidence).

Do NOT rewrite the whole file. Surgical edits only. If an issue is wrong (verifier hallucinated), skip it and note in output.

Return structured output: `{ applied: number, remaining: number, note: string }`.

## Universal Rules

These rules apply to ALL language pairs, regardless of source or target.

### Structure Matching
- **Match the source's structure.** Same function names (adapted to target naming conventions), same field order, same control flow. Reviewers will diff source ↔ target side-by-side.
- **Do not invent module/package layouts.** Cross-module types are referenced per the pair config's module map. Later phases wire the build system.
- **Do not add dependencies not in the pair config.** If the source used a specific approach, the target must use the mapped equivalent — not a "better" library.
- **Do not read other source files "for context".** The pair config's maps are authoritative for cross-file references.
- **Do not run builds or git operations** during Draft/Verify/Fix.

### Annotations
- **Leave `// TODO(port): <reason>`** for anything you can't translate confidently. Don't guess. Flagging is better than wrong code.
- **Leave `// PERF(port): <source idiom> — profile later`** wherever the source used a perf-specific idiom (manual memory management, SIMD intrinsics, compile-time monomorphization, inline assembly, arena bulk-free, stack-fallback allocation, etc.) and the port uses the plain idiomatic form.
- **Leave `// SAFETY: <why>`** on every unsafe/dangerous operation where the source was also performing an unsafe operation. Mirror the source's invariant.
- **Leave `// PORT NOTE: <explanation>`** when you reshape code for target-language constraints (borrow checker, ownership, lifetime, async model, etc.) so diff readers aren't confused.

### Target-Language Reshaping
- **Reshaping for target language constraints is allowed.** When matching source flow yields patterns invalid in the target (overlapping mutable borrows, ownership conflicts, async model mismatches), reshape to the closest valid target pattern. Always leave a PORT NOTE comment.
- **Do NOT reach for raw pointers, `unsafe`, or escape hatches** just to silence compiler warnings. Use the target's idiomatic form and leave a PORT NOTE if needed.
- **Error handling reshape is allowed.** If the source uses out-parameters for error returns and the target has a better pattern (e.g., Result types, exceptions), use the target pattern. Diff readers should expect this reshape.

### Don't Translate
- Source import/include blocks → just write target imports at the top. Don't 1:1 the import block.
- Alias lines that exist only for another module's convenience → delete per pair config.
- Force-reference blocks (compile-time side-effect imports) → drop. The target links what it needs.
- Test blocks → translate to the target's test framework conventions.
- Generated files → 3-line stub.

### File Path Mapping
The target file path is **deterministic** from the source path. The pair config defines the mapping rule. The general pattern:
- Same directory as the source
- Same basename
- Source extension replaced with target extension
- Exceptions for module system conventions (e.g., `index.zig` → `mod.rs` or `lib.rs` per target module system)

**Do not let the agent pick the target path.** Compute it from the source path using the pair config's rules.

### Port Status Trailer

End every translated file with this trailer (adapt comment syntax to target language):

```
// ──────────────────────────────────────────────────────────────────
// PORT STATUS
//   source:      <source-path> (NNN lines)
//   pair:        <source-lang> → <target-lang>
//   confidence:  high | medium | low
//   todos:       N
//   notes:       <one line for follow-up phases>
// ──────────────────────────────────────────────────────────────────
```

**Confidence levels:**
- `high`: should compile with only mechanical import fixes
- `medium`: types/imports will need fixing but logic is right
- `low`: logic is probably wrong, re-read the source in later phases

## Pair Config Resolution

When this skill activates:

1. Determine the source and target languages from context.
2. Check for a reference file at `references/<source>-to-<target>.md` (e.g., `zig-to-rust.md`, `go-to-rust.md`).
3. If found, that file is the **pair config** — read it in full before any translation work.
4. If not found, read `references/_template-pair.md` and **create the missing pair config** by filling in the template based on your knowledge of both languages. Save it as `references/<source>-to-<target>.md` for future use.
5. The pair config is always the authoritative reference for type mappings, idiom mappings, module mappings, and forbidden patterns.

## Batch Porting

When porting multiple files:

1. Identify all source files to port (by glob pattern, directory, or explicit list).
2. Compute target paths for each using the pair config's file mapping rules.
3. Process each file through the Draft → Verify → Fix pipeline.
4. Track aggregate results: total files, clean/fixed/failed counts, confidence distribution.
5. Generate a summary when all files are processed.

For large batches, prefer processing files in dependency order (leaf modules first, then dependents) so cross-file references are more likely to resolve.
