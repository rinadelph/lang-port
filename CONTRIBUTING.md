# Contributing to lang-port

Thank you for your interest in improving lang-port!

## Adding a new language pair

This is the most valuable contribution you can make.

1. Copy `references/_template-pair.md` to `references/<source>-to-<target>.md`
2. Fill in every section. Be specific — every rule is load-bearing for the porting agent.
3. Test your config by porting at least one real file through the Draft→Verify→Fix pipeline.
4. Submit a pull request with:
   - The new pair config
   - A brief description of what was tested
   - Any patterns that were hard to map

## Improving an existing pair config

- Add missing type mappings, idiom patterns, or forbidden patterns you discovered during a port
- Fix incorrect mappings (include the source code pattern that revealed the error)
- Add examples to ambiguous mappings

## Quality standards for pair configs

- **Be specific**: "Use `T::try_from(x).unwrap()` for narrowing casts" — not "Be careful with casts"
- **Be complete**: Cover the common patterns first, then the edge cases
- **Be correct**: Every mapping should compile or be explicitly marked as "needs manual fixup"
- **Reference real code**: Include source language examples where the pattern is non-obvious

## General contributions

- Bug fixes to `scripts/port-batch.sh`
- Improvements to the SKILL.md methodology
- Documentation improvements

## Pull request process

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request with a clear description

All contributions are licensed under MIT.
