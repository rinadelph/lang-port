# Go → Rust Porting Config

You are translating one Go file to Rust. Read this whole document before
writing any code. The goal of the Draft phase is a **faithful** `.rs` next to the
`.go` that captures the logic — it does **not** need to compile. Later phases
make it compile crate-by-crate.

## File path mapping

| Source pattern | Target pattern | Notes |
|---|---|---|
| `pkg/file.go` | `src/pkg/file.rs` | Same directory, same basename, swap extension |
| `pkg/pkg.go` | `src/pkg/mod.rs` | Rust module convention when basename == dir name |

## Module map

| Go import | Rust crate | Notes |
|---|---|---|
| `"fmt"` | `std::fmt` | |
| `"strings"` | `std::string::String` / `bstr` | Prefer `&[u8]` / `Vec<u8>` for data bytes |
| `"os"` | `std::fs` / `std::process` | If project owns its I/O, use its wrappers instead |
| `"io"` | `std::io` | |
| `"net"` | `std::net` | If project owns networking, use its wrappers |
| `"sync"` | `std::sync` / `parking_lot` | |
| `"encoding/json"` | `serde_json` | |
| `"time"` | `std::time` | |
| `"context"` | Project context type | Go context has no direct Rust equivalent — see below |
| `"errors"` | Project error type | Never `anyhow::Error` for library code |

If not in this table: map the Go package path to a Rust crate with a matching name or the project's crate convention.

## Type map

| Go type | Rust type | Notes |
|---|---|---|
| `string` | **Data bytes** → `Vec<u8>` / `&[u8]`. **True text** → `String` / `&str`. Go strings are UTF-8 byte slices; Rust `String` validates UTF-8 on construction. If the Go code stores arbitrary bytes (paths, HTTP, etc.), use `Vec<u8>`. | |
| `[]byte` | `Vec<u8>` / `&[u8]` | |
| `[]T` | `Vec<T>` | |
| `map[K]V` | `HashMap<K, V>` (project hasher) or `std::collections::HashMap` | Check if project requires a specific hasher |
| `*T` (pointer) | `&mut T` / `Box<T>` / `*mut T` | See ownership section |
| `*T` (nil-able) | `Option<Box<T>>` / `Option<&mut T>` | |
| `interface{}` / `any` | `Box<dyn Any>` or project-specific enum | Avoid in hot paths |
| `error` | `Result<T, E>` with project error type | Go's `error` is an interface; Rust errors are concrete types |
| `bool` | `bool` | |
| `int` / `int64` / `int32` | `i64` / `i64` / `i32` | Go `int` is platform-sized (like `isize`); map to `i64` for clarity |
| `uint` / `uint64` | `u64` / `u64` | |
| `float64` / `float32` | `f64` / `f32` | |
| `struct{}` | `()` | Empty struct → unit type |
| `chan T` | `std::sync::mpsc::channel` / `crossbeam::channel` / tokio channel | See concurrency section |
| `func(...)` types | `fn(...)` pointer or closure | Go function values → Rust fn pointers or generic closures |
| `time.Duration` | `std::time::Duration` | |
| `time.Time` | `std::time::SystemTime` / `chrono::DateTime` | |
| `context.Context` | Project context type (see below) | |

## Idiom map

| Go pattern | Rust pattern | Notes |
|---|---|---|
| `if err != nil { return ..., err }` | `?` operator or `.map_err(\|e\| ...)?` | |
| `if err != nil { return err }` | `?` | |
| `if err != nil { log.Fatal(err) }` | `.expect("message")` or `?` + error propagation | |
| `defer f.Close()` | RAII: the file handle's `Drop` impl calls `close()` | Or `scopeguard` for explicit early cleanup |
| `defer mu.Unlock()` | `let _guard = mu.lock();` — guard unlocks on `Drop` | |
| `defer resp.Body.Close()` | Guard type returned from the function | |
| `for i, v := range slice` | `for (i, v) in slice.iter().enumerate()` | |
| `for k, v := range map` | `for (k, v) in map.iter()` | |
| `for range ch { }` | `while let Some(v) = ch.recv() { }` | |
| `go func() { ... }()` | `std::thread::spawn(\|\| { ... })` | Or project thread pool |
| `select { case ch <- v: ... }` | `ch.send(v)` with appropriate concurrency primitive | |
| `sync.Mutex` | `std::sync::Mutex` or `parking_lot::Mutex` | |
| `sync.WaitGroup` | `std::sync::Barrier` or `crossbeam::utils::AtomicCell` counter | |
| `sync.Once` | `std::sync::OnceLock<T>` | |
| `sync.Pool` | `arc-swap` / custom pool / `thread_local!` | |
| `type Foo struct { ... }` | `pub struct Foo { ... }` | |
| `type Foo interface { ... }` | `pub trait Foo { ... }` | Prefer trait over `dyn` when possible |
| `func (f *Foo) Method()` | `impl Foo { pub fn method(&mut self) }` | Value receiver → `&self`, pointer receiver → `&mut self` |
| `func (f Foo) Method()` | `impl Foo { pub fn method(&self) }` | |
| `func NewFoo(...) *Foo` | `impl Foo { pub fn new(...) -> Result<Self, E>` or `-> Self` | Go's constructor convention → Rust's `new()` |
| `var x Type` (zero value) | `let x: Type = Default::default();` | Go's zero-value init → Rust's `Default` |
| `x := &Foo{}` | `let x = Box::new(Foo::default());` | |
| `append(slice, elem)` | `slice.push(elem)` | |
| `append(slice, other...)` | `slice.extend(other)` | |
| `len(s)` | `s.len()` | |
| `cap(s)` | `s.capacity()` | |
| `make(map[K]V)` | `HashMap::new()` or `HashMap::with_capacity(n)` | |
| `make([]T, n)` | `vec![T::default(); n]` or `Vec::with_capacity(n)` | |
| `make(chan T, n)` | Channel constructor | |
| `panic(msg)` | `panic!(msg)` | |
| `recover()` | `catch_unwind` (rarely appropriate) | Prefer `Result`-based error handling |
| `goroutine` | `std::thread::spawn` or async task | |
| `nil` (slice/map) | `None` or empty collection | Go nil slices are valid; Rust `Option<Vec<T>>` or empty `Vec` |
| `nil` (interface) | `None` / `Option<T>` | |
| `nil` (pointer) | `None` / `Option<Box<T>>` | |
| `nil` (error) | `Ok(())` / `Ok(value)` | |
| `switch v := x.(type)` | `match x { TypeA(v) => ..., TypeB(v) => ... }` (with `Any`) or enum match | |
| `switch { case x > 5: ... }` | `if x > 5 { ... } else if ... { ... }` | Go's `switch` without expression → `if/else if` |
| `switch x { case A: ... }` | `match x { A => ... }` | |
| `iota` constants | Explicit constant values or `enum` with `#[repr(uN)]` | No `iota` equivalent; write values explicitly |
| `embedding` (struct embedding) | Composition: `struct Foo { inner: Bar }` + `Deref` impl (sparingly) or explicit delegation | No inheritance; prefer composition |
| `init()` | Module-level `lazy_static!` / `OnceLock` / `ctor` crate | No `init()` equivalent; use lazy initialization |

## Naming conventions

| Go convention | Rust convention | Example |
|---|---|---|
| PascalCase (exported) | snake_case functions, PascalCase types | `MyFunction` → `my_function` |
| camelCase (unexported) | snake_case | `myFunction` → `my_function` |
| PascalCase types | PascalCase types | `MyStruct` → `MyStruct` |
| SCREAMING_SNAKE constants | SCREAMING_SNAKE constants | `MAX_SIZE` → `MAX_SIZE` |

**Acronym rule:** Same as Zig→Rust — a run of ≥2 uppercase letters collapses to one segment: `WriteHTML` → `write_html`, `GetURL` → `get_url`.

## Memory/ownership model differences

Go uses garbage collection with pointers. Rust uses ownership and borrowing.

- Go `*T` that owns data → Rust `Box<T>`
- Go `*T` that borrows data → Rust `&T` or `&mut T`
- Go slice that owns data → Rust `Vec<T>`
- Go slice that borrows data → Rust `&[T]`
- Go `interface{}` → Rust `Box<dyn Any>` or project-specific enum
- Go `nil` → Rust `Option<T>` with `None`
- Go garbage collection → Rust RAII (`Drop`)
- Go `defer f.Close()` → Rust `Drop` impl or guard type

**Key rule:** If Go code stores a pointer to data owned by another struct, this is a borrow in Rust and needs a lifetime. In Draft phase, use `Box<T>` / `Arc<T>` to avoid lifetimes, or leave `// TODO(port): lifetime`.

## Concurrency model differences

Go uses goroutines + channels. Rust has threads + channels or async.

- `go func()` → `std::thread::spawn` (or project thread pool)
- `chan T` → `std::sync::mpsc::channel` or `crossbeam::channel`
- `sync.Mutex` → `std::sync::Mutex` or `parking_lot::Mutex`
- `sync.WaitGroup` → `std::sync::Barrier` or atomic counter
- `select` → `select!` macro (tokio) or `crossbeam::select!`
- Go's `context.Context` → project-specific context type. There is no direct Rust equivalent. Common patterns: pass `&CancellationToken`, use `tokio::sync::watch`, or project's own context struct.

**Rules:**
- If the project doesn't use async, use `std::thread` + channels (same threading model as Go).
- If the project uses async, map goroutines to async tasks and channels to async channels.
- **Do not add an async runtime** if the project doesn't use one.

## FFI / interop

| Go pattern | Rust pattern | Notes |
|---|---|---|
| `import "C"` / `C.xxx` | `unsafe extern "C" { fn xxx(...); }` | cgo → raw FFI |
| `//export Name` | `#[unsafe(no_mangle)] pub extern "C" fn name(...)` | Exporting Go functions to C |
| `uintptr` / `unsafe.Pointer` | `usize` / `*mut c_void` | |

## Platform conditionals

| Go conditional | Rust conditional | Notes |
|---|---|---|
| `runtime.GOOS == "windows"` | `#[cfg(windows)]` or `cfg!(windows)` | |
| `runtime.GOARCH == "amd64"` | `#[cfg(target_arch = "x86_64")]` | |
| Build tags `//go:build !windows` | `#[cfg(not(windows))]` | |

## Forbidden patterns

- **No `String`/`&str` for data bytes.** Same as Zig→Rust — paths, HTTP bytes, env vars, syscall output are `&[u8]`/`Vec<u8>`.
- **No `unwrap()` on external data.** Go code that checks `err != nil` should map to `Result` propagation, not `.unwrap()`.
- **No `anyhow::Error` in library crates.** Use concrete error types with `thiserror`.
- **No `Deref` for inheritance.** Go's struct embedding does NOT equal Rust's `Deref`. Use explicit delegation or composition.
- **No `nil` slices/maps in Rust.** Go nil slices are valid (len=0, cap=0); in Rust use empty `Vec::new()` / `HashMap::new()`. If nil-ness is semantically meaningful, use `Option<Vec<T>>`.

## Don't translate

- `import` blocks → just write Rust `use` at the top. Don't 1:1 the import block.
- `_ = variable` assignments → drop or use `let _ = ...` if needed.
- `init()` functions → `lazy_static!` / `OnceLock` / module-level statics.
- `iota` patterns → write explicit constant values.
- Generated protobuf/JSON struct tags → use `serde` derives.

## Target-specific additions

- **`#[derive(Debug, Clone, PartialEq)]`** on structs where Go got these for free from `fmt.Stringer` / copy semantics.
- **`impl Drop`** for any Go type that had a `Close()` method or `defer cleanup()`.
- **Visibility modifiers** — Go uses capitalization for export; Rust requires explicit `pub`.
- **Lifetime annotations** on borrowed references stored in structs. Use `Box`/`Arc` to avoid in Draft phase, or leave `// TODO(port): lifetime`.
- **`#[repr(C)]`** on any struct that crosses FFI.
- **Error types** — Go's `error` interface needs concrete Rust error types. Create an error enum per package.
