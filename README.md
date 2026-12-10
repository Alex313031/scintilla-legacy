# <img src=".github/scite.png" width="38"/> scintilla-legacy <img src=".github/win2kflag.png" width="38"/>

#### Scintilla, Lexilla and SciTE for legacy Windows.

<img src=".github/scintilla.png" width="50%"/>

This is a fork of [Scintilla](https://www.scintilla.org/), its lexer library
[Lexilla](https://www.scintilla.org/Lexilla.html) and the text editor
[SciTE](https://www.scintilla.org/SciTE.html) that brings the current release back to old
versions of Windows. Upstream 5.x needs Windows 8 and C++20; the last upstream releases that ran
on Windows 2000 and XP were 3.x and 4.4.6.

It is cross compiled on Linux with the [mingw-build](https://github.com/Alex313031/mingw-build)
toolchains, whose C++ runtime still targets these systems.

| | |
|---|---|
| SciTE and Scintilla | 5.7.0 |
| Lexilla | 5.6.0 |
| Oldest Windows | NT 4.0 |

## Builds

| Build | Runs on | CPU | Package |
|---|---|---|---|
| x86 | Windows 2000 and later | Pentium III (SSE, no SSE2) | `scite_win32` |
| x86 NT 4 | Windows NT 4.0 and later | Pentium MMX (x87, no SSE) | `scite_nt4` |
| x64 | Windows XP x64 / Server 2003 and later | any x64 (SSE2) | `scite_win64` |

There is no separate Windows XP build. Everything newer than the oldest system a build targets
is looked up when the program runs, so the x86 build is themed on XP and uses Direct2D and
per-monitor DPI where Windows has them, the same as a build made for a newer system would.

A package is a directory that runs as it is:

 - `SciTE.exe` with `Scintilla.dll`, `lexilla.dll` and the `.properties` files beside it.
 - `Sc1.exe`, a single file SciTE with Scintilla, Lexilla and its settings inside it. It needs
   nothing else, which makes it a handy editor to carry to an old machine.
 - The documentation that the Help menu opens, and the licenses.

Zipped packages of all three builds are made by the
[GitHub Actions workflow](./.github/workflows/build_mingw.yml), as one artifact per run.

## Changes from upstream

Besides running on old Windows:

 - Unicode throughout. Windows 9x is not a target.
 - The window cannot be made smaller than 400x300.
 - The toolbar, status bar and line numbers are shown by default.
 - F1 opens SciTE's own documentation when the file type has no help command of its own.
 - The About dialog is centred over the window.
 - Defaults closer to [Geany](https://www.geany.org/): a dark colour scheme based on its Delt
   Dark theme, two space indentation without tabs, sessions and recent files remembered, and
   find and replace strips that stay open. `Sc1.exe` has the same behaviour but keeps upstream's
   light colours.

Everything is set in `SciTEGlobal.properties` and can be changed there or in the user options
file (Options > Open User Options File).

#### Known issues

 - Help does not open on Windows NT 4.0.
 - Direct2D drawing has shown glitches on Windows Vista and 7 inside VirtualBox. Starting SciTE
   with `-technology=0`, or putting `technology=0` in the user options file, uses GDI instead.

## Building

Both ways cross compile on Linux and need the [mingw-build](https://github.com/Alex313031/mingw-build)
toolchains: i686 for x86, i586 for NT 4 and x64 for x64.

#### With build.sh

`build.sh` drives upstream's makefiles. Put the `bin` directories of the toolchains on your
`PATH`, then:

```bash
./build.sh x86          # Windows 2000+
./build.sh x86 --nt4    # Windows NT 4+
./build.sh x64          # Windows XP x64+
./build.sh --all -p     # all three, each packaged under Release/
```

The architecture comes first. `-d` makes a debug build, `-i` only rebuilds what changed, `-p`
packages the result as `Release/scite_<build>_<version>/`, and `--help` lists the rest.

Nothing is built inside the source directories. Each build has a directory of its own,
`out/<Release|Debug>/<win32|nt4|win64>/`, with the runnable result in its `bin/`. The log is
`out/build.log`.

#### With gn-legacy

The repository is also a [gn-legacy](https://github.com/Alex313031/gn-legacy) project, built with
GN and Ninja. Clone it into `src/` of a gn-legacy checkout, add
`"scintilla-legacy:scintilla_all"` to `src/BUILD.gn`, and from the top of gn-legacy:

```bash
./gn args out/scite     # winver = "2000", or "NT4", target_cpu = "x86" or "x64", ...
./ninja -C out/scite scintilla_all
```

SciTE and everything it needs is put in `out/scite/scite/`, and the unit tests in
`out/scite/scite/tests/`. The targets:

| Target | Builds |
|---|---|
| `scintilla_all` | everything |
| `lexilla_all` | `lexilla.dll`, `liblexilla.a` and Lexilla's tests |
| `scintilla_lib_all` | `Scintilla.dll`, `libScintilla.a` and Scintilla's tests |
| `scite_all` | `SciTE.exe`, `Sc1.exe` and SciTE's tests |

The GCC and LLVM toolchains of gn-legacy both work. `scite_enable_lua = false` leaves the Lua
extension out.

## Branches

 - `main` and `570` hold this port of 5.7.0.
 - `446` holds the earlier port of 4.4.6.

## License

Scintilla, Lexilla and SciTE are by Neil Hodgson and contributors. This fork is under the same
[license](./LICENSE.md). Lua, which SciTE includes, has its own in
[scite/lua/COPYRIGHT](./scite/lua/COPYRIGHT).
