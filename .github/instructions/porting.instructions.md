---
applyTo: "references/**"
---

# Porting Reference Files

These files define type maps, idiom maps, module maps, forbidden patterns, and naming conventions for translating between specific language pairs. They are the authoritative reference for the porting agent.

## When editing or creating reference files

- Follow the template in `references/_template-pair.md`
- Name files as `<source>-to-<target>.md` (e.g., `zig-to-rust.md`)
- Include all required sections: module map, type map, idiom map, forbidden patterns, naming conventions, memory model, concurrency, FFI, platform conditionals, don't-translate list, target-specific additions
- Keep pair configs concise and specific — every rule is load-bearing
- Test with real code before committing
