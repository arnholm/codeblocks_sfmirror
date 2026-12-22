# =============================================================================
# Code::Blocks CMake build - helper functions
#
# The files in cmake/<platform>/ are produced by cbp2cmake.py from
# the Code::Blocks project files (Windows: *_wx33.cbp, *_wx33_64.cbp,
# *_wx33_arm.cbp; Unix: *_wx32-unix.cbp) and only call the functions below.
# Every cb_target_*() call may be restricted to one architecture with
# "ARCH <32|64|arm|unix>"; the call is ignored for the others.
# =============================================================================

include_guard(GLOBAL)

set(CB_STEP_SCRIPT "${CMAKE_CURRENT_LIST_DIR}/CbStep.cmake")
set_property(GLOBAL PROPERTY CB_ALL_PROJECTS "")
set_property(GLOBAL PROPERTY CB_ALL_TARGETS "")

# -----------------------------------------------------------------------------
# internal: strip "ARCH x" from an argument list; sets _cb_skip if not for us
# -----------------------------------------------------------------------------
macro(_cb_arch_filter)
  set(_cb_skip FALSE)
  set(_cb_args ${ARGN})
  list(LENGTH _cb_args _cb_n)
  if(_cb_n GREATER 1)
    list(GET _cb_args 0 _cb_a0)
    if(_cb_a0 STREQUAL "ARCH")
      list(GET _cb_args 1 _cb_a1)
      list(REMOVE_AT _cb_args 0 1)
      if(NOT _cb_a1 STREQUAL CB_ARCH)
        set(_cb_skip TRUE)
      endif()
    endif()
  endif()
endmacro()

# -----------------------------------------------------------------------------
# Projects
# -----------------------------------------------------------------------------
# cb_project(<name> ARCHES <arch>...)
# Defines the option CB_BUILD_<name> (ON) and CB_PROJECT_<name>_ENABLED.
function(cb_project name)
  cmake_parse_arguments(A "" "" "ARCHES" ${ARGN})
  string(MAKE_C_IDENTIFIER "${name}" id)
  if(name STREQUAL "CodeBlocks")
    set(CB_BUILD_${id} ON)                         # the core can not be switched off
  else()
    option(CB_BUILD_${id} "Build the Code::Blocks project ${name}" ON)
  endif()
  set(enabled FALSE)
  if(CB_BUILD_${id} AND CB_ARCH IN_LIST A_ARCHES)
    set(enabled TRUE)
  endif()
  set(CB_PROJECT_${id}_ENABLED ${enabled} PARENT_SCOPE)
  set_property(GLOBAL APPEND PROPERTY CB_ALL_PROJECTS "${name}")
  set_property(GLOBAL PROPERTY CB_PROJECT_${id}_ENABLED ${enabled})
  if(NOT enabled)
    if(NOT CB_ARCH IN_LIST A_ARCHES)
      message(STATUS "Code::Blocks: project ${name} is not part of the ${CB_ARCH} workspaces - skipped")
    else()
      message(STATUS "Code::Blocks: project ${name} disabled (CB_BUILD_${id}=OFF)")
    endif()
  endif()
endfunction()

# cb_project_depends(<name> <other-project>...)
# Workspace <Depends>: every target of <name> depends on all targets of the others.
function(cb_project_depends name)
  string(MAKE_C_IDENTIFIER "${name}" id)
  set_property(GLOBAL PROPERTY CB_PROJECT_${id}_DEPENDS ${ARGN})
endfunction()

# cb_project_post_target(<project> <out-var>)
# Project-level post-build steps: a custom target that runs after all targets
# of the project were built.
function(cb_project_post_target name outvar)
  string(MAKE_C_IDENTIFIER "${name}" id)
  set(t "${id}_project_post")
  add_custom_target(${t} ALL)
  get_property(tgts GLOBAL PROPERTY CB_PROJECT_${id}_TARGETS)
  if(tgts)
    add_dependencies(${t} ${tgts})
  endif()
  set_property(GLOBAL APPEND PROPERTY CB_PROJECT_${id}_TARGETS ${t})
  set(${outvar} ${t} PARENT_SCOPE)
endfunction()

# -----------------------------------------------------------------------------
# Targets
# -----------------------------------------------------------------------------
# cb_add_target(<name> <GUI|CONSOLE|STATIC|SHARED|COMMANDS>
#   PROJECT <p> TITLE <t> ARCHES <a>...
#   [OUTPUT_DIR <dir> OUTPUT_FILE <file>]            (same for all architectures)
#   [OUTPUT_DIR_<ARCH> <dir> OUTPUT_FILE_<ARCH> <file>]...
#   [IMPORT_LIB])                                      (cbp createStaticLib="1")
function(cb_add_target name type)
  set(one PROJECT TITLE OUTPUT_DIR OUTPUT_FILE OUTPUT_DIR_32 OUTPUT_FILE_32
          OUTPUT_DIR_64 OUTPUT_FILE_64 OUTPUT_DIR_ARM OUTPUT_FILE_ARM)
  cmake_parse_arguments(A "IMPORT_LIB" "${one}" "ARCHES" ${ARGN})
  if(NOT CB_ARCH IN_LIST A_ARCHES)
    return()
  endif()
  string(TOUPPER "${CB_ARCH}" AU)
  if(A_OUTPUT_DIR_${AU})
    set(A_OUTPUT_DIR "${A_OUTPUT_DIR_${AU}}")
    set(A_OUTPUT_FILE "${A_OUTPUT_FILE_${AU}}")
  endif()

  if(type STREQUAL "GUI" AND WIN32)
    add_executable(${name} WIN32)
  elseif(type STREQUAL "GUI")
    add_executable(${name})
  elseif(type STREQUAL "CONSOLE")
    add_executable(${name})
  elseif(type STREQUAL "STATIC")
    add_library(${name} STATIC)
  elseif(type STREQUAL "SHARED")
    add_library(${name} SHARED)
    # no automatic -D<name>_EXPORTS (the projects define their own export macros)
    set_target_properties(${name} PROPERTIES DEFINE_SYMBOL "")
    if(NOT WIN32)
      # Code::Blocks adds neither -fPIC (the projects do) nor -Wl,-soname
      set_target_properties(${name} PROPERTIES POSITION_INDEPENDENT_CODE OFF NO_SONAME ON)
    endif()
  else()
    add_custom_target(${name})
  endif()

  if(NOT type STREQUAL "COMMANDS")
    # file name exactly as Code::Blocks creates it
    string(REGEX REPLACE "\\.[^.]*$" "" stem "${A_OUTPUT_FILE}")
    string(REGEX MATCH "\\.[^.]*$" ext "${A_OUTPUT_FILE}")
    # "$<1:...>" keeps multi-config generators from adding a sub folder
    set_target_properties(${name} PROPERTIES
      OUTPUT_NAME "${stem}" PREFIX "" SUFFIX "${ext}"
      RUNTIME_OUTPUT_DIRECTORY "$<1:${A_OUTPUT_DIR}>"
      LIBRARY_OUTPUT_DIRECTORY "$<1:${A_OUTPUT_DIR}>")
    if(type STREQUAL "STATIC")
      set_target_properties(${name} PROPERTIES ARCHIVE_OUTPUT_DIRECTORY "$<1:${A_OUTPUT_DIR}>")
    elseif(type STREQUAL "SHARED" AND WIN32)
      if(A_IMPORT_LIB)
        # import library "lib<name>.a" next to the DLL (TARGET_OUTPUT_DIR/TARGET_OUTPUT_BASENAME)
        set_target_properties(${name} PROPERTIES
          IMPORT_PREFIX "lib" IMPORT_SUFFIX ".a"
          ARCHIVE_OUTPUT_DIRECTORY "$<1:${A_OUTPUT_DIR}>")
      else()
        # MinGW always writes an import library; keep it out of the devel tree
        set_target_properties(${name} PROPERTIES
          ARCHIVE_OUTPUT_DIRECTORY "$<1:${CB_OBJS_DIR}/implib>")
      endif()
    endif()
  endif()

  set_target_properties(${name} PROPERTIES CB_PROJECT "${A_PROJECT}" CB_TITLE "${A_TITLE}" CB_TYPE "${type}")
  string(MAKE_C_IDENTIFIER "${A_PROJECT}" id)
  set_property(GLOBAL APPEND PROPERTY CB_PROJECT_${id}_TARGETS ${name})
  set_property(GLOBAL APPEND PROPERTY CB_ALL_TARGETS ${name})
endfunction()

function(cb_target_sources tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    set(files "")
    foreach(f IN LISTS _cb_args)
      if(EXISTS "${f}")
        list(APPEND files "${f}")
      else()
        # the project file lists a file that is not in the sources (see report)
        file(RELATIVE_PATH rel "${CB_SRC}" "${f}")
        message(WARNING "${tgt}: source file listed in the project file does not exist: ${rel}")
      endif()
    endforeach()
    if(files)
      target_sources(${tgt} PRIVATE ${files})
    endif()
  endif()
endfunction()

# -std=c90 etc.: C only (the Unix projects list -std=c++17 and -std=c90 together)
function(cb_target_c_options tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    target_compile_options(${tgt} PRIVATE "$<$<COMPILE_LANGUAGE:C>:${_cb_args}>")
  endif()
endfunction()

# Compiler switches: C/C++ only (Code::Blocks does not pass them to windres)
function(cb_target_options tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    target_compile_options(${tgt} PRIVATE "$<$<COMPILE_LANGUAGE:C,CXX>:${_cb_args}>")
  endif()
endfunction()

# $(#CB_CPP_STD) and -std=c++/gnu++ switches: C++ only
function(cb_target_cxx_options tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    target_compile_options(${tgt} PRIVATE "$<$<COMPILE_LANGUAGE:CXX>:${_cb_args}>")
  endif()
endfunction()

function(cb_target_definitions tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    target_compile_definitions(${tgt} PRIVATE ${_cb_args})
  endif()
endfunction()

# <Compiler><Add directory=...>: C/C++ only
function(cb_target_include_directories tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    foreach(d IN LISTS _cb_args)
      target_include_directories(${tgt} PRIVATE "$<$<COMPILE_LANGUAGE:C,CXX>:${d}>")
    endforeach()
  endif()
endfunction()

# <ResourceCompiler><Add directory=...>: windres only
function(cb_target_rc_include_directories tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    foreach(d IN LISTS _cb_args)
      target_include_directories(${tgt} PRIVATE "$<$<COMPILE_LANGUAGE:RC>:${d}>")
    endforeach()
  endif()
endfunction()

function(cb_target_link_options tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    target_link_options(${tgt} PRIVATE ${_cb_args})
  endif()
endfunction()

function(cb_target_link_libraries tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    target_link_libraries(${tgt} PRIVATE ${_cb_args})
  endif()
endfunction()

function(cb_target_link_directories tgt)
  _cb_arch_filter(${ARGN})
  if(NOT _cb_skip AND _cb_args)
    target_link_directories(${tgt} PRIVATE ${_cb_args})
  endif()
endfunction()

# Option external_deps="..." of the cbp
function(cb_target_depends tgt)
  foreach(d IN LISTS ARGN)
    if(TARGET ${d})
      add_dependencies(${tgt} ${d})
    endif()
  endforeach()
endfunction()

# -----------------------------------------------------------------------------
# cb_backtick(<var> "<shell command>")
# `...` in a project file: Code::Blocks runs the command through the shell and
# inserts its output. Here it runs once when CMake configures; the output is
# stored in <var> as a list of switches.
# -----------------------------------------------------------------------------
function(cb_backtick var cmd)
  execute_process(COMMAND sh -c "${cmd}"
    OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE rc
    OUTPUT_STRIP_TRAILING_WHITESPACE)
  if(NOT rc EQUAL 0)
    string(STRIP "${err}" err)
    message(WARNING "`${cmd}` failed (${rc}): ${err}\n"
                    "The switches are left out, as Code::Blocks would do.")
    set(out "")
  endif()
  separate_arguments(out UNIX_COMMAND "${out}")
  set(${var} ${out} PARENT_SCOPE)
  set_property(GLOBAL APPEND PROPERTY CB_BACKTICKS "${var}=${cmd}")
endfunction()

# -----------------------------------------------------------------------------
# cb_script_compiler_version(<var> <STRGREATER_EQUAL|...> <version> "<switch>")
# Translation of the project script
#   [[if (GetCompilerFactory().GetCompilerVersionString(_T("gcc")) >= _T("4.0.0"))
#       print(_T("-Wno-attributes"));]]
# The script compares two wxString objects, i.e. lexically ("13.3.0" < "4.0.0"),
# so the same string comparison is used here.
# -----------------------------------------------------------------------------
function(cb_script_compiler_version var op version switch)
  set(res "")
  if(CMAKE_CXX_COMPILER_ID STREQUAL "GNU" AND CMAKE_CXX_COMPILER_VERSION ${op} "${version}")
    set(res "${switch}")
  endif()
  set(${var} ${res} PARENT_SCOPE)
endfunction()

# -----------------------------------------------------------------------------
# Build steps (translated <ExtraCommands>). CB_STEP_STAGE is PRE or POST.
# All steps run "cmake -P CbStep.cmake", so neither zip.exe nor cmd.exe is needed.
# -----------------------------------------------------------------------------
function(_cb_add_step tgt)
  foreach(a IN LISTS ARGN)
    if(a MATCHES "\\$[^{<]")
      # Ninja would silently drop the whole target
      message(FATAL_ERROR "_cb_add_step(${tgt}): '$' is not allowed in build step arguments: ${a}")
    endif()
  endforeach()
  if(CB_STEP_STAGE STREQUAL "PRE")
    set(when PRE_BUILD)
  else()
    set(when POST_BUILD)
  endif()
  add_custom_command(TARGET ${tgt} ${when}
    COMMAND ${CMAKE_COMMAND} ${ARGN} -P "${CB_STEP_SCRIPT}"
    VERBATIM)
endfunction()

# list -> "a|b|c" (a ';' would be split by add_custom_command)
function(_cb_join out)
  string(REPLACE ";" "|" s "${ARGN}")
  set(${out} "${s}" PARENT_SCOPE)
endfunction()

# zip [-j] [-r] [-m] <ARCHIVE> <FILES...>, run in folder BASE
function(cb_step_zip tgt)
  cmake_parse_arguments(A "JUNK;RECURSE;MOVE" "ARCHIVE;BASE;RENAME" "FILES" ${ARGN})
  _cb_join(files ${A_FILES})
  _cb_add_step(${tgt} -DCB_STEP=ZIP "-DCB_ARCHIVE=${A_ARCHIVE}" "-DCB_BASE=${A_BASE}"
    "-DCB_FILES=${files}" "-DCB_JUNK=${A_JUNK}" "-DCB_RECURSE=${A_RECURSE}"
    "-DCB_RENAME=${A_RENAME}" "-DCB_STAGE_ROOT=${CB_ZIP_STAGE_DIR}")
endfunction()

# copy/xcopy <BASE>/<FILES> <DEST> [RENAME name]
#   UNLESS_EXISTS <path>   "if not exist <path> ..."
#   ONLY_IF_EXISTS <path>  "if exist <path> ..."
function(cb_step_copy tgt)
  cmake_parse_arguments(A "" "BASE;DEST;RENAME;UNLESS_EXISTS;ONLY_IF_EXISTS" "FILES" ${ARGN})
  _cb_join(files ${A_FILES})
  _cb_add_step(${tgt} -DCB_STEP=COPY "-DCB_BASE=${A_BASE}" "-DCB_FILES=${files}"
    "-DCB_DEST=${A_DEST}" "-DCB_RENAME=${A_RENAME}"
    "-DCB_UNLESS_EXISTS=${A_UNLESS_EXISTS}" "-DCB_ONLY_IF_EXISTS=${A_ONLY_IF_EXISTS}")
endfunction()

function(cb_step_mkdir tgt dir)
  _cb_add_step(${tgt} -DCB_STEP=MKDIR "-DCB_DEST=${dir}")
endfunction()

function(cb_step_remove tgt path)
  _cb_add_step(${tgt} -DCB_STEP=REMOVE "-DCB_DEST=${path}")
endfunction()

function(cb_step_doxygen tgt dir doxyfile)
  find_program(DOXYGEN_EXECUTABLE doxygen)
  if(DOXYGEN_EXECUTABLE)
    add_custom_command(TARGET ${tgt} PRE_BUILD
      COMMAND "${DOXYGEN_EXECUTABLE}" "${doxyfile}" WORKING_DIRECTORY "${dir}" VERBATIM)
  else()
    message(STATUS "Code::Blocks: doxygen not found - documentation step of ${tgt} skipped")
  endif()
endfunction()

# Files that the cbp copies to the "output" tree -> install rule
function(cb_install_files srcdir pattern dest)
  if(CB_INSTALL_FROM_COMMANDS)
    install(DIRECTORY "${srcdir}/" DESTINATION "${dest}" FILES_MATCHING PATTERN "${pattern}")
  endif()
endfunction()

# -----------------------------------------------------------------------------
# autorevision: "$(TARGET_OBJECT_DIR)\autorevision +wx +int +t .. include/autorevision.h"
# (pre-build step of the sdk target). Runs before every build of the sdk.
# -----------------------------------------------------------------------------
function(cb_autorevision tgt)
  if(CB_AUTOREVISION_EXECUTABLE)
    set(exe "${CB_AUTOREVISION_EXECUTABLE}")
    set(dep "")
  elseif(CMAKE_CROSSCOMPILING)
    if(NOT EXISTS "${CB_SRC}/include/autorevision.h")
      message(WARNING "Cross-compiling: autorevision can not run on the build host. "
                      "Set CB_AUTOREVISION_EXECUTABLE to a host build of tools/autorevision "
                      "or provide include/autorevision.h.")
    endif()
    return()
  else()
    set(exe "$<TARGET_FILE:autorevision>")
    set(dep autorevision)
  endif()
  if(NOT TARGET cb_autorevision_run)
    set(svn_arg "")
    if(CB_SVN_EXECUTABLE)
      set(svn_arg "${CB_SVN_EXECUTABLE}")
    endif()
    add_custom_target(cb_autorevision_run
      # autorevision builds "<cwd>/<dir>/.svn" itself, so the folder must be relative
      COMMAND "${exe}" +wx +int +t .. include/autorevision.h ${svn_arg}
      WORKING_DIRECTORY "${CB_SRC}"
      COMMENT "autorevision: updating include/autorevision.h"
      VERBATIM)
    if(dep)
      add_dependencies(cb_autorevision_run ${dep})
    endif()
  endif()
  add_dependencies(${tgt} cb_autorevision_run)
endfunction()

# -----------------------------------------------------------------------------
# cb_update (update.bat / update script) runs last: it repacks archives that
# targets also write to.
# -----------------------------------------------------------------------------
function(cb_update_finalize)
  get_property(all GLOBAL PROPERTY CB_ALL_TARGETS)
  foreach(t IN LISTS all)
    if(TARGET ${t})
      add_dependencies(cb_update ${t})
    endif()
  endforeach()
endfunction()

# -----------------------------------------------------------------------------
# Finalisation: workspace dependencies
# -----------------------------------------------------------------------------
function(cb_finalize_projects)
  get_property(projects GLOBAL PROPERTY CB_ALL_PROJECTS)
  foreach(p IN LISTS projects)
    string(MAKE_C_IDENTIFIER "${p}" id)
    get_property(deps GLOBAL PROPERTY CB_PROJECT_${id}_DEPENDS)
    get_property(tgts GLOBAL PROPERTY CB_PROJECT_${id}_TARGETS)
    get_property(p_on GLOBAL PROPERTY CB_PROJECT_${id}_ENABLED)
    foreach(d IN LISTS deps)
      string(MAKE_C_IDENTIFIER "${d}" did)
      get_property(d_on GLOBAL PROPERTY CB_PROJECT_${did}_ENABLED)
      if(p_on AND NOT d_on)
        message(WARNING "Code::Blocks: project ${p} depends on ${d}, which is not built "
                        "(CB_BUILD_${did}=OFF?) - linking ${p} will probably fail.")
      endif()
      get_property(dtgts GLOBAL PROPERTY CB_PROJECT_${did}_TARGETS)
      foreach(t IN LISTS tgts)
        foreach(dt IN LISTS dtgts)
          if(TARGET ${t} AND TARGET ${dt})
            add_dependencies(${t} ${dt})
          endif()
        endforeach()
      endforeach()
    endforeach()
  endforeach()
endfunction()
