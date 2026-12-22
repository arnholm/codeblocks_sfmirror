# =============================================================================
# Code::Blocks - CMake build system
#
# Windows (MinGW-w64 / llvm-mingw, wxWidgets 3.3) replaces the workspaces
#   CB_ARCH=32  : src/CodeBlocks_wx33.workspace     + src/ContribPlugins_wx33.workspace
#   CB_ARCH=64  : src/CodeBlocks_wx33_64.workspace  + src/ContribPlugins_wx33_64.workspace
#   CB_ARCH=arm : src/CodeBlocks_wx33_arm.workspace
# and src/update.bat.
# Linux (GCC, wxWidgets 3.2, GTK3) replaces
#   CB_ARCH=unix: src/CodeBlocks_wx32-unix.workspace + src/ContribPlugins_wx32-unix.workspace
# and src/update ("./update32").
#
#   Windows: cmake -S . -B build64 -G Ninja -DCB_WX_BASE=C:/wx33_64
#            cmake --build build64             -> build64/devel33_64
#            cmake --install build64 --strip   -> build64/output33_64
#   Linux:   cmake -S . -B build -G Ninja
#            cmake --build build               -> build/devel32   (./run.sh)
#            cmake --install build --strip     -> build/output32  (./run.sh)
# =============================================================================

cmake_minimum_required(VERSION 3.16)

project(CodeBlocks LANGUAGES C CXX)
if(WIN32)
  enable_language(RC)
elseif(APPLE)
  message(FATAL_ERROR "There are no macOS project files to mirror; use the autotools build.")
endif()

# Every compiler switch comes from the project files ($(#CB_RELEASE_TYPE) included),
# so CMake's per-configuration defaults are cleared.
foreach(_lang C CXX RC)
  foreach(_cfg DEBUG RELEASE RELWITHDEBINFO MINSIZEREL)
    set(CMAKE_${_lang}_FLAGS_${_cfg} "")
  endforeach()
endforeach()

# Code::Blocks links exactly the libraries listed in the project files; CMake's
# default Windows libraries (-lkernel32 -luser32 ...) are not added.
set(CMAKE_C_STANDARD_LIBRARIES "")
set(CMAKE_CXX_STANDARD_LIBRARIES "")

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

set(CB_TRUNK "${CMAKE_CURRENT_SOURCE_DIR}")
set(CB_SRC   "${CB_TRUNK}/src")

# $(#CB_RELEASE_TYPE): optimisation / debug switches (both platforms)
if(NOT DEFINED CACHE{CB_RELEASE_TYPE})
  if(CMAKE_BUILD_TYPE STREQUAL "Release")
    set(_rt "-O2")
  elseif(CMAKE_BUILD_TYPE STREQUAL "RelWithDebInfo")
    set(_rt "-O2 -g")
  elseif(CMAKE_BUILD_TYPE STREQUAL "MinSizeRel")
    set(_rt "-Os")
  else()
    set(_rt "-g")                     # wiki: "Enter -g in the base field as a default"
  endif()
  set(CB_RELEASE_TYPE "${_rt}" CACHE STRING "Global variable cb_release_type (e.g. -g or -O2)")
endif()
separate_arguments(CB_RELEASE_TYPE UNIX_COMMAND "${CB_RELEASE_TYPE}")

set(CB_AUTOREVISION_EXECUTABLE "" CACHE FILEPATH
    "Host autorevision executable (only needed when cross-compiling)")
set(CB_SVN_EXECUTABLE "" CACHE FILEPATH "svn executable passed to autorevision (optional)")
option(CB_INSTALL_FROM_COMMANDS
    "Also install files that project files copy directly to output* (already covered by the devel tree)" OFF)
set(CB_ZIP_STAGE_DIR "${CMAKE_BINARY_DIR}/zipstage")
set(CB_OUTPUT_DIR "<install>")            # only used in comments of generated files

include(CbHelpers)

# =============================================================================
# Linux
# =============================================================================
if(NOT WIN32)
  set(CB_ARCH unix CACHE INTERNAL "Architecture (Unix build)")
  set(CB_PLATFORM unix)
  message(STATUS "Code::Blocks: Unix build (projects *_wx32-unix.cbp)")
  set(CB_DEVEL_DIR "${CMAKE_BINARY_DIR}/devel32" CACHE PATH
      "Folder of the runnable development build (devel32)")
  set(CB_OBJS_DIR "${CMAKE_BINARY_DIR}/objs32")
  if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(CMAKE_INSTALL_PREFIX "${CMAKE_BINARY_DIR}/output32" CACHE PATH
        "Install prefix (update script: output32)" FORCE)
  endif()
  # custom variables defined in the projects (<Environment>)
  set(CB_WX_CONFIG  "wx-config --version=3.2" CACHE STRING "Project variable WX_CONFIG")
  set(CB_GTK_VERSION "gtk+-3.0" CACHE STRING "Project variable GTK_VERSION")
  # Code::Blocks sets no run path; devel32/run.sh and output32/run.sh set
  # LD_LIBRARY_PATH instead (written like the update script does)
  set(CMAKE_SKIP_BUILD_RPATH ON)
  set(CMAKE_SKIP_INSTALL_RPATH ON)

  include(CbUpdateUnix)
  include(CbInstall)
  include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/unix/CbProjects.cmake")
  cb_update_finalize()
  cb_install_finalize()
  return()
endif()

# =============================================================================
# Windows
# =============================================================================
set(CB_PLATFORM windows)

# --- Architecture --------------------------------------------------------------
if(NOT CB_ARCH)
  if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(ARM64|arm64|aarch64)$")
    set(_arch arm)
  elseif(CMAKE_SIZEOF_VOID_P EQUAL 4)
    set(_arch 32)
  else()
    set(_arch 64)
  endif()
  set(CB_ARCH "${_arch}" CACHE STRING "Target architecture: 32 (wx33), 64 (wx33_64) or arm (wx33_arm)")
endif()
set_property(CACHE CB_ARCH PROPERTY STRINGS 32 64 arm)
if(NOT CB_ARCH MATCHES "^(32|64|arm)$")
  message(FATAL_ERROR "CB_ARCH must be 32, 64 or arm")
endif()
set(_suffix_32 "")
set(_suffix_64 "_64")
set(_suffix_arm "_arm")
set(CB_VARIANT_SUFFIX "${_suffix_${CB_ARCH}}")
set(_exarch_32 win32)
set(_exarch_64 win64)
set(_exarch_arm winarm)
set(CB_EXCHNDL_ARCH "${_exarch_${CB_ARCH}}")
message(STATUS "Code::Blocks: architecture ${CB_ARCH} (projects *_wx33${CB_VARIANT_SUFFIX}.cbp)")

# --- Folders -------------------------------------------------------------------
set(CB_DEVEL_DIR "${CMAKE_BINARY_DIR}/devel33${CB_VARIANT_SUFFIX}" CACHE PATH
    "Folder of the runnable development build (devel33*)")
set(CB_OBJS_DIR "${CMAKE_BINARY_DIR}/objs33${CB_VARIANT_SUFFIX}")
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
  set(CMAKE_INSTALL_PREFIX "${CMAKE_BINARY_DIR}/output33${CB_VARIANT_SUFFIX}" CACHE PATH
      "Install prefix (update.bat: output33*)" FORCE)
endif()

# --- Global variables of the project files -------------------------------------
# $(#wx33*)            -> CB_WX_BASE / CB_WX_INCLUDE / CB_WX_LIB
set(CB_WX_BASE "" CACHE PATH "wxWidgets 3.3 root ($(#wx33), $(#wx33_64), $(#wx33_arm))")
if(NOT CB_WX_BASE)
  message(FATAL_ERROR "Set CB_WX_BASE to the wxWidgets 3.3 folder (Code::Blocks global variable wx33${CB_VARIANT_SUFFIX}).")
endif()
set(CB_WX_INCLUDE "${CB_WX_BASE}/include" CACHE PATH "$(#wx33*.include)")
set(CB_WX_LIB     "${CB_WX_BASE}/lib"     CACHE PATH "$(#wx33*.lib)")
# custom variables defined in every project (<Environment>)
set(CB_WX_CFG     ""   CACHE STRING "Project variable WX_CFG")
set(CB_WX_SUFFIX  "u"  CACHE STRING "Project variable WX_SUFFIX")
set(CB_WX_VERSION "33" CACHE STRING "Project variable WX_VERSION")
# wx DLL build folder: gcc_dll$(WX_CFG) (x86) / clang_x64_dll_mono (arm)
if(CB_ARCH STREQUAL "arm")
  set(_dlldir "${CB_WX_LIB}/clang_x64_dll_mono")
else()
  set(_dlldir "${CB_WX_LIB}/gcc_dll${CB_WX_CFG}")
endif()
set(CB_WX_DLLDIR "${_dlldir}" CACHE PATH "wxWidgets DLL library folder")
# $(#CB_CPP_STD): C++ standard (configure.ac requires C++17)
set(CB_CPP_STD "-std=gnu++17" CACHE STRING "Global variable cb_cpp_std")
# the variables are used as lists of switches in the generated files
separate_arguments(CB_CPP_STD UNIX_COMMAND "${CB_CPP_STD}")

# --- Projects ------------------------------------------------------------------
include(CbUpdateWindows)
include(CbInstall)
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/windows/CbProjects.cmake")
cb_update_finalize()
cb_install_finalize()
