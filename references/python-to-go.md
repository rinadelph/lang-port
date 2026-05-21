# Python → Go Porting Config

You are translating one Python file to Go. Read this whole document before
writing any code. The goal of the Draft phase is a **faithful** `.go` next to the
`.py` that captures the logic — it does **not** need to compile. Later phases
make it compile package-by-package.

## File path mapping

| Source pattern | Target pattern | Notes |
|---|---|---|
| `pkg/module.py` | `pkg/module.go` | Same directory, same basename, swap extension |
| `pkg/__init__.py` | `pkg.go` (package-level file) | Python package init → Go package file |

## Module map

| Python import | Go package | Notes |
|---|---|---|
| `os` | `os` | |
| `os.path` | `path/filepath` | |
| `sys` | `os` / `runtime` | |
| `json` | `encoding/json` | |
| `re` | `regexp` | |
| `collections` | Custom types or `container/heap`, `container/list` | |
| `asyncio` | Goroutines + channels | See concurrency section |
| `threading` | `sync` package | |
| `typing` | Drop — Go has static types natively | |
| `dataclasses` | Go struct with methods | |
| `pathlib` | `path/filepath` | |
| `subprocess` | `os/exec` | |
| `http` / `requests` | `net/http` | |
| `logging` | `log` | |
| `datetime` | `time` | |

If not in this table: map the Python module to the Go package with the closest functionality, or a project-specific package.

## Type map

| Python type | Go type | Notes |
|---|---|---|
| `str` | `string` | Go strings are UTF-8 byte slices (immutable like Python) |
| `bytes` | `[]byte` | |
| `int` | `int64` or `int` | Python ints are arbitrary precision; Go ints are fixed. Leave `// TODO(port): big.Int` if needed |
| `float` | `float64` | |
| `bool` | `bool` | |
| `list` | `[]T` (typed slice) | Python lists are heterogeneous; Go slices are typed. Determine element type from usage. |
| `dict` | `map[K]V` | |
| `tuple` | Struct or `[]T` | If fixed-size heterogeneous → struct; if homogeneous → slice |
| `set` | `map[T]struct{}` | |
| `None` | `nil` (pointer/interface) or zero value | |
| `Any` / `object` | `interface{}` / `any` | Minimize usage; prefer concrete types |
| `Optional[T]` | `*T` (nil-able pointer) | |
| `Union[A, B]` | `interface{}` or sum-type interface | |
| `Callable[..., R]` | `func(...) R` | |
| `Exception` subclasses | `error` interface | |
| `pathlib.Path` | `string` (OS path) | Go uses strings for paths |

## Idiom map

| Python pattern | Go pattern | Notes |
|---|---|---|
| `try: ... except E as e:` | `result, err := fn(); if err != nil { ... }` | No exceptions; error return values |
| `try: ... finally: cleanup()` | `defer cleanup()` | |
| `with open(f) as fh:` | `f, err := os.Open(f); defer f.Close()` | |
| `with lock:` | `mu.Lock(); defer mu.Unlock()` | |
| `for x in iterable:` | `for x := range slice { }` or `for i, x := range slice { }` | |
| `for k, v in dict.items():` | `for k, v := range m { }` | |
| `list comprehension` | Loop or `slices.Map` helper | No comprehension syntax; write explicit loop |
| `dict comprehension` | Loop with map insertion | |
| `f"hello {name}"` | `fmt.Sprintf("hello %s", name)` | |
| `len(x)` | `len(x)` | Same function, different ownership semantics |
| `range(n)` | `for i := 0; i < n; i++` | |
| `x if condition else y` | Ternary not available; use `if/else` assignment | |
| `isinstance(x, T)` | Type assertion `v, ok := x.(T)` or type switch | |
| `class Foo:` | `type Foo struct { }` + methods | |
| `class Foo(Base):` | Embedding: `type Foo struct { Base; ... }` | Go uses struct embedding, not inheritance |
| `@property` | Method `func (f *Foo) Prop() T { }` | No getter/setter syntax sugar |
| `@staticmethod` | Package-level function | |
| `@classmethod` | Package-level function with explicit type param | |
| `__init__(self, ...)` | Constructor function `func NewFoo(...) *Foo { }` | |
| `__str__(self)` | `func (f *Foo) String() string { }` (fmt.Stringer) | |
| `__eq__(self, other)` | `func (f *Foo) Equal(other *Foo) bool { }` | |
| `__hash__(self)` | Rarely needed; use map keys directly | |
| `__enter__` / `__exit__` | `defer Close()` | |
| `@dataclass` | Struct definition + `NewFoo()` constructor | |
| `@abstractmethod` | Interface definition | |
| `lambda x: expr` | Anonymous function `func(x T) R { return expr }` | |
| `map(fn, iter)` | Loop or `slices.Map` | |
| `filter(fn, iter)` | Loop with conditional append | |
| `sorted(iter)` | `sort.Slice(slice, func(i,j) bool { ... })` | |
| `any()` / `all()` | Loop or `slices.ContainsFunc` | |
| `yield` / generators | Channel-based producer goroutine or slice builder | |
| `async def` / `await` | Goroutine + channel | See concurrency |
| `multiprocessing` | Goroutines (lighter weight) or `os/exec` for separate processes | |
| `global` variables | Package-level `var` | |
| `import x as y` | Import with alias `import y "pkg/x"` | |

## Naming conventions

| Python convention | Go convention | Example |
|---|---|---|
| snake_case functions | PascalCase (exported) / camelCase (unexported) | `my_function` → `MyFunction` (exported) or `myFunction` (unexported) |
| PascalCase classes | PascalCase types | `MyClass` → `MyClass` |
| UPPER_SNAKE constants | PascalCase (exported) or camelCase (unexported) | `MAX_SIZE` → `MaxSize` (exported) or `maxSize` (unexported) |
| `_private` prefix | Lowercase first letter (unexported) | `_helper` → `helper` (unexported if lowercase) |

**Go visibility rule:** Capitalized first letter = exported (public), lowercase = unexported (package-private). Map Python `public` → exported, Python `_private` → unexported.

**Acronym rule:** In Go, acronyms keep their casing: `toAPI` → `ToAPI`, `httpHandler` → `HTTPHandler`. This differs from Rust's snake_case convention.

## Memory/ownership model differences

Python uses garbage collection. Go uses garbage collection with value semantics.

- Python objects on heap → Go structs can be values (stack) or pointers (heap)
- Python `None` → Go `nil` (for pointers/interfaces) or zero value
- Python copy-by-reference → Go copy-by-value for structs; copy-by-pointer-reference for pointers
- Python mutable default arguments → Go has no default arguments; use explicit `NewFoo()` constructor
- Python `del` → Go garbage collector handles it; for resources use `defer Close()`

**Key rule:** If Python code passes an object by reference and mutates it, use `*T` (pointer) in Go. If it only reads, use `T` (value). When in doubt, leave `// TODO(port): pointer vs value`.

## Concurrency model differences

Python has `asyncio`, `threading`, `multiprocessing`. Go has goroutines + channels.

- `async def` / `await` → Synchronous Go function (goroutine + channel)
- `asyncio.gather()` → `sync.WaitGroup` + goroutines
- `asyncio.Queue` → Go channel (`chan T`)
- `threading.Thread` → `go func()` (goroutine)
- `threading.Lock` → `sync.Mutex`
- `threading.Event` → `sync.Cond` or channel close
- `threading.Semaphore` → Buffered channel or `golang.org/x/sync/semaphore`
- `concurrent.futures` → Goroutines + channels
- `multiprocessing` → Goroutines (lighter) or `os/exec` for actual processes

**Rules:**
- Go's concurrency model is fundamentally different from Python's. Python async → Go synchronous (goroutines replace the need for async/await).
- **Do not port `asyncio` to Go's async patterns.** Go doesn't have async/await. Everything is synchronous; concurrency comes from goroutines.
- Map Python async I/O to Go's blocking I/O in goroutines.

## FFI / interop

| Python pattern | Go pattern | Notes |
|---|---|---|
| `ctypes` / `cffi` | `cgo`: `import "C"` + C declarations | |
| `sys.argv` | `os.Args` | |
| `os.environ` | `os.Getenv` / `os.Environ` / `os.Setenv` | |

## Platform conditionals

| Python conditional | Go conditional | Notes |
|---|---|---|
| `sys.platform == "win32"` | `runtime.GOOS == "windows"` | |
| `os.name == "posix"` | `runtime.GOOS != "windows"` | |
| `platform.machine()` | `runtime.GOARCH` | |
| `if TYPE_CHECKING:` | Drop — Go has static types | |

## Forbidden patterns

- **No exceptions.** Go uses error returns. Never use `panic` for control flow (only for truly unrecoverable errors).
- **No inheritance.** Go uses composition via struct embedding, not class inheritance. Do not try to recreate Python's MRO.
- **No method overloading.** Go does not support multiple methods with the same name and different signatures. Use different names or option types.
- **No default arguments.** Go has no default function arguments. Use `Option`-type pattern, builder pattern, or constructor functions.
- **No heterogeneous lists.** Python `list` can hold mixed types; Go `[]T` is typed. Determine the element type from usage, or use `[]interface{}` as a last resort.
- **No `__getattr__` / `__setattr__`.** Go has no dynamic attribute access. All fields must be declared in the struct.

## Don't translate

- `from __future__ import annotations` → drop
- `if TYPE_CHECKING:` blocks → drop (Go has static types)
- `typing` imports → drop (Go has native types)
- `__all__` → drop (Go exports by capitalization)
- Docstring-as-comment → Go doc comments (no triple-quote)
- `setup.py` / `pyproject.toml` → `go.mod` (separate task)

## Target-specific additions

- **Error types** — Python Exception classes need Go `error` interface implementations. Create `type FooError struct { ... }` with `func (e *FooError) Error() string { ... }`.
- **`func (t T) String() string`** for any Python class with `__str__` or `__repr__`.
- **`func NewFoo(...) *Foo`** constructor for Python `__init__`.
- **`go:generate` directives** if needed for code generation.
- **Package declaration** at top of every file: `package pkgname`.
