# <Source Language> → <Target Language> Porting Config

You are translating one <source> file to <target>. Read this whole document before
writing any code. The goal of the Draft phase is a **faithful** translation that
captures the logic — it does **not** need to compile. Later phases make it compile
module-by-module.

## File path mapping

Rules for computing the target file path from the source file path.

| Source pattern | Target pattern | Notes |
|---|---|---|
| `src/<area>/<file>.<src_ext>` | `src/<area>/<file>.<tgt_ext>` | default: same dir, same basename, swap extension |
| *(add module-system exceptions here)* | | |

## Module map

How source imports map to target modules/packages.

| Source import | Target module | Notes |
|---|---|---|
| *(fill in per pair)* | | |

If it's not in this table: use the target's standard module resolution based on the directory structure.

## Type map

How source types map to target types.

| Source type | Target type | Notes |
|---|---|---|
| *(fill in per pair)* | | |

Key principles (adapt per pair):
- Source nullable/optional types → target's optional representation
- Source error types → target's error representation
- Source pointer/reference types → target's ownership/pointer representation
- Source collection types → target's collection equivalents
- Source string types → target's string/byte-slice representation

## Idiom map

How source language patterns and idioms map to target patterns.

| Source pattern | Target pattern | Notes |
|---|---|---|
| *(fill in per pair — this is the largest section)* | | |

Key categories to cover:
1. **Resource cleanup** — defer/finalizers → destructors/drop/RAII/dispose
2. **Error handling** — error unions/exceptions/errno → Result/Option/throws
3. **Generics/polymorphism** — comptime/templates/generics → target's generics/traits/interfaces
4. **Type reflection** — compile-time reflection/macros → target's reflection/derive/macros
5. **Casting/coercion** — explicit/implicit casts in source → target's casting conventions
6. **Iteration** — loop constructs → target's iterator patterns
7. **String formatting** — format functions → target's formatting
8. **Concurrency primitives** — threads/async/atomics → target's concurrency model
9. **Memory allocation** — allocators/malloc/new → target's allocation patterns
10. **Platform conditionals** — compile-time platform checks → target's conditional compilation

## Naming conventions

How to adapt source naming to target conventions.

| Source convention | Target convention | Example |
|---|---|---|
| *(e.g., camelCase functions)* | *(e.g., snake_case functions)* | `toAPI` → `to_api` |
| *(e.g., PascalCase types)* | *(e.g., PascalCase types)* | `HttpClient` → `HttpClient` |
| *(e.g., SCREAMING_SNAKE constants)* | *(e.g., screaming_snake constants)* | `MAX_SIZE` → `MAX_SIZE` |

Acronym/abbreviation rules:
- *(e.g., A run of ≥2 uppercase letters is one segment: `toAPI` → `to_api`, `toUTF8` → `to_utf8`)*

## Memory/ownership model differences

How the source's memory model differs from the target and how to adapt.

Key differences:
- *(e.g., Source uses explicit allocators everywhere; target uses implicit RAII ownership)*
- *(e.g., Source has manual free(); target has automatic Drop/destructors)*
- *(e.g., Source has arena allocation; target uses...)*

Rules:
- *(e.g., When source calls `free()` on a field, the target field should own its memory via `Box`/`Vec`)*
- *(e.g., Arena-allocated data in source → `bumpalo::Bump` in target, or equivalent)*

## Concurrency model differences

How the source's concurrency model maps to the target.

Key differences:
- *(e.g., Source uses callback + state machine; target uses async/await)*
- *(e.g., Source owns its event loop; target should not add a runtime like tokio)*

Rules:
- *(e.g., No async functions — everything stays callback + state machine)*
- *(e.g., No third-party async runtime)*

## FFI / interop (if applicable)

How foreign function interface declarations and C interop map.

| Source pattern | Target pattern | Notes |
|---|---|---|
| *(e.g., `extern fn` declarations)* | *(e.g., `unsafe extern "C"` blocks)* | |
| *(e.g., `@export`)* | *(e.g., `#[no_mangle] pub extern "C" fn`)* | |

## Platform conditionals

How platform-specific code maps.

| Source conditional | Target conditional | Notes |
|---|---|---|
| *(e.g., `if (isWindows)`)* | *(e.g., `#[cfg(windows)]`)* | |
| *(e.g., `if (isDebug)`)* | *(e.g., `cfg!(debug_assertions)`)* | |

Cautionary notes:
- *(e.g., `if cfg!(windows)` keeps both branches in the type-checker unlike source's compile-time check — use `#[cfg(...)]` when the disabled branch references platform-only items)*

## Forbidden patterns

Things that must **NEVER** appear in the target code.

- *(e.g., No `tokio`, `rayon`, `hyper` — the project owns its event loop)*
- *(e.g., No `String`/`&str` for data bytes — must use `Vec<u8>`/`&[u8]`)*
- *(e.g., No bare `as` for narrowing casts — must use `T::try_from(x).unwrap()`)*
- *(e.g., No `std::collections::HashMap` — must use project's custom `HashMap` with correct hasher)*
- *(e.g., No `async fn` — everything stays callback + state machine)*

## Don't translate

Source patterns that should be **dropped**, not translated.

- *(e.g., Source import blocks → just write target imports at top)*
- *(e.g., Alias lines for cross-module convenience → delete)*
- *(e.g., Force-reference blocks → drop, target links what's `pub`)*
- *(e.g., Generated files → 3-line stub)*
- *(e.g., Test blocks → target test framework conventions)*

## Target-specific additions

Things the target language requires that the source doesn't have explicitly.

- *(e.g., Global allocator declaration at binary root)*
- *(e.g., `#[derive(...)]` annotations on structs/enums)*
- *(e.g., Trait implementations that are implicit in the source)*
- *(e.g., Visibility modifiers — source defaults to private; target requires explicit `pub`)*
- *(e.g., Lifetime annotations — source doesn't have them; target requires them on borrowed references in structs)*
