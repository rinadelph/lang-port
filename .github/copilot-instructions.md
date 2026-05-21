# lang-port: Code Porting Instructions

This repository contains a universal language porting methodology and reference library.

## When porting code between languages

1. Identify the source→target language pair
2. Read the pair config from `references/<source>-to-<target>.md`
3. Follow the Draft→Verify→Fix pipeline:
   - **Draft**: Faithful translation matching structure, fn names, field order, control flow. Does not need to compile.
   - **Verify**: Adversarial check against pair config rules (type maps, idiom maps, forbidden patterns)
   - **Fix**: Surgical edits for verifier findings
4. End each file with a PORT STATUS trailer

## Key rules
- Match source structure — same function names, field order, control flow
- Use pair config's type/idiom maps — don't invent your own mappings
- Leave `// TODO(port):` for uncertain translations
- Leave `// PERF(port):` where source used perf-specific idioms
- Never add dependencies not in the pair config
