# Prebuilt Symbolic toolchain

Ready-to-run `symc` (the compiler) and `sigil` (the cargo-like driver) for every
target, one directory per platform. Every binary here was emitted by running
`symc` itself — no Rust, no assembler, no linker.

`sigil` has the compiler embedded and builds runes **in-process** — no external
`symc`, no `fork`/`exec` — so `sigil new`/`build` work the same on every target,
wasm included.

## Install (auto-detect)

One step, from anywhere:

```sh
curl -fsSL https://raw.githubusercontent.com/oda-00/symbolic/main/get.sh | sh
```

Or, from a clone of this repo:

```sh
sh dist/install.sh                 # -> ~/.local/bin/{symc,sigil}
sh dist/install.sh /usr/local      # or choose a prefix
```

Windows:

```powershell
powershell -ExecutionPolicy Bypass -File dist\install.ps1
```

The installer reads `uname -s`/`uname -m` (or runs the `.ps1` on Windows) and
copies the matching `symc`/`sigil`.

## Use

```sh
# the compiler directly
symc --target x64-linux < prog.sym > prog && chmod +x prog && ./prog

# or sigil, the cargo-like driver (compiles in-process, no external symc)
sigil new hello && cd hello
sigil build      # -> target/out
sigil run        # build, then run it
```

See `MANIFEST` for the exact files and sizes.

## wasm32 (WASI)

The full toolchain compiled to WebAssembly — runs anywhere a WASI sandbox does
(`wasmtime`, `wasmer`; Node's *experimental* WASI is flaky):

```sh
# the compiler (multi-target — --target works under WASI)
wasmtime run dist/wasm32/symc.wasm < prog.sym > prog && chmod +x prog && ./prog
wasmtime run dist/wasm32/symc.wasm -- --target arm64-linux < prog.sym > prog.arm

# the full sigil driver — new + build run entirely inside the sandbox
wasmtime run --dir .::/ dist/wasm32/sigil.wasm new hello
cd hello && wasmtime run --dir .::/ ../dist/wasm32/sigil.wasm build   # -> target/out
```

`sigil build` compiles **in-process** (the compiler is embedded), so it works on
wasm with no `fork`/`exec`. `symc.wasm` is byte-for-byte identical to native
`symc` across 22/23 examples and all tutorials (the backend bridges WASI
`args_get`/`path_open`/`fd_close`/`path_create_directory`). Caveats: `^.^`
impl-method dispatch over struct receivers miscompiles (known wasm-backend gap),
and `sigil run` can't launch the built binary on WASI (no `exec`) — `build`
produces it fine. Node's *experimental* WASI is flaky; use wasmtime/wasmer.

> `spirv` is not shipped: a GPU shader IR with no stdin/stdout/exec, it cannot
> host a compiler — a stub would be fake, and nothing here is a stub.
