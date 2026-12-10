#!/bin/bash

# Copyright (c) 2026 Alex313031.

# NOTE: For obtaining a MinGW toolchain that can target legacy Windows,
#       see https://github.com/Alex313031/mingw-build

# Abort on errors, unset variables, and failed pipes so a broken build can
# never silently fall through and exit 0.
set -euo pipefail

YEL='\033[1;33m' # Yellow
CYA='\033[1;96m' # Cyan
RED='\033[1;31m' # Red
GRE='\033[1;32m' # Green
c0='\033[0;00m'  # Reset Text
bold='\033[1;37m' # Bold Text
underline='\033[4m' # Underline Text

# Error handling
yell() { echo -e "$0: $*" >&2; }
die()  { yell "${RED}$* ${c0}"; exit 1; }

SCRIPTNAME=$(basename "$0")
SCRIPTVER="2.5.0"

export HERE=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

# The makefile paths are relative, so run from the repo root regardless of
# where the script was invoked from.
cd "$HERE" || die "Failed to cd into $HERE"

LOG_FILE="${HERE}/out/build.log"

# Toolchain prefix and target settings, passed to the makefiles. These are the
# makefiles' own defaults (x86, Windows 2000, SSE); x64 and --nt4 change them.
CROSS="i686-w64-mingw32"
TARGET_NAME="Windows 2000+ x86, SSE"
TARGET_TAG="win32"
TARGET_ARGS=()

LEXILLA_DIR="${HERE}/lexilla/src"
SCINTILLA_DIR="${HERE}/scintilla/win32"
SCITE_DIR="${HERE}/scite/win32"

JOB_COUNT=$(getconf _NPROCESSORS_ONLN)

WANT_DEBUG=0
WANT_CLEAN=0
WANT_INCREMENTAL=0
WANT_PACKAGE=0
WANT_ARCH=""
WANT_NT4=0
WANT_ALL=0
VERBOSE=0

CURRENT_STEP=1
TOTAL_STEPS=0

show_help() {
  cat <<EOF
Usage:
  $SCRIPTNAME <x86 | x64 | --all> [options]
  $SCRIPTNAME --clean

A script to cross compile Lexilla, Scintilla, and SciTE on Linux for legacy
Windows using MinGW. The architecture (or --all) must come first; there is
no default.

Architectures:
  x86                32 bit, Windows 2000+ on a CPU with SSE (Pentium III),
                     using the i686 toolchain. Package name scite_win32
  x64                64 bit, Windows XP x64 / Server 2003+, always SSE2,
                     using the x86_64 toolchain. Package name scite_win64
  --all              Build all three targets one after another: x86,
                     x86 --nt4 and x64. --debug, --package and the other
                     options apply to each of them

Options:
  -h, --help         Show this help
  --version          Show script version
  -c, --clean        Remove out/, Release/ and Debug/ and exit
  -i, --incremental  Only rebuild what changed (the default is a full
                     rebuild of the selected target). Each target has its
                     own build directory, so this is safe after building
                     another one
  -d, --debug        Make a debug build (unoptimized, with symbols)
  --nt4              x86 only, experimental: Windows NT 4+ on a Pentium MMX
                     (x87 floating point, no SSE), using the i586 toolchain.
                     Package name scite_nt4
  -p, --package      After building, package a complete, runnable SciTE
                     (binaries, properties, docs and licenses) into
                     Release/<package name>_<SciTE version>/, for example
                     Release/scite_win32_5.7.0/, or under Debug/ with
                     --debug. That one directory is wiped and refilled
                     each time
  -j, --jobs N       Number of parallel make jobs (default: $JOB_COUNT)
  -v, --verbose      Log build output to the console as well as build.log

Build output is logged to out/build.log; the previous log is kept as
out/build.log.old.

Nothing is built inside the source directories. Each target and build type
has its own directory, out/<Release|Debug>/<win32|nt4|win64>/, with the
runnable result in its bin/ and the objects and libraries beside it in
lexilla/, scintilla/ and scite/.

EOF

  exit "${1:-0}"
}

show_version() {
  printf "\n ${bold} %s Version %s ${c0}\n\n" "$SCRIPTNAME" "$SCRIPTVER"
  exit 0
}

log() {
  # Print a message (printf-style: format then args) to the console with
  # color, and append a color-stripped copy to the log file.
  printf "$@"
  printf "$@" | sed -E 's/\x1b\[[0-9;]*m//g' >> "$LOG_FILE"
}

# execute <info_msg> <error_msg> <command...>
# Runs a command with its output sent to the log file (and to the console too
# with --verbose). On failure, shows the end of the log and aborts.
execute() {
  local info_msg="$1"
  local error_msg="$2"
  shift 2

  if [ -n "$info_msg" ]; then
    log "${CYA}(%d/%d): %s${c0}\n" "$CURRENT_STEP" "$TOTAL_STEPS" "$info_msg"
    CURRENT_STEP=$((CURRENT_STEP + 1))
  fi
  printf '+ %s\n' "$*" >> "$LOG_FILE"
  local status=0
  if [ "$VERBOSE" == "1" ]; then
    # Process substitution keeps "$@"'s exit status, unlike a pipe to tee.
    "$@" > >(tee -a "$LOG_FILE") 2>&1 || status=$?
  else
    "$@" >> "$LOG_FILE" 2>&1 || status=$?
  fi
  if [ "$status" -ne 0 ]; then
    if [ "$VERBOSE" != "1" ]; then
      printf "${YEL}Last lines of %s:${c0}\n" "$LOG_FILE" >&2
      tail -n 25 "$LOG_FILE" >&2
    fi
    die "${error_msg:-error}, check $LOG_FILE for details."
  fi
}

# Keep the previous build log around as build.log.old and start a fresh one.
start_log() {
  mkdir -p "${HERE}/out"
  if [ -f "$LOG_FILE" ]; then
    mv -f "$LOG_FILE" "$LOG_FILE.old"
  fi
  printf '%s %s, started %s\n' "$SCRIPTNAME" "$SCRIPTVER" "$(date '+%Y-%m-%d %H:%M:%S')" > "$LOG_FILE"
}

# Switch the target settings to the default: 32 bit, Windows 2000, SSE. These
# are the makefiles' own defaults, so no arguments are needed.
select_x86() {
  CROSS="i686-w64-mingw32"
  TARGET_NAME="Windows 2000+ x86, SSE"
  TARGET_TAG="win32"
  TARGET_ARGS=()
}

# Switch the target settings to 64 bit. Windows XP x64 and Server 2003 are the
# oldest 64 bit versions, and SSE2 is part of the x86-64 baseline.
select_x64() {
  CROSS="x86_64-w64-mingw32"
  TARGET_NAME="Windows XP x64 / Server 2003+"
  TARGET_TAG="win64"
  TARGET_ARGS=( "MINGW_PREFIX=${CROSS}" "WIN_TARGET=0x0502"
                "ARCH_FLAGS=-mfpmath=sse -msse2" )
}

# Switch the target settings to Windows NT 4 / Pentium MMX. The i586 toolchain
# is normally not on PATH, so fall back to the i586 directory that sits beside
# the i686 toolchain.
select_nt4() {
  CROSS="i586-w64-mingw32"
  TARGET_NAME="Windows NT 4+ x86, Pentium MMX"
  TARGET_TAG="nt4"
  TARGET_ARGS=( "MINGW_PREFIX=${CROSS}" "WIN_TARGET=0x0400"
                "ARCH_FLAGS=-mfpmath=387 -mmmx -mno-fxsr -mno-sse -mno-sse2" )
  if ! command -v "${CROSS}-gcc" >/dev/null; then
    local i686_gcc sibling
    i686_gcc=$(command -v i686-w64-mingw32-gcc || true)
    if [ -n "$i686_gcc" ]; then
      sibling="$(dirname "$(dirname "$i686_gcc")")/../i586/bin"
      if [ -x "${sibling}/${CROSS}-gcc" ]; then
        PATH="$(cd "$sibling" && pwd):${PATH}"
        export PATH
      fi
    fi
  fi
}

check_toolchain() {
  local tool
  for tool in gcc g++ ar ranlib windres; do
    command -v "${CROSS}-${tool}" >/dev/null || \
      die "${CROSS}-${tool} not found. Add the MinGW cross toolchain's bin/ to PATH"
  done
  command -v make >/dev/null || die "make not found"
  printf 'Toolchain: %s\n' "$("${CROSS}-g++" --version | head -n1)" >> "$LOG_FILE"
}

# run_make <dir> [make args...]
# windir is what the makefiles key off to select a Windows target.
run_make() {
  local dir="$1"
  shift 1
  make -C "$dir" windir=1 "${TARGET_ARGS[@]}" "$@"
}

# The SciTE version as x.y.z, from scite/version.txt which holds it as digits
# with no separators ("570" is 5.7.0).
scite_version() {
  local digits
  digits=$(tr -cd '0-9' < "${HERE}/scite/version.txt")
  [ "${#digits}" -ge 3 ] || die "Cannot read the SciTE version from scite/version.txt"
  printf '%s.%s.%s' "${digits:0:1}" "${digits:1:1}" "${digits:2}"
}

# For --package: copy a complete, runnable SciTE into its own directory under
# Release/ (or Debug/ for --debug), mirroring what upstream's
# scite/zipwscite.bat ships: binaries, properties, licenses, and the docs that
# the Help menu opens.
package_out() {
  local outdir="$1"
  local cpflags="-f"
  if [ "$VERBOSE" == "1" ]; then
    cpflags+=" -v"
  fi
  # Start from an empty directory so stale files from older builds can't linger.
  rm -rf "$outdir"
  mkdir -p "$outdir"
  cp $cpflags "${BUILD_DIR}"/bin/*.exe "${BUILD_DIR}"/bin/*.dll \
              "${BUILD_DIR}"/bin/*.properties \
              "${HERE}"/scite/License.txt \
              "${HERE}"/scite/doc/*.html "${HERE}"/scite/doc/*.png \
              "${HERE}"/scite/doc/*.jpg "${HERE}"/scite/doc/*.1 \
              "$outdir"/
  cp $cpflags "${HERE}/scite/lua/COPYRIGHT" "$outdir/luaCOPYRIGHT"
}

# Everything is built outside the source tree, in a directory per target and
# build type: out/<Release|Debug>/<win32|nt4|win64>/ holding lexilla/,
# scintilla/ and scite/ (objects and libraries) and bin/ (the runnable result).
# The path is given to make relative to the three makefile directories, which
# are all two levels below the top.
set_build_dir() {
  BUILD_TYPE="Release"
  if [ "$WANT_DEBUG" == "1" ]; then
    BUILD_TYPE="Debug"
  fi
  BUILD_SUBDIR="out/${BUILD_TYPE}/${TARGET_TAG}"
  BUILD_DIR="${HERE}/${BUILD_SUBDIR}"
  local rel="../../${BUILD_SUBDIR}"
  LEXILLA_ARGS=( "DIR_O=${rel}/lexilla" "DIR_BIN=${rel}/lexilla" )
  SCINTILLA_ARGS=( "DIR_O=${rel}/scintilla" "DIR_BIN=${rel}/scintilla" )
  SCITE_ARGS=( "DIR_O=${rel}/scite" "DIR_BIN=${rel}/bin"
               "LEXILLA_BIN=${rel}/lexilla" "SCINTILLA_BIN=${rel}/scintilla" )
}

# For --clean: remove every target's build directory and package, and also
# anything left in the source tree by running make there by hand.
clean_all() {
  # The log being written lives in out/, so that directory itself goes last.
  execute "Removing out/, Release/ and Debug/" "Failed to remove build directories" \
      rm -rf "${HERE}/out/Release" "${HERE}/out/Debug" "${HERE}/Release" "${HERE}/Debug"
  local dir
  for dir in "$LEXILLA_DIR" "$SCINTILLA_DIR" "$SCITE_DIR"; do
    execute "Cleaning ${dir#"$HERE"/}" "Failed to clean ${dir#"$HERE"/}" \
        run_make "$dir" clean
  done
  execute "" "Failed to remove built binaries" \
      rm -f "${HERE}"/scite/bin/*.exe "${HERE}"/scite/bin/*.dll \
            "${HERE}"/scintilla/bin/*.dll "${HERE}"/lexilla/bin/*.dll
}

# select_target <x86 | nt4 | x64>
select_target() {
  case $1 in
    x86) select_x86 ;;
    nt4) select_nt4 ;;
    x64) select_x64 ;;
  esac
  set_build_dir
}

build_target() {
  local make_args=( -j"$JOB_COUNT" )
  local outdir
  outdir="${HERE}/${BUILD_TYPE}/scite_${TARGET_TAG}_$(scite_version)"
  if [ "$WANT_DEBUG" == "1" ]; then
    make_args+=( DEBUG=1 )
  fi

  local warnings_before
  warnings_before=$(grep -c 'warning:' "$LOG_FILE" || true)

  log "${GRE}Building Lexilla, Scintilla, and SciTE for %s using %s (%s)...${c0}\n" "$TARGET_NAME" "$CROSS" "$BUILD_TYPE"

  # A full rebuild only removes this target's own build directory.
  if [ "$WANT_INCREMENTAL" != "1" ]; then
    execute "Removing ${BUILD_SUBDIR}/" "Failed to remove ${BUILD_SUBDIR}" rm -rf "$BUILD_DIR"
  fi
  mkdir -p "${BUILD_DIR}/lexilla" "${BUILD_DIR}/scintilla" "${BUILD_DIR}/scite" "${BUILD_DIR}/bin"

  # Order matters: SciTE links against the Lexilla and Scintilla libraries.
  execute "Building Lexilla"   "Lexilla build failed"   run_make "$LEXILLA_DIR"   "${LEXILLA_ARGS[@]}"   "${make_args[@]}"
  execute "Building Scintilla" "Scintilla build failed" run_make "$SCINTILLA_DIR" "${SCINTILLA_ARGS[@]}" "${make_args[@]}"
  execute "Building SciTE"     "SciTE build failed"     run_make "$SCITE_DIR"     "${SCITE_ARGS[@]}"     "${make_args[@]}"

  local warnings
  warnings=$(( $(grep -c 'warning:' "$LOG_FILE" || true) - warnings_before ))
  if [ "$WANT_PACKAGE" == "1" ]; then
    execute "Packaging to ${outdir#"$HERE"/}/" "Packaging failed" package_out "$outdir"
  else
    outdir="${BUILD_DIR}/bin"
  fi

  log "${GRE}Done! %s compiler warnings, log at ${CYA}%s${c0}\n" "$warnings" "$LOG_FILE"
  if [ "$WANT_PACKAGE" == "1" ]; then
    log "${GRE}Packaged %s files to ${CYA}%s${c0}\n" "$(find "$outdir" -type f | wc -l)" "$outdir"
  fi
  log "${GRE}Binaries:${c0}\n"
  local f
  for f in "$outdir"/*.exe "$outdir"/*.dll; do
    [ -f "$f" ] || continue
    log "  %-28s %9s bytes\n" "${f#"$HERE"/}" "$(stat -c %s "$f")"
  done
}

# Report a command line mistake, show the usage, and abort.
usage_error() {
  yell "${RED}$*${c0}\n"
  show_help 1
}

# The architecture comes first. Only the options that do not build anything
# may be used without one.
case ${1:-} in
  x86|x64)
      WANT_ARCH="$1"
      shift
      ;;
  --all)
      WANT_ALL=1
      shift
      ;;
  -h|--help|--version|-c|--clean)
      ;;
  "")
      usage_error "No architecture given (x86, x64 or --all)"
      ;;
  *)
      usage_error "The first argument must be x86, x64 or --all, not '$1'"
      ;;
esac

while :; do
  case ${1:-} in
    -h|--help)
        show_help
        ;;
    --version)
        show_version
        ;;
    -c|--clean)
        WANT_CLEAN=1
        ;;
    -i|--incremental)
        WANT_INCREMENTAL=1
        ;;
    -p|--package)
        WANT_PACKAGE=1
        ;;
    --nt4)
        WANT_NT4=1
        ;;
    --all)
        usage_error "--all takes the place of the architecture, so it must come first and alone"
        ;;
    -d|--debug)
        WANT_DEBUG=1
        ;;
    -v|--verbose)
        VERBOSE=1
        ;;
    -j|--jobs)
        [ -n "${2:-}" ] || usage_error "$1 needs a job count"
        JOB_COUNT="$2"
        shift
        ;;
    -j?*)
        JOB_COUNT="${1#-j}"
        ;;
    "")
        # No arguments left. An explicitly empty argument is also an error.
        [ "$#" -eq 0 ] && break
        usage_error "Empty argument"
        ;;
    -?*)
        usage_error "Unknown option '$1'"
        ;;
    *)
        usage_error "Unexpected argument '$1'"
        ;;
  esac
  shift
done

[[ "$JOB_COUNT" =~ ^[1-9][0-9]*$ ]] || usage_error "Invalid job count '$JOB_COUNT'"
if [ "$WANT_CLEAN" == "1" ]; then
  # --clean removes the objects and packages of every architecture, so it
  # takes no build options.
  if [ "$WANT_INCREMENTAL$WANT_PACKAGE$WANT_DEBUG$WANT_NT4$WANT_ALL" != "00000" ]; then
    usage_error "--clean cannot be combined with build options"
  fi
elif [ "$WANT_ALL" == "1" ]; then
  if [ "$WANT_NT4" == "1" ]; then
    usage_error "--all already includes the NT 4 build, so --nt4 cannot be added"
  fi
elif [ -z "$WANT_ARCH" ]; then
  usage_error "No architecture given (x86, x64 or --all)"
elif [ "$WANT_NT4" == "1" ] && [ "$WANT_ARCH" != "x86" ]; then
  usage_error "--nt4 is only valid with x86"
fi

if [ "$WANT_ALL" == "1" ]; then
  TARGETS=( x86 nt4 x64 )
elif [ "$WANT_ARCH" == "x64" ]; then
  TARGETS=( x64 )
elif [ "$WANT_NT4" == "1" ]; then
  TARGETS=( nt4 )
else
  TARGETS=( x86 )
fi

start_log

if [ "$WANT_CLEAN" == "1" ]; then
  TOTAL_STEPS=4
  log "${YEL}Cleaning build artifacts...${c0}\n"
  clean_all
  # Nothing went wrong, so the log of the clean itself is not worth keeping.
  rm -rf "${HERE}/out"
  printf "${GRE}Done cleaning.${c0}\n"
  exit 0
fi

# Check every toolchain before building anything, so that --all cannot fail
# on a missing compiler after the first targets have already been built.
for target in "${TARGETS[@]}"; do
  select_target "$target"
  check_toolchain
done

STEPS_PER_TARGET=4
if [ "$WANT_INCREMENTAL" == "1" ]; then
  STEPS_PER_TARGET=3
fi
if [ "$WANT_PACKAGE" == "1" ]; then
  STEPS_PER_TARGET=$((STEPS_PER_TARGET + 1))
fi
TOTAL_STEPS=$(( STEPS_PER_TARGET * ${#TARGETS[@]} ))

for target in "${TARGETS[@]}"; do
  select_target "$target"
  build_target
done
if [ "${#TARGETS[@]}" -gt 1 ]; then
  log "${GRE}All %d targets built.${c0}\n" "${#TARGETS[@]}"
fi

exit 0
