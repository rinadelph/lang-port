# Zig → Rust Porting Config

You are translating one Zig file to Rust. Read this whole document before
writing any code. The goal of the Draft phase is a **faithful** `.rs` next to the
`.zig` that captures the logic — it does **not** need to compile. Later phases
make it compile crate-by-crate.

## File path mapping

| Source pattern | Target pattern | Notes |
|---|---|---|
| `src/<area>/<file>.zig` | `src/<area>/<file>.rs` | Same directory, same basename, swap extension |
| `<file>.zig` where basename == immediate parent dir name | `mod.rs` in same directory | Rust module convention for directory modules |
| `<file>.zig` where basename == top-level `<area>` dir | `lib.rs` in same directory | Rust crate root convention |

Examples:
- `src/bake/DevServer/HmrSocket.zig` → `src/bake/DevServer/HmrSocket.rs`
- `src/bake/DevServer/DevServer.zig` → `src/bake/DevServer/mod.rs`
- `src/http/http.zig` → `src/http/lib.rs`

## Module map

`@import("module").X` → look up `X` in the project's module map. `@import("../<area>/file.zig")` → `<project>_<area>::file::Thing`.

| Zig namespace | Rust crate | Notes |
|---|---|---|
| *(project-specific — fill in from codebase)* | | |

If it's not in the project's module table: the crate is `<project>_<top>` where `<top>` is the **first** directory under `src/` (verbatim). Intermediate directories become module path segments, snake_cased: `src/bake/DevServer/Assets.zig` → `<project>_bake::dev_server::Assets`.

## Type map

`c_int`, `c_char`, `c_void` come from `core::ffi::*` — they are not in the prelude.

| Zig | Rust | Notes |
|---|---|---|
| `[]const u8` | **fn param/return** → `&[u8]`. **Struct field** → check `deinit` in this file: if it calls `allocator.free(self.field)` → `Box<[u8]>` (or `Vec<u8>` if it grows); if never freed and only assigned literals → `&'static [u8]`; if arena-owned → raw `*const [u8]`. Same split applies to `[]const T` generally. | Never put a lifetime param on a struct in Draft phase — `Box` vs `&'static` vs raw is the decision |
| `[]u8` | `&mut [u8]` | |
| `[:0]const u8` | `&ZStr` (length-carrying NUL-terminated slice) | |
| `[:0]u8` | `&mut ZStr` | |
| `[:0]const u16` | `&WStr` (length-carrying NUL-terminated UTF-16 slice) | |
| `[:0]u16` | `&mut WStr` | |
| `[*:0]const u8` | `*const c_char` in `extern "C"` signatures; `&CStr` everywhere else | Convert at FFI boundary with `CStr::from_ptr` |
| `?T` | `Option<T>` | |
| `?*T` / `*T` / `*const T` **struct field** | Check project's lifetime classification table if available. Classes: OWNED→`Box<T>`, SHARED→`Rc/Arc<T>`, BORROW_PARAM→`&'a T`, STATIC→`&'static T`, BACKREF/INTRUSIVE/FFI→raw `*const`/`*mut T`, ARENA→`&'bump T`, UNKNOWN→`Option<NonNull<T>>` + `// TODO(port): lifetime` | Trust pre-computed analysis over local guessing |
| `?*T` / `*T` / `*const T` **fn param/return** | `Option<&T>` / `&mut T` / `&T` | Raw ptr only at `extern "C"` boundary |
| `anyopaque` | `core::ffi::c_void` | |
| `anyerror!T` | `Result<T, Error>` | Use the project's error type. Never `anyhow::Error` / `Box<dyn Error>` — Zig errors carry no payload and must be `Copy` |
| `!T` (inferred error set) | `Result<T, Error>` | Leave `// TODO(port): narrow error set` |
| `error{A,B}!T` | `Result<T, FooError>` with `#[derive(thiserror::Error)]` | Impl `From<FooError> for Error` |
| `OOM!T` | `Result<T, AllocError>` | |
| `bool` | `bool` | |
| `u32`, `i64`, `usize`, `c_int` | Same (1:1) | |
| `packed struct(uN)` | `bitflags!` if every field is `bool`; otherwise `#[repr(transparent)] pub struct Foo(uN)` with manual shift accessors | |
| `enum(uN)` | `#[repr(uN)] enum` | |
| `union(enum)` | `enum` with payload variants | Rust enums *are* tagged unions |
| `extern struct` | `#[repr(C)] struct` | |
| `pub const Foo = opaque{};` | `#[repr(C)] pub struct Foo { _p: [u8; 0], _m: PhantomData<(*mut u8, PhantomPinned)> }` | Nomicon pattern; `!Send + !Sync + !Unpin` |
| `opaque{}` as type-tag | Drop entirely — declare a newtype: `pub struct FooId(u32);` | Rust newtypes are already distinct |
| `x: anytype` | `x: impl Trait` if a single trait covers it; else generic `<T>` bounded by methods the body calls. If body never calls a method on `x` (opaque context/userdata) → unbounded `<C>`. For printf-style → `core::fmt::Arguments` via `format_args!`. | |
| `(comptime X: type, arg: X)` paired params | Drop the type param; write `arg: &mut impl Trait` (or `<X: Trait>(arg: X)` if `X` is reused in another position). | Zig's verbose spelling of `arg: anytype` when the type needs naming |

## Idiom map

| Zig pattern | Rust pattern |
|---|---|
| `defer x.deinit()` | **Delete the line** — `impl Drop for T` makes it implicit at scope exit. Reach for `ManuallyDrop<T>` only when (a) the value is arena-allocated and freed by `arena.reset()` not per-value, (b) destruction order must differ from declaration order and matters for correctness, or (c) the type crosses FFI with explicit destroy. Never expose `pub fn deinit(&mut self)` as the public API; if explicit early release is needed, name it `close(self)` taking ownership. |
| `pub fn deinit(self: *T)` (definition) | `impl Drop for T`. If the body only frees/deinits owned fields, **delete the body entirely** — Rust drops `Box`/`Vec` fields automatically. Keep an explicit `Drop` body only for side effects beyond freeing (closing FDs, deref-ing intrusive refcounts, FFI destroy calls). If `deinit` takes an `allocator` param, retype the fields to own their allocator (`Box`/`Vec`, not raw slices) — `Drop` cannot take params. |
| `allocator.free(this.field)` | **Delete** — retype the field as `Box<[T]>` / `Vec<T>` so `Drop` frees it. Only keep explicit `alloc.dealloc(ptr, layout)` when the allocation came from a non-default allocator. |
| `defer pool.put(x)` after `pool.get()` | The Rust pool returns a guard — guard `Deref`s to `&mut T` and puts back on `Drop`. Do not hand-roll a `defer` here. |
| `errdefer x.deinit()` / `errdefer alloc.free(x)` | **Delete it.** Once `x` is `Vec`/`Box`/any `Drop` type, `?` drops it automatically on the error path. |
| `errdefer { <side effects> }` | `let guard = scopeguard::guard(state, \|s\| <cleanup>);` and on the success path `let state = ScopeGuard::into_inner(guard);` to disarm. |
| `comptime T: type` param | Plain generic `<T>` (add a trait bound for whatever methods the body calls). **Not** const generics — Rust const generics carry values, not types. |
| `comptime flag: bool` / `comptime n: uN` param | `<const FLAG: bool>` / `<const N: uN>` const generic. If the param is only forwarded and never used in a type/const position, demote to a runtime arg and leave `// PERF(port): was comptime monomorphization — profile later`. Do NOT demote when the bool gates a hot inner-loop branch. |
| `comptime e: SomeEnum` param | `<const E: SomeEnum>` with `#[derive(core::marker::ConstParamTy, PartialEq, Eq)]` on the enum. |
| `comptime` on an expression | `const fn` / `const { }`. Reach for `macro_rules!` only when the Zig is doing token-pasting or type-list iteration. |
| `fn Foo(comptime T: type[, comptime opts...]) type { return struct {...} }` | `pub struct Foo<T[, const OPTS...]> { ... }` with `impl<T> Foo<T> { ... }`. The Zig fn name becomes the struct name; nested `pub const`/`pub fn` become associated items. |
| `switch (u) { inline else => \|v[, tag]\| v.expr() }` | `match u { A(v) => v.expr(), B(v) => v.expr(), ... }` written out. If the payload types share the called method, that method belongs on a trait they all impl. |
| `switch (b) { inline else => \|c\| callee(c, ...) }` | If callee still needs `<const B: bool>`: `if b { callee::<true>(...) } else { callee::<false>(...) }`. If the comptime bool was only forwarded, drop the const param, pass at runtime. |
| struct field default `field: T = .{}` / `= ""` / `= 0` | `#[derive(Default)]` if every default is the field type's `Default`; otherwise `impl Default for T`. Callsites `.{}` → `T::default()`. |
| `comptime` string formatting (`std.fmt.comptimePrint`) | `concat!(...)` for literal concatenation, or `const_format::formatcp!(...)` which yields `&'static str`. **Never** `format!` — that heap-allocates at runtime where Zig paid zero. |
| `const x = brk: { ...; break :brk v; }` | Rust labeled block (stable since 1.65): `let x = 'brk: { ...; break 'brk v; };`. |
| `const Foo = @This();` (file-level) | Drop — name the `pub struct Foo { … }` directly. |
| `@This()` inside a generic fn body | `Self` (the impl's inherent `Self`). |
| `@as(T, x)` | Drop it — Rust infers the result type. For type ascription on a binding, use `let v: T = x;`. |
| `@fieldParentPtr("field", ptr)` | `unsafe { &mut *(ptr as *mut _ as *mut u8).sub(core::mem::offset_of!(Parent, field)).cast::<Parent>() }` with `// SAFETY: ptr points to Parent.field`. |
| `@ptrCast` / `@alignCast` | `ptr.cast::<T>()` / `&*(p as *const T)` in `unsafe` |
| `@intFromEnum(e)` | `e as uN` |
| `@enumFromInt(n)` | `unsafe { core::mem::transmute::<uN, E>(n) }` (with `#[repr(uN)]`) or a `const fn E::from_raw(n: uN) -> E` that debug-asserts range. **Never** `FromPrimitive` in hot paths — it generates a runtime `match` over every variant. |
| `@intCast(x)` | `T::try_from(x).unwrap()` (narrowing — always checked; later phases may swap to `as` in proven-hot loops with `// PERF(port): @intCast`) or `x.into()` / `T::from(x)` (widening — infallible). **Never** bare `as` for narrowing. |
| `@truncate(x)` | `x as T` (intentional wrap) |
| `@intFromBool(b)` | `b as uN` (or `usize::from(b)`) |
| `@floatFromInt(x)` | `x as f64` (lossless for ≤52-bit ints) |
| `@intFromFloat(x)` | `x as uN` — note: Rust saturates on overflow/NaN where Zig is UB. If the Zig relied on prior range checks, keep them. |
| `@bitCast(x)` | `unsafe { core::mem::transmute(x) }` for same-size POD; prefer safe forms: `f64::to_bits`/`from_bits`, `u32::from_ne_bytes`, packed-struct `.bits()`. |
| `@intFromPtr(p)` | `p as usize` (or `p.addr()` strict-provenance) |
| `@ptrFromInt(n)` | `n as *mut T` in `unsafe`; if round-tripping a real pointer, prefer `ptr.byte_add(off)` to keep provenance. |
| `@memcpy(dst, src)` | `dst.copy_from_slice(src)` (panics on len mismatch; non-overlapping only) |
| `@memset(dst, v)` | `dst.fill(v)`; for zeroing raw bytes: `unsafe { ptr::write_bytes(p, 0, n) }` |
| `@min(a, b)` / `@max(a, b)` | `a.min(b)` / `a.max(b)` (method form). For >2 args: `[a, b, c].into_iter().min().unwrap()`. |
| `@tagName(e)` | `<&'static str>::from(e)` (or `e.into()`) — `#[derive(strum::IntoStaticStr)]` on the enum. |
| `@errorName(e)` | `<&'static str>::from(e)` — `#[derive(strum::IntoStaticStr)]` on the error enum. **Never** use `Display`/`to_string()` here — that is the human message, not the tag. |
| `a -\| b` / `a +\| b` / `a *\| b` | `a.saturating_sub(b)` / `a.saturating_add(b)` / `a.saturating_mul(b)` |
| `a +% b` / `a -% b` / `a *% b` | `a.wrapping_add(b)` / `a.wrapping_sub(b)` / `a.wrapping_mul(b)` — do **not** use bare `+`; Rust panics in debug. |
| `std.math.maxInt(T)` / `minInt(T)` | `T::MAX` / `T::MIN` |
| `std.mem.zeroes(T)` | `unsafe { core::mem::zeroed::<T>() }` **only** if `T` is `#[repr(C)]` POD with no `NonNull`/`NonZero`/enum fields. Otherwise implement `T::ZEROED` / `Default` by hand. Add `// SAFETY: all-zero is a valid T`. |
| `std.mem.span(p)` on `[*:0]const u8` | `unsafe { CStr::from_ptr(p) }.to_bytes()` |
| `std.mem.sliceTo(buf, 0)` | `&buf[..buf.iter().position(\|&b\| b == 0).unwrap()]` |
| `inline for` over a tuple | If all elements are the same type, use a `const [T; N]` + plain `for`. Only reach for `macro_rules!`/unrolling when elements are heterogeneous types. |
| `for (slice, 0..) \|x, i\|` | `for (i, x) in slice.iter().enumerate()` |
| `for (a, b) \|x, y\|` | `for (x, y) in a.iter().zip(b)` — Zig asserts `a.len == b.len`; add `debug_assert_eq!(a.len(), b.len())` because `zip` silently truncates. |
| `for (a, b) \|x, *y\|` | `for (x, y) in a.iter().zip(b.iter_mut())` |
| `switch` on tagged union | `match` |
| `catch \|e\| { ... }` | `.map_err(\|e\| ...)?` or explicit `match` |
| `x catch return <expr>` | `let Ok(v) = x else { return <expr>; }` or `.ok()?` |
| `x catch <expr>` | `x.unwrap_or(<expr>)` / `x.unwrap_or_else(\|_\| <expr>)` |
| `x catch unreachable` | `x.expect("unreachable")` — do **not** turn into `?`, and do **not** use `unwrap_unchecked()` |
| `try x` | `x?` |
| `orelse` | `.unwrap_or(..)` / `.ok_or(..)?` / `let Some(x) = .. else { .. }` |
| `if (x) \|y\|` | `if let Some(y) = x` |
| `while (it.next()) \|x\|` | `while let Some(x) = it.next()` or `for x in it` |
| `bun.assert(x)` | `debug_assert!(x)` |
| `comptime bun.assert(x)` | `const _: () = assert!(x);` at item scope |
| `unreachable` | `unreachable!()` |
| `@branchHint(.cold)` | `#[cold]` on the fn, or `if cold_path() { #[cold] fn cold() {..} cold() }` |
| `threadlocal var X: T = init;` | `thread_local! { static X: Cell<T> = const { Cell::new(init) }; }` — access via `X.with(\|x\| ...)`. |
| `pub fn format(self, writer) !void` | `impl core::fmt::Display for T { fn fmt(&self, f: &mut Formatter) -> fmt::Result { ... } }` |
| `pub const X = @import("../foo_jsc/..").y;` (alias) | **Delete it.** Extension-trait methods live in separate crates in Rust. |

## Naming conventions

| Zig convention | Rust convention | Example |
|---|---|---|
| camelCase functions | snake_case functions | `toAPI` → `to_api` |
| PascalCase types | PascalCase types | `HttpClient` → `HttpClient` |
| SCREAMING_SNAKE constants | SCREAMING_SNAKE constants | `MAX_SIZE` → `MAX_SIZE` |

**Acronym rule:** A run of ≥2 uppercase letters collapses to one lowercase segment:
`toAPI` → `to_api`, `isCSS` → `is_css`, `toUTF8` → `to_utf8`, `toJS` → `to_js`, `errorInCI` → `error_in_ci`.

**Exception — out-param constructors:** `fn foo(this: *@This(), ...) !void` whose body assigns `this.* = .{...}` → `fn foo(...) -> Result<Self, E>`. Zig uses out-params because it lacks guaranteed NRVO for error unions; Rust does not. Diff readers should expect this reshape. If `this` is a pre-allocated slot in a pool/array (in-place init to avoid a move), keep `&mut MaybeUninit<Self>` and flag `// TODO(port): in-place init`.

**Exception — `deinit`:** `pub fn deinit` becomes `impl Drop`, not an inherent method named `deinit`.

## Memory/ownership model differences

Zig has explicit allocators everywhere. Rust has implicit RAII ownership.

**In AST/parser-style crates (arena-allocated):**
- `std.heap.ArenaAllocator` / project arena → `bumpalo::Bump` (or equivalent)
- `std.mem.Allocator` param (when callers pass an arena) → `bump: &'bump Bump`. Thread it. The struct/fn gets a `<'bump>` lifetime.
- When callers pass the default allocator → delete the param (global allocator).
- `std.ArrayList(T)` fed an arena → `bumpalo::collections::Vec<'bump, T>`.
- `allocator.create(T)` (arena) → `bump.alloc(init)` returns `&'bump mut T`.
- `allocator.dupe(u8, s)` (arena) → `bump.alloc_slice_copy(s)` returns `&'bump [u8]`.

**In all other crates:**
- `std.mem.Allocator` param → **delete it.** `Box`/`Vec` use the global allocator.
- `MimallocArena` / `ArenaAllocator` local → delete the arena and its `.reset()`/`.deinit()`. Leave `// PERF(port): was arena bulk-free` if the body allocates per-iteration in a hot loop.
- `allocator.dupe(u8, s)` → `Box::<[u8]>::from(s)` (or `s.to_vec()` if it grows).
- `allocator.create(T)` / `allocator.destroy(p)` → `Box::new` / `drop`.
- `StackFallbackAllocator` → just use the heap; `// PERF(port): was stack-fallback`.

**Everywhere:**
- `defer x.deinit()` → `impl Drop` (see Idiom map)
- `allocator.free(this.field)` → retype as `Box`/`Vec` so `Drop` frees it
- Project default allocator reference → delete the expression.
- `handleOom(expr)` → `expr` (Rust `Vec`/`Box` allocation aborts on OOM; this is the default).

## Concurrency model differences

Zig uses callbacks + state machines with explicit event loops. Rust has `async`/`await` + runtimes.

**Rules:**
- **No `async fn`.** Everything stays callbacks + state machines, same as the Zig.
- **No third-party async runtime** (no tokio, rayon, hyper, async-std, smol). If the project owns its event loop and syscalls, Rust mirrors that.
- **No `std::fs`, `std::net`, `std::process`.** If the project owns its I/O, use its syscall wrappers. (Rust `core`/`std` slice, iter, mem, fmt, and `core::ffi` are fine — only the I/O-touching modules are banned.)
- **No `Future`, no `Waker`.** State machines with C callbacks.

## FFI / interop

```rust
// Zig: extern fn us_socket_write(s: *Socket, data: [*]const u8, len: c_int) c_int;
unsafe extern "C" {
    pub fn us_socket_write(s: *mut Socket, data: *const u8, len: c_int) -> c_int;
}
```

- All `extern fn` blocks → into the area's `*_sys` crate. If your file has externs and isn't already `*_sys`, leave them in place with `// TODO(port): move to <area>_sys`.
- `callconv(.c)` → `extern "C"`.
- Exported fns (`@export`, `comptime { @export(...) }`) → `#[unsafe(no_mangle)] pub extern "C" fn name(...)`.

## Platform conditionals

```zig
if (Environment.isWindows) { ... } else { ... }
```
→
```rust
#[cfg(windows)] { ... }
#[cfg(not(windows))] { ... }
// or: if cfg!(windows) { ... } for trivial value-level selection
```

**Caution:** `if cfg!(windows)` keeps both branches in the type-checker — it does NOT remove the dead branch like Zig's `if (Environment.isWindows)` does. Use the `#[cfg(...)]` form when the disabled branch references platform-only items.

| Zig | Rust |
|---|---|
| `Environment.isDebug` | `cfg!(debug_assertions)` |
| `Environment.isPosix` | `#[cfg(unix)]` |
| `Environment.os == .windows/.mac/.linux/.wasm` | `#[cfg(target_os = "windows"/"macos"/"linux")]` |

## Forbidden patterns

- **No `tokio`, `rayon`, `hyper`, `async-trait`, `futures`.** No `std::fs`, `std::net`, `std::process`. The project owns its event loop and syscalls.
- **No `async fn`.** Everything is callbacks + state machines.
- **No `String`/`&str`/`.to_string()`/`String::from_utf8*` for data bytes.** File paths, source code, HTTP bytes, module specifiers, env vars, and anything from syscalls/network are `&[u8]` / `Vec<u8>` / `Box<[u8]>`. Only use `&str`/`String` for (a) string literals you wrote, (b) the final hop into a Rust API that genuinely requires `&str`. Use `bstr::BStr::new(bytes)` for `Display`/`Debug` instead of `from_utf8_lossy`. Never `.unwrap()` a `from_utf8` on external data.
- **No bare `as` for narrowing casts.** Use `T::try_from(x).unwrap()`. Reserve bare `as` for `@truncate` (intentional wrap) and widening.
- **No `std::collections::HashMap`.** If the project has a custom hasher (e.g., wyhash), use its HashMap — different iteration order would cause behavioral diffs.
- **No `anyhow::Error` / `Box<dyn Error>`.** Zig errors carry no payload and must be `Copy`. Use the project's `Error` type (typically a `#[repr(transparent)] NonZeroU16` newtype with a link-time-registered name table).
- **No `pub fn deinit(&mut self)` as the public cleanup API.** Use `impl Drop` for automatic cleanup, or `close(self)` (taking ownership) for explicit early release.
- **No `errdefer x.deinit()` on owned locals.** Once `x` is a `Drop` type, `?` drops it automatically.
- **No bare `unwrap_unchecked()`.** Keep the safety check until later phases prove the invariant.

## Don't translate

- `@import` lines at the bottom of the file → just `use <crate>::...;` at the top. Don't 1:1 the import block.
- `pub const X = @import("../foo_jsc/..").y;` alias lines → **delete.** Extension-trait methods live in separate crates in Rust.
- `comptime { _ = @import(...); }` force-reference blocks → drop. Rust links what's `pub`.
- Generated files (`*_generated.zig`, `grapheme_tables.zig`, vendored bindings) → 3-line `.rs` stub: `// GENERATED: re-run <generator> with .rs output`.
- Test blocks (`test "..." { ... }`) → `#[cfg(test)] mod tests { #[test] fn ...() { ... } }`.

## Target-specific additions

- **`#[global_allocator]`** must be set at the binary root if the project uses a custom allocator (e.g., mimalloc). Without it, you silently switch from the project's allocator to the system default.
- **`#[derive(Default, Clone, PartialEq, Eq, Hash)]`** on structs/enums where Zig got these automatically from struct literal / copy semantics.
- **Trait implementations** that are implicit in Zig (duck-typed `anytype`) need explicit trait bounds in Rust.
- **Visibility modifiers** — Zig defaults to private; Rust requires explicit `pub`.
- **Lifetime annotations** — Zig doesn't have them; Rust requires them on borrowed references stored in structs. In Draft phase, use `Box`/owned types to avoid lifetimes on structs, or leave `// TODO(port): lifetime`.
- **`#[repr(C)]`** on any struct that crosses FFI or needs a stable layout.
- **`unsafe` blocks** — Zig's `@ptrCast`, `@intCast` on platform values, direct memory operations are already unsafe in Zig. Mark them `unsafe` in Rust with `// SAFETY:` comments.

## Borrow-checker reshaping

When matching Zig flow yields overlapping `&mut`, capture the needed scalar (`.len()`, index) into a local, drop the borrow, then re-borrow. Do NOT reach for raw pointers just to silence borrowck; leave `// PORT NOTE: reshaped for borrowck` so diff readers aren't confused.

## Comptime reflection

`@TypeOf(param)` where `param: anytype` → **drop it**; name the generic `<T>` and use `T` directly. Zig needs `@TypeOf` because `anytype` is unnamed; in Rust the generic param IS the name.

`@typeInfo(T)` / `@field(x, "name")` have **no Rust equivalent**. Strategy:
- If used to iterate struct fields to implement equality/hash/clone/drop → `#[derive(PartialEq, Eq, Hash, Clone)]`.
- If iterating fields for a domain protocol → make the protocol a trait and impl it per type.
- `if (@hasDecl(T, "foo")) T.foo(x)` → drop the `if`; add trait bound `T: Foo` and call `x.foo()`. `@hasDecl` is Zig's structural duck-typing check — a trait bound IS that check.
- If used to inspect a fn signature (host_fn pattern) → proc-macro attribute; leave `// TODO(port): proc-macro`.
- `@field(x, comptime name)` for intrusive lists → keep raw-ptr offset via `core::mem::offset_of!(T, field)`.
