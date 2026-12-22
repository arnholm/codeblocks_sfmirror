# =============================================================================
# Code::Blocks CMake build (Unix) - src/update and plugins/contrib/*/update
#
# "./update32" (= "./update 32") is run by hand after a Code::Blocks build of
# CodeBlocks_wx32-unix.workspace; the contrib projects call their own
# "./update32" as post-build step. The scripts
#   1. create the resource folders in devel32/share/codeblocks,
#   2. pack the resource zip files and copy lexers, images, compiler
#      definitions, templates and scripts into the devel tree,
#   3. write devel32/run.sh, and
#   4. copy everything to output32, strip it and write output32/run.sh.
# Steps 1-3 become the custom target "cb_update" (part of ALL, runs last).
# Step 4 is the install step (CbInstall.cmake).
# =============================================================================

include_guard(GLOBAL)

set(_res "${CB_DEVEL_DIR}/share/codeblocks")

add_custom_target(cb_update ALL COMMENT "update: resources of the devel tree")
set(CB_STEP_STAGE POST)

# -- create output directory tree ----------------------------------------------
foreach(d compilers lexers images/settings plugins templates templates/wizard scripts/tests)
  cb_step_mkdir(cb_update "${_res}/${d}")
endforeach()

# -- compressing core UI resources ("zip -jqu9") --------------------------------
cb_step_zip(cb_update ARCHIVE "${_res}/resources.zip" BASE "${CB_SRC}" JUNK
  FILES src/resources/*.xrc)
cb_step_zip(cb_update ARCHIVE "${_res}/manager_resources.zip" BASE "${CB_SRC}" JUNK
  FILES sdk/resources/*.xrc sdk/resources/images/*.png)
cb_step_zip(cb_update ARCHIVE "${_res}/start_here.zip" BASE "${CB_SRC}" JUNK
  FILES src/resources/start_here/*)

# -- compressing plugins UI resources --------------------------------------------
# (names exactly as in the script; on Linux they match the plugin file names,
#  e.g. libAstyle.so -> Astyle.zip, liboccurrenceshighlighting.so)
foreach(spec
    "Astyle|plugins/astyle/resources/manifest.xml|plugins/astyle/resources/*.xrc"
    "autosave|plugins/autosave/manifest.xml|plugins/autosave/*.xrc"
    "classwizard|plugins/classwizard/resources/manifest.xml|plugins/classwizard/resources/*.xrc"
    "codecompletion|plugins/codecompletion/resources/manifest.xml|plugins/codecompletion/resources/*.xrc"
    "compiler|plugins/compilergcc/resources/manifest.xml|plugins/compilergcc/resources/*.xrc"
    "debugger|plugins/debuggergdb/resources/manifest.xml|plugins/debuggergdb/resources/*.xrc"
    "defaultmimehandler|plugins/defaultmimehandler/resources/manifest.xml|plugins/defaultmimehandler/resources/*.xrc"
    "occurrenceshighlighting|plugins/occurrenceshighlighting/resources/*.xrc|plugins/occurrenceshighlighting/resources/manifest.xml"
    "openfileslist|plugins/openfileslist/manifest.xml"
    "projectsimporter|plugins/projectsimporter/resources/*.xrc|plugins/projectsimporter/resources/manifest.xml"
    "scriptedwizard|plugins/scriptedwizard/resources/manifest.xml"
    "todo|plugins/todo/resources/manifest.xml|plugins/todo/resources/*.xrc"
    "abbreviations|plugins/abbreviations/resources/manifest.xml|plugins/abbreviations/resources/*.xrc")
  string(REPLACE "|" ";" spec "${spec}")
  list(POP_FRONT spec zipname)
  cb_step_zip(cb_update ARCHIVE "${_res}/${zipname}.zip" BASE "${CB_SRC}" JUNK FILES ${spec})
endforeach()

# -- packing core UI bitmaps ("cd src/resources; zip -0 -qu ...") ------------------
set(_sizes 16x16 20x20 24x24 28x28 32x32 40x40 48x48 56x56 64x64)
set(_files images/*.png)
foreach(s IN LISTS _sizes)
  list(APPEND _files images/${s}/*.png)
endforeach()
list(APPEND _files images/svg/*.svg)
foreach(s IN LISTS _sizes)
  list(APPEND _files images/tree/${s}/*.png)
endforeach()
list(APPEND _files images/tree/svg/*.svg)
foreach(s IN LISTS _sizes)
  list(APPEND _files images/infopane/${s}/*.png)
endforeach()
list(APPEND _files images/infopane/svg/*.svg)
cb_step_zip(cb_update ARCHIVE "${_res}/resources.zip" BASE "${CB_SRC}/src/resources" FILES ${_files})

set(_files images/*.png images/8x8/*.png images/10x10/*.png images/12x12/*.png)
foreach(s IN LISTS _sizes)
  list(APPEND _files images/${s}/*.png)
endforeach()
list(APPEND _files images/svg/*.svg)
cb_step_zip(cb_update ARCHIVE "${_res}/manager_resources.zip" BASE "${CB_SRC}/sdk/resources" FILES ${_files})

# -- packing plugins UI bitmaps ------------------------------------------------------
set(_files "")
foreach(s IN LISTS _sizes)
  list(APPEND _files images/${s}/*.png)
endforeach()
list(APPEND _files images/svg/*.svg)
cb_step_zip(cb_update ARCHIVE "${_res}/compiler.zip"       BASE "${CB_SRC}/plugins/compilergcc/resources"    FILES ${_files})
cb_step_zip(cb_update ARCHIVE "${_res}/codecompletion.zip" BASE "${CB_SRC}/plugins/codecompletion/resources" FILES ${_files})
cb_step_zip(cb_update ARCHIVE "${_res}/abbreviations.zip"  BASE "${CB_SRC}/plugins/abbreviations/resources"  FILES ${_files})

# -- copying files ("cp -f" and "rsync -au --exclude-from=excludes.txt") -------------
# excludes.txt: .svn, Makefile, Makefile.am, Makefile.in (rsync matches names)
# one regular expression per name, separated by "|" (the list separator of CbStep)
set(_excl "/\\.svn/|/Makefile/|/Makefile\\.am/|/Makefile\\.in/")
function(_cb_update_copy base files dest)
  cmake_parse_arguments(A "RSYNC" "" "" ${ARGN})
  set(args -DCB_STEP=COPY "-DCB_BASE=${base}" "-DCB_FILES=${files}" "-DCB_DEST=${dest}")
  if(A_RSYNC)
    list(APPEND args -DCB_RECURSE=ON "-DCB_EXCLUDE=${_excl}")
  endif()
  _cb_add_step(cb_update ${args})
endfunction()
_cb_update_copy("${CB_SRC}/sdk/resources/lexers"                  "lexer_*"  "${_res}/lexers")
_cb_update_copy("${CB_SRC}/src/resources/images"                  "*.png"    "${_res}/images")
_cb_update_copy("${CB_SRC}/src/resources/images/settings"         "*.png"    "${_res}/images/settings")
_cb_update_copy("${CB_SRC}/plugins/compilergcc/resources/compilers" "*.xml"  "${_res}/compilers")
_cb_update_copy("${CB_SRC}/plugins/scriptedwizard/resources"      "*"        "${_res}/templates/wizard" RSYNC)
_cb_update_copy("${CB_SRC}/templates/common"                      "*"        "${_res}/templates" RSYNC)
_cb_update_copy("${CB_SRC}/templates/unix"                        "*"        "${_res}/templates" RSYNC)
_cb_update_copy("${CB_SRC}/scripts"                               "*.script" "${_res}/scripts")
_cb_update_copy("${CB_SRC}/scripts/tests"                         "*.script" "${_res}/scripts/tests")
_cb_update_copy("${CB_SRC}"                                       "tips.txt" "${_res}")

# -- launch script devel32/run.sh (written exactly like the update script) ------------
set(CB_RUN_SH "${CMAKE_BINARY_DIR}/cb_run/run.sh")
file(WRITE "${CB_RUN_SH}"
"#!/bin/sh
APP_DIR=`dirname \"$0\"`
APP_DIR=`( cd \"$APP_DIR\" && pwd )`
export LD_LIBRARY_PATH=$APP_DIR:$LD_LIBRARY_PATH
$APP_DIR/codeblocks $@
")
file(MAKE_DIRECTORY "${CB_DEVEL_DIR}")
file(COPY "${CB_RUN_SH}" DESTINATION "${CB_DEVEL_DIR}"
  FILE_PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE GROUP_READ GROUP_EXECUTE
                   WORLD_READ WORLD_EXECUTE)

# =============================================================================
# plugins/contrib/<plugin>/update (called by the projects as "./update32")
# cb_contrib_update(<target> <plugin folder relative to src>)
# =============================================================================
function(cb_contrib_update tgt dir)
  get_filename_component(name "${dir}" NAME)
  string(TOLOWER "${name}" name)
  set(p "${CB_SRC}/${dir}")
  set(CB_STEP_STAGE POST)
  set(sizes 16x16 20x20 24x24 28x28 32x32 40x40 48x48 56x56 64x64)
  if(name STREQUAL "wxsmith")
    cb_step_mkdir(${tgt} "${_res}/images/wxsmith")
    cb_step_zip(${tgt} ARCHIVE "${_res}/wxsmith.zip" BASE "${p}" FILES manifest.xml)
    cb_step_copy(${tgt} BASE "${p}/wxwidgets/icons" FILES *.png *.svg DEST "${_res}/images/wxsmith")
  elseif(name STREQUAL "doxyblocks" OR name STREQUAL "incrementalsearch")
    cb_step_mkdir(${tgt} "${_res}/images/settings")
    cb_step_copy(${tgt} BASE "${p}" FILES *.png DEST "${_res}/images/settings")
  elseif(name STREQUAL "toolsplus")
    cb_step_mkdir(${tgt} "${_res}/images/settings")
    cb_step_copy(${tgt} BASE "${p}/Resources" FILES *.png DEST "${_res}/images/settings")
  elseif(name STREQUAL "valgrind")
    cb_step_mkdir(${tgt} "${_res}/images/settings")
    cb_step_copy(${tgt} BASE "${p}/resources/images" FILES *.png DEST "${_res}/images/settings")
  elseif(name STREQUAL "lib_finder")
    # "mv -f .../plugins/lib_finder.so .../plugins/liblib_finder.so": the plugin
    # is written under its final name right away
    _cb_project_plugin(${tgt} plugin)
    if(plugin)
      set_target_properties(${plugin} PROPERTIES OUTPUT_NAME "liblib_finder")
    endif()
    cb_step_mkdir(${tgt} "${_res}/lib_finder")
    cb_step_copy(${tgt} BASE "${p}/lib_finder" FILES *.xml DEST "${_res}/lib_finder")
    cb_step_zip(${tgt} ARCHIVE "${_res}/lib_finder.zip" BASE "${p}" JUNK FILES manifest.xml)
  elseif(name STREQUAL "spellchecker")
    cb_step_mkdir(${tgt} "${_res}/SpellChecker")
    cb_step_copy(${tgt} BASE "${p}" FILES *.png DEST "${_res}/images/settings")
    cb_step_copy(${tgt} BASE "${p}" FILES OnlineSpellChecking.xml DEST "${_res}/SpellChecker")
    foreach(s IN LISTS sizes)
      cb_step_copy(${tgt} BASE "${p}/rc/${s}" FILES *.png DEST "${_res}/SpellChecker/${s}")
    endforeach()
    cb_step_copy(${tgt} BASE "${p}/rc/svg" FILES *.svg DEST "${_res}/SpellChecker/svg")
  elseif(name STREQUAL "threadsearch")
    cb_step_mkdir(${tgt} "${_res}/images/settings")
    cb_step_copy(${tgt} BASE "${p}/resources" FILES *.png DEST "${_res}/images/settings")
    cb_step_zip(${tgt} ARCHIVE "${_res}/ThreadSearch.zip" BASE "${p}" JUNK FILES manifest.xml)
    set(files "")
    foreach(s IN LISTS sizes)
      list(APPEND files images/${s}/*.png)
    endforeach()
    list(APPEND files images/svg/*.svg)
    cb_step_zip(${tgt} ARCHIVE "${_res}/ThreadSearch.zip" BASE "${p}/resources" FILES ${files})
  else()
    message(WARNING "cb_contrib_update: no translation of ${dir}/update")
  endif()
endfunction()

# the plugin (shared library) of the project that <tgt> belongs to
function(_cb_project_plugin tgt out)
  set(res "")
  get_target_property(type ${tgt} TYPE)
  if(type STREQUAL "SHARED_LIBRARY")
    set(res ${tgt})
  else()
    get_target_property(proj ${tgt} CB_PROJECT)
    if(NOT proj)
      string(REGEX REPLACE "_project_post$" "" proj "${tgt}")
    endif()
    string(MAKE_C_IDENTIFIER "${proj}" id)
    get_property(tgts GLOBAL PROPERTY CB_PROJECT_${id}_TARGETS)
    foreach(t IN LISTS tgts)
      get_target_property(tt ${t} TYPE)
      if(tt STREQUAL "SHARED_LIBRARY")
        set(res ${t})
      endif()
    endforeach()
  endif()
  set(${out} ${res} PARENT_SCOPE)
endfunction()
