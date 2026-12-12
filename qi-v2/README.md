# qi-v2: one nixpkgs for every project, a pure shell, and its presets

A flake of its own (`flake.nix`), version 1.2.0 (`lib.version`). It pins one `nixpkgs`; a project takes its releases
by the release branch and follows its `nixpkgs`, so every project at the same qi-v2 version has the same tools.

```nix
inputs.qi-v2.url = "github:zhifengzhang-sz/qi-v2-nix?dir=qi-v2&ref=release/qi-v2";   # each release, by its branch
inputs.nixpkgs.follows = "qi-v2/nixpkgs";      # the one nixpkgs

devShells.x86_64-linux.default = qi-v2.lib.mkPureShell pkgs {
  name      = "myproject";                     # the prompt, the messages, ~/.cache/<name>/
  uses      = [ (qi-v2.lib.go pkgs) (qi-v2.lib.rust pkgs) ];   # presets
  packages  = [ pkgs.jq ];                     # the project's other tools
  hostTools = [ "nix" "systemd-run" ];         # the only host commands let in
  needs     = [ { tool = "systemd-run"; by = "make test"; } ];  # on = "wsl" or "other" for one of them
  env       = { };                             # the shell's variables
  greeting  = "";  closing = "";               # shell lines said on entry, before and after the needs
};
```

- **`lib.mkPureShell pkgs { … }`**: the shell's path holds the flake's tools and, of the host, only `hostTools`; any
  other command is not found, and the run stops. On entry it says what it is, names each of `needs` the machine
  lacks with what needs it, and marks the prompt with the name. Every shell also has what the person at it types
  in any project: `clear` (ncurses), `wget`, and of the host `sudo` (setuid, which the Nix store cannot hold), `code`,
  the agents `claude` (Claude Code) and `copilot` (the Copilot CLI), `wslpath` (which `code`'s WSL launcher needs) and
  `docker` (the client of the machine's Docker engine, which runs a released image); one the host lacks is not found
  in the shell either. The host's tools are found on the host's path as
  the first entry found it, so a shell entered from inside another (`nix develop` in `nix develop`, one project's
  shell from another's) finds them too; each link is replaced by a rename, so a shell already open never loses one.
- **The presets**, each `pkgs` → `{ packages; env; hook; }`, for `uses`; their caches go under `~/.cache/<name>/`:

  | Preset | Tools | Caches |
  |---|---|---|
  | `tex` | TeX Live with the Chinese collection, luatexja, Erewhon and its maths, Fourier, latexmk, biber; Source Han Serif SC and Sans SC, JuliaMono (`OSFONTDIR`, `FONTCONFIG_FILE`) | — |
  | `haskell` | GHC, cabal | `CABAL_DIR` |
  | `haskellLsp` | haskell-language-server (large; for an editor) | — |
  | `go` | go, gopls; `GOTOOLCHAIN=local` (go never fetches another toolchain) | `GOPATH`, `GOMODCACHE`, `GOCACHE` |
  | `rust` | rustc, cargo, clippy, rustfmt, rust-analyzer | `CARGO_HOME` |
  | `cpp` | cmake, ninja, pkg-config (the compiler is the shell's own, gcc) | — |
  | `lean` | Lean 4's release 4.35.0-rc3, `lean` and `lake`, from Lean's own archive by its hash, in place of elan (which fetched it into `~/.elan` at a first build, outside the store and the lock); linking with the store's C compiler (`LEAN_CC`), as nixpkgs' elan does; x86_64-linux only, any other system stopping with its name. A Lake project's `lean-toolchain` names the same version, which the project checks | `LAKE_CACHE_DIR` |

- **`releaseImage`**, a released product as an image (`qi-v2.lib.releaseImage pkgs { name, version, package, source, entrypoint ? }`): the operating system under it, the same for every project, Ubuntu 24.04 pinned by its digest (x86_64-linux only); the product built by Nix comes in with its run-time closure as the image's entrypoint (`meta.mainProgram`, or `entrypoint` given), Ubuntu's own files untouched; it runs as Ubuntu's ordinary user (1000) in `/work`, made in the image and owned by it, where a taker mounts its folder. The label `org.opencontainers.image.source` connects the package on GHCR to its repository; whether it inherits the repository's access is the package's own setting on GitHub. A release: `nix build` the image, `docker load < result`, then with a token that can write packages (`docker login ghcr.io`) `docker push ghcr.io/zhifengzhang-sz/<name>:<version>`; a taker, `docker run --rm -v "$PWD":/work ghcr.io/zhifengzhang-sz/<name>:<version> …`.

A version other than the one nixpkgs a project needs is its own explicit input, in its own flake.

A newer qi-v2 is taken by `nix flake update qi-v2`: `release/qi-v2` is at the newest release, and the project's lock
then names its commit. `kit locks` says the input outdated once a release moves the branch, marking a major, and says
an input that follows `main` or a tag outdated, to follow the branch (`&ref=release/qi-v2`); an exact pin is `?rev=`.

## A release

One number, `<major>.<minor>.<patch>`, written alike in `lib.version` (`flake.nix`) and this README; a major
release is one a project's shell may not build or behave the same with (a `nixpkgs` updated to another of its
branches, a preset's tool removed or its cache moved, `mkPureShell` letting in fewer of the host's tools), a minor one
adds (a preset, a tool, a `nixpkgs` updated on the same branch), a patch fixes. Its entry under Changes; every
preset evaluated, with a shell using them all and a `releaseImage`, before the tag `qi-v2-<version>` is pushed; then
the release branch is moved to it, `git push origin qi-v2-<version>^{commit}:refs/heads/release/qi-v2` (a fast
forward: a release's commit is on `main`, after the one before). A change on `main` that is not released reaches no
project.

## Changes

- **1.2.0**: `nixpkgs` updated on its branch, nixos-26.05 at 1a67909724 (2026-12-09), from ac588ef1c9 (2026-11-08).
  The presets' tools keep their versions (Go 1.26.10, Rust 1.95.0, GHC 9.10.3, cmake 4.1.6, gcc 15.3.0); what
  changed is under them. The shell and the presets are 1.1.0's.
- **1.1.0**: every shell lets in the host's `copilot` (the Copilot CLI), beside `claude`, so either agent runs in
  any project's shell; a host without it has none in the shell either. The tools from `nixpkgs` are 1.0.2's.
- **1.0.2**: its comments name no other project (the `tex` preset is described by what it sets). The tools are 1.0.1's.
- **1.0.1**: taken by the release branch, `release/qi-v2`, at each release's commit, so a project takes every release
  by `nix flake update qi-v2` (`&ref=release/qi-v2` once in its `flake.nix`); 1.0.0 was taken by its tag, which took an
  edit of `flake.nix` at every release. The tools are 1.0.0's.
- **1.0.0**: the first release by number, as this README states it (`nixpkgs` nixos-26.05 at ac588ef1c9; Lean
  4.35.0-rc3); a project took `main` before, each commit touching `qi-v2/` a release. New: `wget` in every shell,
  beside `clear` (a pure shell found none, the host's being shut out).
