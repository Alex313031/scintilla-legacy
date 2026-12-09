# Make file for Scintilla on Windows
# @file makefile
# Copyright 1998-2010 by Neil Hodgson <neilh@scintilla.org>
# The License.txt file describes the conditions under which this software may be distributed.
# This makefile assumes Mingw-w64 GCC 9.0+ is used and changes will be needed to use other compilers.
# Clang 9.0+ can be used with CLANG=1 on command line.

.PHONY: all clean analyze depend

.SUFFIXES: .cxx .c .o .h .a

DIR_O=.
DIR_BIN=../bin

COMPONENT = $(DIR_BIN)/Scintilla.dll
LIBSCI = $(DIR_BIN)/libscintilla.a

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

BASE_CFLAGS = -DWIN_TARGET=$(WIN_TARGET) -DWINVER=$(WIN_TARGET) -D_WIN32_WINNT=$(WIN_TARGET) -D_WIN64_WINNT=0x0502 -D_WIN32_IE=$(WIN_IE) $(ARCH_FLAGS)

WARNINGS = -Wpedantic -Wall -Wextra -Wunused-function

DEFINES += -D_CRT_SECURE_NO_DEPRECATE

ifdef CLANG
  CC = clang
  CXX = clang++
  RANLIB = ranlib
  WINDRES = windres
else
  # MinGW GCC
  CC = $(MINGW_PREFIX)-gcc
  CXX = $(MINGW_PREFIX)-g++
  LD = $(MINGW_PREFIX)-g++
  RANLIB = $(MINGW_PREFIX)-ranlib
  WINDRES = $(MINGW_PREFIX)-windres
  LIBSMINGW = -lstdc++
  STRIPOPTION = -s
  WARNINGS += -Wconversion
endif
ARFLAGS = rc

# Environment variable windir always defined on Win32

# Take care of changing Unix style '/' directory separator to '\' on Windows.
# Only when actually running on Windows: windir is also set when cross compiling
# from Linux, where backslashes would stop clean from deleting anything.
normalize = $(if $(filter Windows_NT,$(OS)),$(subst /,\,$1),$1)

PYTHON = python3

ifeq ($(OS),Windows_NT)
  DEL = $(if $(wildcard $(dir $(SHELL))rm.exe), $(dir $(SHELL))rm.exe -f, del /q)
else
  DEL = rm -f
endif

vpath %.h ../src ../include
vpath %.cxx ../src

LDFLAGS = -shared -static -static-libgcc -static-libstdc++ -municode
LIBS=-lgdi32 -luser32 -limm32 -lole32 -luuid -loleaut32 -ladvapi32 $(LIBSMINGW)

INCLUDES=-I ../include -I ../src

BASE_FLAGS += $(BASE_CFLAGS) $(WARNINGS)

ifdef NO_CXX11_REGEX
  DEFINES += -DNO_CXX11_REGEX
endif

DEFINES += -D$(if $(DEBUG),DEBUG,NDEBUG) -DUNICODE -D_UNICODE
BASE_FLAGS += $(if $(DEBUG),-g,-O3)

ifndef DEBUG
  STRIPFLAG=$(STRIPOPTION)
endif

CXX_BASE_FLAGS = -std=c++20 $(BASE_FLAGS)
CXX_ALL_FLAGS =$(DEFINES) $(INCLUDES) $(CXX_BASE_FLAGS)

all:	$(COMPONENT) $(LIBSCI)

clean:
	$(DEL) $(call normalize, $(addprefix $(DIR_O)/, *.exe *.o *.a *.obj *.dll *.res *.map *.plist) $(COMPONENT) $(LIBSCI))

$(DIR_O)/%.o: %.cxx
	$(CXX) $(CXX_ALL_FLAGS) $(CXXFLAGS) -c $< -o $@

analyze:
	$(CXX) --analyze $(CXX_ALL_FLAGS) $(CXXFLAGS) *.cxx ../src/*.cxx

depend deps.mak:
	$(PYTHON) DepGen.py

# Required for base Scintilla
SRC_OBJS = \
	$(DIR_O)/AutoComplete.o \
	$(DIR_O)/CallTip.o \
	$(DIR_O)/CaseConvert.o \
	$(DIR_O)/CaseFolder.o \
	$(DIR_O)/CellBuffer.o \
	$(DIR_O)/ChangeHistory.o \
	$(DIR_O)/CharacterCategoryMap.o \
	$(DIR_O)/CharacterType.o \
	$(DIR_O)/CharClassify.o \
	$(DIR_O)/ContractionState.o \
	$(DIR_O)/DBCS.o \
	$(DIR_O)/Decoration.o \
	$(DIR_O)/Document.o \
	$(DIR_O)/EditModel.o \
	$(DIR_O)/Editor.o \
	$(DIR_O)/EditView.o \
	$(DIR_O)/Geometry.o \
	$(DIR_O)/Indicator.o \
	$(DIR_O)/KeyMap.o \
	$(DIR_O)/LineMarker.o \
	$(DIR_O)/MarginView.o \
	$(DIR_O)/PerLine.o \
	$(DIR_O)/PositionCache.o \
	$(DIR_O)/RESearch.o \
	$(DIR_O)/RunStyles.o \
	$(DIR_O)/Selection.o \
	$(DIR_O)/Style.o \
	$(DIR_O)/UndoHistory.o \
	$(DIR_O)/UniConversion.o \
	$(DIR_O)/UniqueString.o \
	$(DIR_O)/ViewStyle.o \
	$(DIR_O)/XPM.o

COMPONENT_OBJS = \
	$(SRC_OBJS) \
	$(DIR_O)/HanjaDic.o \
	$(DIR_O)/PlatWin.o \
	$(DIR_O)/ListBox.o \
	$(DIR_O)/SurfaceGDI.o \
	$(DIR_O)/SurfaceD2D.o \
	$(DIR_O)/ScintillaBase.o \
	$(DIR_O)/ScintillaWin.o

SHARED_OBJS = \
	$(DIR_O)/ScintillaDLL.o \
	$(DIR_O)/ScintRes.o

$(COMPONENT): $(COMPONENT_OBJS) $(SHARED_OBJS)
	$(CXX) $(LDFLAGS) -o $@ $(STRIPFLAG) $^ $(CXXFLAGS) $(LIBS)

$(LIBSCI): $(COMPONENT_OBJS)
	$(AR) $(ARFLAGS) $@ $^
	$(RANLIB) $@

# Automatically generate dependencies for most files with "make depend"
include deps.mak

$(DIR_O)/ScintRes.o: ScintRes.rc
	$(WINDRES) $< $@

