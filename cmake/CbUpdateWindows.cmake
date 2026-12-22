# =============================================================================
# Code::Blocks CMake build (Windows) - src/update.bat and plugins/contrib/*/update.bat
#
# update.bat is run by hand after a Code::Blocks batch build ("Do not forget to
# run update33_64.bat"). It
#   1. creates the resource folders in devel33*\share\CodeBlocks,
#   2. (re)packs the resource zip files and copies lexers, images, compiler
#      definitions, wizard templates and scripts into the devel tree, and
#   3. copies everything to the output33* tree and strips it.
# Steps 1 and 2 become the custom target "cb_update", which is part of ALL and
# runs after all other targets. Step 3 is the install step (CbInstall.cmake).
# =============================================================================

include_guard(GLOBAL)

set(_res "${CB_DEVEL_DIR}/share/CodeBlocks")

add_custom_target(cb_update ALL COMMENT "update.bat: resources of the devel tree")
set(CB_STEP_STAGE POST)

# -- create output directory tree --------------------------------------------
foreach(d compilers lexers images images/settings plugins templates templates/wizard
          scripts scripts/tests)
  cb_step_mkdir(cb_update "${_res}/${d}")
endforeach()

# -- compressing core UI resources ---------------------------------------------
cb_step_zip(cb_update ARCHIVE "${_res}/manager_resources.zip" BASE "${CB_SRC}" JUNK
  FILES sdk/resources/*.xrc sdk/resources/images/*.png)
cb_step_zip(cb_update ARCHIVE "${_res}/resources.zip" BASE "${CB_SRC}" JUNK
  FILES src/resources/*.xrc)
cb_step_zip(cb_update ARCHIVE "${_res}/start_here.zip" BASE "${CB_SRC}" JUNK
  FILES src/resources/start_here/*)

# -- compressing plugins UI resources ------------------------------------------
# update.bat writes "Astyle.zip" and "occurrenceshighlighting.zip", the project
# files "astyle.zip" and "OccurrencesHighlighting.zip". Windows does not care;
# the names of the project files (= plugin DLL names) are used here so that the
# same archive is meant on case-sensitive build hosts as well.
foreach(spec
    "astyle|plugins/astyle/resources/manifest.xml|plugins/astyle/resources/*.xrc"
    "autosave|plugins/autosave/manifest.xml|plugins/autosave/*.xrc"
    "classwizard|plugins/classwizard/resources/manifest.xml|plugins/classwizard/resources/*.xrc"
    "codecompletion|plugins/codecompletion/resources/manifest.xml|plugins/codecompletion/resources/*.xrc"
    "compiler|plugins/compilergcc/resources/manifest.xml|plugins/compilergcc/resources/*.xrc"
    "debugger|plugins/debuggergdb/resources/manifest.xml|plugins/debuggergdb/resources/*.xrc"
    "defaultmimehandler|plugins/defaultmimehandler/resources/manifest.xml|plugins/defaultmimehandler/resources/*.xrc"
    "OccurrencesHighlighting|plugins/occurrenceshighlighting/resources/*.xrc|plugins/occurrenceshighlighting/resources/manifest.xml"
    "openfileslist|plugins/openfileslist/manifest.xml"
    "projectsimporter|plugins/projectsimporter/resources/*.xrc|plugins/projectsimporter/resources/manifest.xml"
    "scriptedwizard|plugins/scriptedwizard/resources/manifest.xml"
    "todo|plugins/todo/resources/manifest.xml|plugins/todo/resources/*.xrc"
    "abbreviations|plugins/abbreviations/resources/manifest.xml|plugins/abbreviations/resources/*.xrc"
    "xpmanifest|plugins/xpmanifest/manifest.xml")
  string(REPLACE "|" ";" spec "${spec}")
  list(POP_FRONT spec zipname)
  cb_step_zip(cb_update ARCHIVE "${_res}/${zipname}.zip" BASE "${CB_SRC}" JUNK FILES ${spec})
endforeach()

# -- packing core UI bitmaps (paths are kept, "cd src\resources & zip -0 ...") --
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

# -- packing plugins UI bitmaps --------------------------------------------------
set(_files "")
foreach(s IN LISTS _sizes)
  list(APPEND _files images/${s}/*.png)
endforeach()
list(APPEND _files images/svg/*.svg)
cb_step_zip(cb_update ARCHIVE "${_res}/compiler.zip"       BASE "${CB_SRC}/plugins/compilergcc/resources"    FILES ${_files})
cb_step_zip(cb_update ARCHIVE "${_res}/codecompletion.zip" BASE "${CB_SRC}/plugins/codecompletion/resources" FILES ${_files})
cb_step_zip(cb_update ARCHIVE "${_res}/abbreviations.zip"  BASE "${CB_SRC}/plugins/abbreviations/resources"  FILES ${_files})

# -- copying default files ("xcopy /D /y ... /EXCLUDE:excludes.txt") -------------
# excludes.txt contains "\.svn\", "Makefile", "Makefile.am", "Makefile.in";
# xcopy excludes every file whose path contains one of these strings.
set(_excl "/\\.svn/|Makefile")
function(_cb_update_copy base files dest)
  cmake_parse_arguments(A "RECURSE;EXCL" "" "" ${ARGN})
  set(args -DCB_STEP=COPY "-DCB_BASE=${base}" "-DCB_FILES=${files}" "-DCB_DEST=${dest}")
  if(A_RECURSE)
    list(APPEND args -DCB_RECURSE=ON)
  endif()
  if(A_EXCL)
    list(APPEND args "-DCB_EXCLUDE=${_excl}")
  endif()
  _cb_add_step(cb_update ${args})
endfunction()
_cb_update_copy("${CB_SRC}/sdk/resources/lexers"              "lexer_*"  "${_res}/lexers")
_cb_update_copy("${CB_SRC}/src/resources/images"              "*.png"    "${_res}/images")
_cb_update_copy("${CB_SRC}/src/resources/images/settings"     "*.png"    "${_res}/images/settings")
_cb_update_copy("${CB_SRC}/plugins/compilergcc/resources/compilers" "*.xml" "${_res}/compilers")
_cb_update_copy("${CB_SRC}/plugins/scriptedwizard/resources"  "*"        "${_res}/templates/wizard" RECURSE EXCL)
_cb_update_copy("${CB_SRC}/templates/common"                  "*"        "${_res}/templates" EXCL)
_cb_update_copy("${CB_SRC}/templates/win32"                   "*"        "${_res}/templates" EXCL)
_cb_update_copy("${CB_SRC}/scripts"                           "*"        "${_res}/scripts" EXCL)
_cb_update_copy("${CB_SRC}/scripts/tests"                     "*"        "${_res}/scripts/tests" EXCL)
_cb_update_copy("${CB_SRC}"                                   "tips.txt" "${_res}")

# -- crash handler files into the devel folder ("xcopy /y %CB_HANDLER_DIR%") ------
_cb_update_copy("${CB_SRC}/exchndl/${CB_EXCHNDL_ARCH}/bin" "*.dll|*.yes" "${CB_DEVEL_DIR}")

# =============================================================================
# plugins/contrib/<plugin>/update.bat (called by the cbp as "update33*.bat")
# cb_contrib_update(<target> <plugin folder relative to src>)
# =============================================================================
function(cb_contrib_update tgt dir)
  get_filename_component(name "${dir}" NAME)
  string(TOLOWER "${name}" name)
  set(p "${CB_SRC}/${dir}")
  set(CB_STEP_STAGE POST)
  if(name STREQUAL "wxsmith")
    cb_step_mkdir(${tgt} "${_res}/images/wxsmith")
    cb_step_zip(${tgt} ARCHIVE "${_res}/wxsmith.zip" BASE "${p}" FILES manifest.xml)
    cb_step_copy(${tgt} BASE "${p}/wxwidgets/icons" FILES *.png *.svg DEST "${_res}/images/wxsmith")
  elseif(name STREQUAL "doxyblocks" OR name STREQUAL "incrementalsearch")
    cb_step_copy(${tgt} BASE "${p}" FILES *.png DEST "${_res}/images/settings")
  elseif(name STREQUAL "toolsplus")
    cb_step_copy(${tgt} BASE "${p}/Resources" FILES *.png DEST "${_res}/images/settings")
  elseif(name STREQUAL "lib_finder")
    cb_step_copy(${tgt} BASE "${p}/lib_finder" FILES *.xml DEST "${_res}/lib_finder")
    cb_step_zip(${tgt} ARCHIVE "${_res}/lib_finder.zip" BASE "${p}" JUNK FILES manifest.xml)
  elseif(name STREQUAL "spellchecker")
    cb_step_zip(${tgt} ARCHIVE "${_res}/SpellChecker.zip" BASE "${p}" JUNK
      FILES manifest.xml SpellCheckSettingsPanel.xrc)
    cb_step_copy(${tgt} BASE "${p}" FILES OnlineSpellChecking.xml DEST "${_res}/SpellChecker")
    cb_step_copy(${tgt} BASE "${p}/dictionaries" FILES *.aff *.dic th_*.dat th_*.idx
      DEST "${_res}/SpellChecker")
    cb_step_copy(${tgt} BASE "${p}" FILES *.png DEST "${_res}/images/settings")
    foreach(s 16x16 20x20 24x24 28x28 32x32 40x40 48x48 56x56 64x64)
      cb_step_copy(${tgt} BASE "${p}/rc/${s}" FILES *.png DEST "${_res}/SpellChecker/${s}")
    endforeach()
    cb_step_copy(${tgt} BASE "${p}/rc/svg" FILES *.svg DEST "${_res}/SpellChecker/svg")
  elseif(name STREQUAL "threadsearch")
    cb_step_copy(${tgt} BASE "${p}/resources" FILES *.png DEST "${_res}/images/settings")
    cb_step_zip(${tgt} ARCHIVE "${_res}/ThreadSearch.zip" BASE "${p}" JUNK FILES manifest.xml)
    set(files "")
    foreach(s 16x16 20x20 24x24 28x28 32x32 40x40 48x48 56x56 64x64)
      list(APPEND files images/${s}/*.png)
    endforeach()
    list(APPEND files images/svg/*.svg)
    cb_step_zip(${tgt} ARCHIVE "${_res}/ThreadSearch.zip" BASE "${p}/resources" FILES ${files})
  else()
    message(WARNING "cb_contrib_update: no translation of ${dir}/update.bat")
  endif()
endfunction()

