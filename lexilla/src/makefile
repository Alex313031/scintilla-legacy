# Make file for Lexilla
# @file makefile
# Copyright 2019 by Neil Hodgson <neilh@scintilla.org>
# The License.txt file describes the conditions under which this software may be distributed.
# This works on Windows or Linux using GCC 9.0+
# This works on Windows, Linux, or macOS using Clang 9.0+
# On Windows, it is tested with Mingw-w64 GCC and Clang.
# on macOS, it always uses Clang
# For debug versions define DEBUG on the command line:
#     make DEBUG=1
# On Windows, to build with MSVC, run lexilla.mak

.PHONY: all clean analyze depend

.SUFFIXES: .cxx

DIR_O=.
DIR_BIN=../bin

WARNINGS = -Wpedantic -Wall -Wextra

# Legacy Windows target, overridable on the command line.
# Defaults: 32 bit, Windows 2000 API level, SSE only (no SSE2) so it runs on Pentium III.
# build_mingw.sh passes other values for its other targets:
#   x86 --nt4    MINGW_PREFIX=i586-w64-mingw32 WIN_TARGET=0x0400
#                ARCH_FLAGS="-mfpmath=387 -mmmx -mno-fxsr -mno-sse -mno-sse2"
#   x64          MINGW_PREFIX=x86_64-w64-mingw32 WIN_TARGET=0x0502
#                ARCH_FLAGS="-mfpmath=sse -msse2"
MINGW_PREFIX ?= i686-w64-mingw32
WIN_TARGET ?= 0x0500
WIN_IE ?= 0x501
ARCH_FLAGS ?= -mfpmath=sse -mfxsr -msse

ifdef windir
    SHARED_NAME = lexilla
    SHAREDEXTENSION = dll
ifdef CLANG
    WINDRES ?= windres
else
    WINDRES = $(MINGW_PREFIX)-windres
endif
    VERSION_RESOURCE = $(DIR_O)/LexillaVersion.o
else
    SHARED_NAME = liblexilla
    ifeq ($(shell uname),Darwin)
        CLANG := 1
        LDFLAGS += -dynamiclib
        SHAREDEXTENSION = dylib
        BASE_FLAGS += -arch arm64 -arch x86_64
        LDFLAGS += -arch arm64 -arch x86_64
    else
        SHAREDEXTENSION = so
    endif
    BASE_FLAGS += -fvisibility=hidden
endif

LEXILLA=$(DIR_BIN)/$(SHARED_NAME).$(SHAREDEXTENSION)
LIBLEXILLA=$(DIR_BIN)/liblexilla.a

ifdef windir
BASE_CFLAGS = -DWIN_TARGET=$(WIN_TARGET) -DWINVER=$(WIN_TARGET) -D_WIN32_WINNT=$(WIN_TARGET) -D_WIN64_WINNT=0x0502 -D_WIN32_IE=$(WIN_IE) $(ARCH_FLAGS)
DEFINES += -DUNICODE -D_UNICODE
endif

BASE_FLAGS += -std=c++20 $(BASE_CFLAGS)

ifdef CLANG
CXX = clang++
ifdef windir
# Clang on Win32 uses MSVC headers so will complain about strcpy without this
DEFINES += -D_CRT_SECURE_NO_DEPRECATE=1
endif
else
ifdef windir
# MinGW cross toolchain is only for Windows targets; native builds use the host compiler
CC = $(MINGW_PREFIX)-gcc
CXX = $(MINGW_PREFIX)-g++
LD = $(MINGW_PREFIX)-g++
ifndef DEBUG
STRIPFLAG = -s
endif
endif
endif

ifdef windir
    LDFLAGS += -municode -static-libgcc -static-libstdc++
	ifndef CLANG
	    LDFLAGS += -Wl,--kill-at
	endif
else
    BASE_FLAGS += -fPIC
endif

# Take care of changing Unix style '/' directory separator to '\' on Windows.
# Only when actually running on Windows: windir is also set when cross compiling
# from Linux, where backslashes would stop clean from deleting anything.
normalize = $(if $(filter Windows_NT,$(OS)),$(subst /,\,$1),$1)

PYTHON = python3

ifdef windir
    RANLIB = $(MINGW_PREFIX)-ranlib
ifeq ($(OS),Windows_NT)
    DEL = $(if $(wildcard $(dir $(SHELL))rm.exe), $(dir $(SHELL))rm.exe -f, del /q)
else
    DEL = rm -f
endif
else
    RANLIB ?= ranlib
    DEL = rm -f
endif

SCINTILLA_INCLUDE = ../../scintilla/include

vpath %.h ../include ../../scintilla/include ../lexlib
vpath %.cxx ../src ../lexlib ../lexers

DEFINES += -D$(if $(DEBUG),DEBUG,NDEBUG)
BASE_FLAGS += $(if $(DEBUG),-g,-O3)

INCLUDES = -I ../include -I $(SCINTILLA_INCLUDE) -I ../lexlib
LDFLAGS += -shared

BASE_FLAGS += $(WARNINGS)

all:	$(SCINTILLA_INCLUDE) $(LEXILLA) $(LIBLEXILLA)

clean:
	$(DEL) $(call normalize, $(addprefix $(DIR_O)/, *.o *.obj *.a *.res *.map *.plist) $(LEXILLA) $(LIBLEXILLA))

$(DIR_O)/%.o: %.cxx
	$(CXX) $(DEFINES) $(INCLUDES) $(BASE_FLAGS) $(CPPFLAGS) $(CXXFLAGS) -c $< -o $@

$(DIR_O)/%.o: %.rc
	$(WINDRES) $< $@

analyze:
	$(CXX) --analyze $(DEFINES) $(INCLUDES) $(BASE_FLAGS) $(CXXFLAGS) *.cxx ../lexlib/*.cxx ../lexers/*.cxx

depend deps.mak:
	$(PYTHON) DepGen.py

$(SCINTILLA_INCLUDE):
	@echo Scintilla must be installed at ../../scintilla to provide access to Scintilla headers.

LEXERS:=$(sort $(notdir $(wildcard ../lexers/Lex*.cxx)))

OBJS = Lexilla.o

# Required by lexers
LEXLIB_OBJS=\
	Accessor.o \
	CharacterCategory.o \
	CharacterSet.o \
	DefaultLexer.o \
	InList.o \
	LexAccessor.o \
	LexerBase.o \
	LexerModule.o \
	LexerSimple.o \
	OptionSet.o \
	PropSetSimple.o \
	StyleContext.o \
	WordList.o

# Required by libraries and DLLs that include lexing
LEXILLA_OBJS := $(addprefix $(DIR_O)/, $(OBJS) $(LEXLIB_OBJS) $(LEXERS:.cxx=.o))

$(LEXILLA): $(LEXILLA_OBJS) $(VERSION_RESOURCE)
	$(CXX) $(CXXFLAGS) $(LDFLAGS) $(STRIPFLAG) $^ -o $@

$(LIBLEXILLA):  $(LEXILLA_OBJS)
ifeq ($(SHAREDEXTENSION),dylib)
	libtool -static -o $@ $^
else
	$(AR) rc $@ $^
	$(RANLIB) $@
endif

# Automatically generate dependencies for most files with "make deps"
include deps.mak
