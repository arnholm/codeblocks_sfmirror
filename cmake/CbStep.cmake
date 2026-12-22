# =============================================================================
# Code::Blocks CMake build - build step script
#
#   cmake -DCB_STEP=<ZIP|COPY|MKDIR|REMOVE> ... -P CbStep.cmake
#
# Replaces the zip.exe / cmd.exe / xcopy commands of the Code::Blocks project
# files and update.bat. Lists are passed separated by "|".
#
# ZIP   emulates "zip -u": every archive has a staging folder that collects all
#       entries ever added; the archive is rebuilt from it after each step, so
#       several steps can add to the same archive (like zip -u does).
#   CB_ARCHIVE  archive path            CB_BASE   working folder of the command
#   CB_FILES    files/patterns          CB_JUNK   zip -j (store names only)
#   CB_RECURSE  zip -r (folders)        CB_RENAME store a single file under this name
#   CB_STAGE_ROOT  root of the staging folders
# COPY  copy/xcopy:  CB_BASE, CB_FILES, CB_DEST [, CB_RENAME, CB_UNLESS_EXISTS,
#       CB_ONLY_IF_EXISTS, CB_RECURSE (xcopy /s), CB_EXCLUDE (patterns)]
# =============================================================================

cmake_minimum_required(VERSION 3.16)

function(_copy_file src dst)
  get_filename_component(dir "${dst}" DIRECTORY)
  file(MAKE_DIRECTORY "${dir}")
  if(CMAKE_VERSION VERSION_GREATER_EQUAL 3.21)
    file(COPY_FILE "${src}" "${dst}" ONLY_IF_DIFFERENT)
  else()
    configure_file("${src}" "${dst}" COPYONLY)
  endif()
endfunction()

# CB_EXCLUDE: regular expressions matched against "/<relative path>/"
# (no "$" in the expressions: a "$" in a custom command breaks Ninja files)
function(_excluded rel out)
  set(res FALSE)
  foreach(ex IN LISTS CB_EXCLUDE)
    if(rel MATCHES "${ex}")
      set(res TRUE)
    endif()
  endforeach()
  set(${out} ${res} PARENT_SCOPE)
endfunction()

string(REPLACE "|" ";" CB_FILES "${CB_FILES}")
string(REPLACE "|" ";" CB_EXCLUDE "${CB_EXCLUDE}")

# -----------------------------------------------------------------------------
if(CB_STEP STREQUAL "ZIP")
  get_filename_component(arch_name "${CB_ARCHIVE}" NAME)
  get_filename_component(arch_dir "${CB_ARCHIVE}" DIRECTORY)
  string(MD5 key "${CB_ARCHIVE}")
  set(stage "${CB_STAGE_ROOT}/${arch_name}-${key}")
  file(MAKE_DIRECTORY "${stage}" "${arch_dir}")

  set(added 0)
  foreach(pat IN LISTS CB_FILES)
    set(matches "")
    if(CB_RECURSE AND IS_DIRECTORY "${CB_BASE}/${pat}")
      file(GLOB_RECURSE matches LIST_DIRECTORIES false "${CB_BASE}/${pat}/*")
    else()
      file(GLOB matches LIST_DIRECTORIES false "${CB_BASE}/${pat}")
    endif()
    if(NOT matches)
      message(STATUS "zip: name not matched: ${pat}")
    endif()
    foreach(f IN LISTS matches)
      if(CB_JUNK)
        get_filename_component(entry "${f}" NAME)
      else()
        file(RELATIVE_PATH entry "${CB_BASE}" "${f}")
      endif()
      if(CB_RENAME)
        set(entry "${CB_RENAME}")
      endif()
      _copy_file("${f}" "${stage}/${entry}")
      math(EXPR added "${added} + 1")
    endforeach()
  endforeach()

  file(GLOB_RECURSE entries LIST_DIRECTORIES false RELATIVE "${stage}" "${stage}/*")
  if(entries)
    list(SORT entries)
    set(tmp "${CB_ARCHIVE}.tmp")
    execute_process(
      COMMAND "${CMAKE_COMMAND}" -E tar cf "${tmp}" --format=zip -- ${entries}
      WORKING_DIRECTORY "${stage}"
      RESULT_VARIABLE rc)
    if(NOT rc EQUAL 0)
      message(FATAL_ERROR "zip: creating ${CB_ARCHIVE} failed (${rc})")
    endif()
    file(RENAME "${tmp}" "${CB_ARCHIVE}")
  endif()

# -----------------------------------------------------------------------------
elseif(CB_STEP STREQUAL "COPY")
  if(CB_UNLESS_EXISTS)
    file(GLOB hit "${CB_UNLESS_EXISTS}")
    if(hit)
      return()
    endif()
  endif()
  if(CB_ONLY_IF_EXISTS)
    file(GLOB hit "${CB_ONLY_IF_EXISTS}")
    if(NOT hit)
      return()
    endif()
  endif()
  file(MAKE_DIRECTORY "${CB_DEST}")
  foreach(pat IN LISTS CB_FILES)
    if(CB_RECURSE)
      # xcopy /s: pattern applies in BASE and all sub folders, structure kept
      get_filename_component(name_pat "${pat}" NAME)
      get_filename_component(sub "${pat}" DIRECTORY)
      set(root "${CB_BASE}")
      if(sub)
        set(root "${CB_BASE}/${sub}")
      endif()
      file(GLOB_RECURSE matches LIST_DIRECTORIES false RELATIVE "${root}" "${root}/${name_pat}")
      foreach(rel IN LISTS matches)
        _excluded("/${rel}/" ex)
        if(NOT ex)
          _copy_file("${root}/${rel}" "${CB_DEST}/${rel}")
        endif()
      endforeach()
    else()
      file(GLOB matches LIST_DIRECTORIES false "${CB_BASE}/${pat}")
      foreach(f IN LISTS matches)
        get_filename_component(name "${f}" NAME)
        _excluded("/${name}/" ex)
        if(ex)
          continue()
        endif()
        if(CB_RENAME)
          set(name "${CB_RENAME}")
        endif()
        _copy_file("${f}" "${CB_DEST}/${name}")
      endforeach()
    endif()
  endforeach()

# -----------------------------------------------------------------------------
elseif(CB_STEP STREQUAL "MKDIR")
  file(MAKE_DIRECTORY "${CB_DEST}")

elseif(CB_STEP STREQUAL "REMOVE")
  file(GLOB hit "${CB_DEST}")
  if(hit)
    file(REMOVE ${hit})
  endif()

else()
  message(FATAL_ERROR "CbStep.cmake: unknown CB_STEP '${CB_STEP}'")
endif()
