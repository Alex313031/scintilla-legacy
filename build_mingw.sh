#!/bin/bash

# Copyright (c) 2026 Alex313031.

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
SCRIPTVER="2.4.1"

export HERE=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

# The makefile paths are relative, so run from the repo root regardless of
# where the script was invoked from.
cd "$HERE" || die "Failed to cd into $HERE"

LOG_FILE="${HERE}/build.log"

# Toolchain prefix and target settings, passed to the makefiles. These are the
# makefiles' own defaults (Windows 2000, SSE); --nt4 changes them.
CROSS="i686-w64-mingw32"
TARGET_NAME="Windows 2000+, SSE"
TARGET_SUFFIX=""
TARGET_ARGS=()

LEXILLA_DIR="${HERE}/lexilla/src"
SCINTILLA_DIR="${HERE}/scintilla/win32"
SCITE_DIR="${HERE}/scite/win32"

JOB_COUNT=$(getconf _NPROCESSORS_ONLN)

WANT_DEBUG=0
WANT_CLEAN=0
WANT_INCREMENTAL=0
WANT_PACKAGE=0
WANT_NT4=0
VERBOSE=0

CURRENT_STEP=1
TOTAL_STEPS=0

show_help() {
  cat <<EOF
Usage:
  $SCRIPTNAME [options]

A script to cross compile Lexilla, Scintilla, and SciTE on Linux for legacy
32 bit Windows using MinGW. The default target is Windows 2000+ on a CPU
with SSE (Pentium III), built with the i686 toolchain.

Options:
  -h, --help         Show this help
  --version          Show script version
  -c, --clean        Remove build artifacts and exit
  -i, --incremental  Don't clean before building (the default is a full
                     rebuild). Don't mix with a change of --debug
                     or --nt4
  -d, --debug        Make a debug build (unoptimized, with symbols)
  --nt4              Experimental: target Windows NT 4 on a Pentium MMX
                     (x87 floating point, no SSE) using the i586 toolchain.
                     Packages into Release_NT4/ or Debug_NT4/
  -p, --package      After building, package a complete, runnable SciTE
                     (binaries, properties, docs and licenses) into
                     Release/, or Debug/ with --debug. That directory is
                     wiped and refilled each time
  -j, --jobs N       Number of parallel make jobs (default: $JOB_COUNT)
  -v, --verbose      Log build output to the console as well as build.log

Build output is logged to build.log; the previous log is kept as
build.log.old. Binaries end up in scite/bin/, scintilla/bin/ and lexilla/bin/.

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
  if [ -f "$LOG_FILE" ]; then
    mv -f "$LOG_FILE" "$LOG_FILE.old"
  fi
  printf '%s %s, started %s\n' "$SCRIPTNAME" "$SCRIPTVER" "$(date '+%Y-%m-%d %H:%M:%S')" > "$LOG_FILE"
}

# Switch the target settings to Windows NT 4 / Pentium MMX. The i586 toolchain
# is normally not on PATH, so fall back to the i586 directory that sits beside
# the i686 toolchain.
select_nt4() {
  CROSS="i586-w64-mingw32"
  TARGET_NAME="Windows NT 4+, Pentium MMX"
  TARGET_SUFFIX="_NT4"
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

# For --package: copy a complete, runnable SciTE into Release/ (or Debug/ for
# --debug), mirroring what upstream's scite/zipwscite.bat ships: binaries, properties,
# licenses, and the docs that the Help menu opens.
package_out() {
  local outdir="$1"
  local cpflags="-f"
  if [ "$VERBOSE" == "1" ]; then
    cpflags+=" -v"
  fi
  # Start from an empty directory so stale files from older builds can't linger.
  rm -rf "$outdir"
  mkdir -p "$outdir"
  cp $cpflags "${HERE}"/scite/bin/*.exe "${HERE}"/scite/bin/*.dll \
              "${HERE}"/scite/bin/*.properties \
              "${HERE}"/scite/License.txt \
              "${HERE}"/scite/doc/*.html "${HERE}"/scite/doc/*.png \
              "${HERE}"/scite/doc/*.jpg "${HERE}"/scite/doc/*.1 \
              "$outdir"/
  cp $cpflags "${HERE}/scite/lua/COPYRIGHT" "$outdir/luaCOPYRIGHT"
}

clean_out() {
  local dir
  for dir in "$LEXILLA_DIR" "$SCINTILLA_DIR" "$SCITE_DIR"; do
    execute "Cleaning ${dir#"$HERE"/}" "Failed to clean ${dir#"$HERE"/}" \
        run_make "$dir" clean
  done
  # The makefiles' clean rules leave these copies behind. The .properties
  # files in scite/bin/ are kept, as they may have been edited in place.
  execute "" "Failed to remove built binaries" \
      rm -f "${HERE}"/scite/bin/*.exe "${HERE}"/scite/bin/*.dll \
            "${HERE}"/scintilla/bin/*.dll "${HERE}"/lexilla/bin/*.dll
}

# Only for --clean: a build must not remove the package of the other target.
clean_packages() {
  execute "" "Failed to remove package directories" \
      rm -rf "${HERE}/Release" "${HERE}/Debug" \
             "${HERE}/Release_NT4" "${HERE}/Debug_NT4"
}

build_all() {
  local make_args=( -j"$JOB_COUNT" )
  local build_type="Release"
  local outdir="${HERE}/Release${TARGET_SUFFIX}"
  if [ "$WANT_DEBUG" == "1" ]; then
    make_args+=( DEBUG=1 )
    build_type="Debug"
    outdir="${HERE}/Debug${TARGET_SUFFIX}"
  fi

  log "${GRE}Building Lexilla, Scintilla, and SciTE for %s using %s (%s)...${c0}\n" "$TARGET_NAME" "$CROSS" "$build_type"

  # A fresh clone has no bin/ directories, since everything in them is ignored.
  mkdir -p "${HERE}/lexilla/bin" "${HERE}/scintilla/bin" "${HERE}/scite/bin"

  if [ "$WANT_INCREMENTAL" != "1" ]; then
    clean_out
  fi
  # Order matters: SciTE links against the Lexilla and Scintilla libraries.
  execute "Building Lexilla"   "Lexilla build failed"   run_make "$LEXILLA_DIR"   "${make_args[@]}"
  execute "Building Scintilla" "Scintilla build failed" run_make "$SCINTILLA_DIR" "${make_args[@]}"
  execute "Building SciTE"     "SciTE build failed"     run_make "$SCITE_DIR"     "${make_args[@]}"

  local warnings
  warnings=$(grep -c 'warning:' "$LOG_FILE" || true)
  if [ "$WANT_PACKAGE" == "1" ]; then
    execute "Packaging to ${outdir#"$HERE"/}/" "Packaging failed" package_out "$outdir"
  else
    outdir="${HERE}/scite/bin"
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
    -d|--debug)
        WANT_DEBUG=1
        ;;
    -v|--verbose)
        VERBOSE=1
        ;;
    -j|--jobs)
        [ -n "${2:-}" ] || die "$1 needs a job count"
        JOB_COUNT="$2"
        shift
        ;;
    -j?*)
        JOB_COUNT="${1#-j}"
        ;;
    --)
        shift
        break
        ;;
    -?*)
        yell "${RED}Unknown option '$1'${c0}\n"
        show_help 1
        ;;
    *)
        break
  esac
  shift
done

[[ "$JOB_COUNT" =~ ^[1-9][0-9]*$ ]] || die "Invalid job count '$JOB_COUNT'"
if [ "$WANT_CLEAN" == "1" ] && [ "$WANT_INCREMENTAL" == "1" ]; then
  die "Cannot specify both --clean and --incremental"
fi
if [ "$WANT_CLEAN" == "1" ] && [ "$WANT_PACKAGE" == "1" ]; then
  die "Cannot specify both --clean and --package"
fi

if [ "$WANT_NT4" == "1" ]; then
  select_nt4
fi

start_log
check_toolchain

if [ "$WANT_CLEAN" == "1" ]; then
  TOTAL_STEPS=3
  log "${YEL}Cleaning build artifacts...${c0}\n"
  clean_out
  clean_packages
  log "${GRE}Done cleaning.${c0}\n"
  exit 0
fi

TOTAL_STEPS=6
if [ "$WANT_INCREMENTAL" == "1" ]; then
  TOTAL_STEPS=3
fi
if [ "$WANT_PACKAGE" == "1" ]; then
  TOTAL_STEPS=$((TOTAL_STEPS + 1))
fi
build_all

exit 0
