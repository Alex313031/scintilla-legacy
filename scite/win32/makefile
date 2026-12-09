# Make file for SciTE on Windows
# Copyright 1998-2010 by Neil Hodgson <neilh@scintilla.org>
# The License.txt file describes the conditions under which this software may be distributed.
# This makefile assumes the mingw32 version of GCC 4.x is used and changes will
# be needed to use other compilers.

.PHONY: all clean analyze depend

.SUFFIXES: .cxx .properties
# This assignment also ends the .SUFFIXES rule so the tab indented lines below are not taken as its recipe
WINDRES ?= windres

# Where things are built, overridable on the command line so each target can
# have its own directories outside the source tree (build_mingw.sh does this).
# The directories must already exist.
#   DIR_O          object files
#   DIR_BIN        SciTE.exe, Sc1.exe, and the DLLs and properties copied beside them
#   LEXILLA_BIN    where the Lexilla build put lexilla.dll and liblexilla.a
#   SCINTILLA_BIN  where the Scintilla build put Scintilla.dll and libscintilla.a
DIR_O = .
DIR_BIN = ../bin
LEXILLA_BIN = ../../lexilla/bin
SCINTILLA_BIN = ../../scintilla/bin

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

# normalize changes Unix style '/' directory separator to '\' for Windows shell
ifeq (\,$(shell echo \\))
	SHELL_TYPE = sh
	normalize = $1
else
	normalize = $(subst /,\,$1)
endif

PYTHON = python3

WARNINGS += -Wall -pedantic -Wextra

ifdef CLANG
	# Can choose aspect to sanitize: address and undefined can simply change SANITIZE but for
	# thread also need to create Position Independent Executable -> search online documentation
	SANITIZE = address
	#SANITIZE = undefined
	CXX = clang++
	CC = clang
	# Microsoft headers are used so _CRT_SECURE_NO_DEPRECATE avoids warnings for standard library like strcat,
	DEFINES += -D_CRT_SECURE_NO_DEPRECATE
	BASE_FLAGS += -fsanitize=$(SANITIZE)
else
	CC = $(MINGW_PREFIX)-gcc
	CXX = $(MINGW_PREFIX)-g++
	LD = $(MINGW_PREFIX)-g++
	RANLIB = $(MINGW_PREFIX)-ranlib
	WINDRES = $(MINGW_PREFIX)-windres
	# Only enable conversion warnings for C++ as Lua implementation less type-safe
	CXXFLAGS += -Wconversion
	SUBSYSTEM_OPT = -Xlinker --subsystem -Xlinker windows
endif

ifeq ($(OS),Windows_NT)
	DEL = $(if $(wildcard $(dir $(SHELL))rm.exe), $(dir $(SHELL))rm.exe -f, del)
	COPY = $(if $(wildcard $(dir $(SHELL))cp.exe), $(dir $(SHELL))cp.exe -a, xcopy /Y)
else
	DEL = rm -f
	COPY = cp -a
endif

# uxtheme is not linked as it is missing before Windows XP. Strips.cxx finds the
# theme functions at run time instead, so every target is themed where possible.
DEFINES += -DWIN_TARGET=$(WIN_TARGET) -DWINVER=$(WIN_TARGET) -D_WIN32_WINNT=$(WIN_TARGET) -D_WIN64_WINNT=0x0502 -D_WIN32_IE=$(WIN_IE)

PROG = $(DIR_BIN)/SciTE.exe
PROGSTATIC = $(DIR_BIN)/Sc1.exe
DEFINES += -DUNICODE -D_UNICODE

vpath %.h ../src ../../lexilla/include ../../lexilla/access ../../scintilla/include
vpath %.cxx ../src ../../lexilla/access ../../scintilla/call
vpath %.a $(LEXILLA_BIN) $(SCINTILLA_BIN)

LIBS += -lgdi32 -luser32 -limm32 -lole32 -luuid -loleaut32 -lshell32 -lcomdlg32 -lcomctl32 -ladvapi32

CXXFLAGS += -std=c++20

DEFINES += -D$(if $(DEBUG),DEBUG,NDEBUG)
BASE_FLAGS += $(ARCH_FLAGS)
BASE_FLAGS += $(if $(DEBUG),-g,-O3)

ifndef DEBUG
	ifndef CLANG
		STRIPFLAG = -s
	endif
endif

ifndef NO_LUA
	LUA_CORE_OBJS = lapi.o lcode.o lctype.o ldebug.o ldo.o ldump.o lfunc.o lgc.o llex.o \
			lmem.o lobject.o lopcodes.o lparser.o lstate.o lstring.o \
			ltable.o ltm.o lundump.o lvm.o lzio.o

	LUA_LIB_OBJS =	lauxlib.o lbaselib.o lbitlib.o lcorolib.o ldblib.o liolib.o lmathlib.o ltablib.o \
			lstrlib.o loadlib.o loslib.o linit.o lutf8lib.o

	LUA_OBJS = LuaExtension.o $(LUA_CORE_OBJS) $(LUA_LIB_OBJS)

	vpath %.c ../lua/src ../lua/src/lib

	INCLUDES += -I ../lua/src
	CFLAGS += -DLUA_USER_H=\"scite_lua_win.h\"
else
	DEFINES += -DNO_LUA
endif

INCLUDES += -I ../../lexilla/include -I ../../lexilla/access -I ../../scintilla/include -I ../src
RCINCLUDEDIRS=--include-dir ../src

CBASEFLAGS = $(LUA_DEFINES) $(WIDEFLAGS)

LDFLAGS += -municode -static-libgcc -static-libstdc++

$(DIR_O)/%.o: %.cxx
	$(CXX) $(DEFINES) $(INCLUDES) $(WARNINGS) $(CPPFLAGS) $(BASE_FLAGS) $(CXXFLAGS) -c $< -o $@

$(DIR_O)/%.o: %.c
	$(CC) $(DEFINES) $(INCLUDES) $(WARNINGS) $(CPPFLAGS) $(BASE_FLAGS) $(CFLAGS) -c $< -o $@

SHAREDOBJS=\
	Cookie.o \
	DirectorExtension.o \
	EditorConfig.o \
	ExportHTML.o \
	ExportPDF.o \
	ExportRTF.o \
	ExportTEX.o \
	ExportXML.o \
	FilePath.o \
	FileWorker.o \
	GUIWin.o \
	IFaceTable.o \
	JobQueue.o \
	LexillaAccess.o \
	MatchMarker.o \
	MultiplexExtension.o \
	PathMatch.o \
	PropSetFile.o \
	ScintillaCall.o \
	ScintillaWindow.o \
	SciTEBase.o \
	SciTEBuffers.o \
	SciTEIO.o \
	SciTEProps.o \
	SciTEWinBar.o \
	SciTEWinDlg.o \
	StringHelpers.o \
	StringList.o \
	Strips.o \
	StyleDefinition.o \
	StyleWriter.o \
	UniqueInstance.o \
	Utf8_16.o \
	WinBasics.o

OTHER_OBJS = $(addprefix $(DIR_O)/, $(SHAREDOBJS) $(LUA_OBJS) SciTERes.o SciTEWin.o)

OBJS = $(DIR_O)/Credits.o $(OTHER_OBJS)

DLLS=$(DIR_BIN)/Scintilla.dll $(DIR_BIN)/lexilla.dll

NOTBINPROPS=SciTE.properties Embedded.properties
PROPS=$(addprefix $(DIR_BIN)/,$(filter-out $(NOTBINPROPS), $(notdir $(wildcard ../src/*.properties))))

all:	$(PROG) $(PROGSTATIC) $(DLLS) $(PROPS) $(LUA_SCRIPTS)

clean:
	$(DEL) $(call normalize,$(addprefix $(DIR_O)/, *.exe *.o *.obj *.dll *.res *.map *.plist))

analyze:
	clang --analyze $(DEFINES) $(INCLUDES) $(WARNINGS) $(CPPFLAGS) $(BASE_FLAGS) $(CXXFLAGS) *.cxx ../src/*.cxx

depend deps.mak:
	$(PYTHON) AppDepGen.py

$(DIR_BIN)/%.dll:	$(LEXILLA_BIN)/%.dll
	$(COPY) $(call normalize,$< $(@D))

$(DIR_BIN)/%.dll:	$(SCINTILLA_BIN)/%.dll
	$(COPY) $(call normalize,$< $(@D))

$(DIR_BIN)/%.properties:	../src/%.properties
	$(COPY) $(call normalize,$< $(@D))

$(PROG): $(OBJS)
	$(CXX) $(BASE_FLAGS) $(STRIPFLAG) $(SUBSYSTEM_OPT) -o  $@ $^ $(LDFLAGS) $(LIBS) $(LDLIBS)

# The two libraries are found through vpath
OBJSSTATIC = \
	$(addprefix $(DIR_O)/, $(SHAREDOBJS) Credits.o Sc1.o Sc1Res.o) \
	libscintilla.a \
	liblexilla.a \
	$(addprefix $(DIR_O)/, $(LUA_OBJS))

$(PROGSTATIC): $(OBJSSTATIC)
	$(CXX) $(BASE_FLAGS) $(STRIPFLAG) $(SUBSYSTEM_OPT) -static -o $@ $^ $(LDFLAGS) $(LIBS) $(LDLIBS)

# Automatically generate dependencies for most files with "make depend"
include deps.mak

$(DIR_O)/Sc1.o: SciTEWin.cxx SciTEWin.h SciTE.h PropSetFile.h \
 Scintilla.h Extender.h FilePath.h SciTEBase.h FileWorker.h JobQueue.h
	$(CXX) $(DEFINES) $(INCLUDES) $(WARNINGS) $(CPPFLAGS) $(BASE_FLAGS) $(CXXFLAGS) -D STATIC_BUILD -c $< -o $@

$(DIR_O)/SciTERes.o:	SciTERes.rc SciTE.h SciTE.exe.manifest
	$(WINDRES) $(RCINCLUDEDIRS) SciTERes.rc $@

# Embedded.properties is compiled into this resource, so a change to it must
# rebuild it or an incremental build leaves Sc1.exe with the old defaults.
$(DIR_O)/Sc1Res.o:	SciTERes.rc SciTE.h SciTE.exe.manifest ../src/Embedded.properties
	$(WINDRES) $(RCINCLUDEDIRS) SciTERes.rc --define STATIC_BUILD $@

# Make sure Credits gets rebuilt (so its about box gets a new
# date stamp) when any of the other objects are updated.
$(DIR_O)/Credits.o: $(OTHER_OBJS)
