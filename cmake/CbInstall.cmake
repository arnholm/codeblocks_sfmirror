# =============================================================================
# Code::Blocks CMake build - install = the "output" tree of update.bat (Windows)
# or of the update script (Unix, see cb_install_finalize_unix below)
#
#   cmake --install <build> --strip          (update.bat strips all binaries)
#
# Default prefix: <build>/output33, output33_64 or output33_arm.
# update.bat copies from the devel tree:
#   devel\*.exe, *.dll, *.a                      -> output\
#   devel\share\CodeBlocks\*.zip, lexers, images, images\settings, compilers,
#   templates, templates\wizard, scripts, scripts\tests, tips.txt,
#   plugins\*.dll, images\wxsmith, images\fortranproject, lib_finder,
#   SpellChecker                                  -> output\share\CodeBlocks
#   setup\codeblocks-en.chm, setup\index.ini      -> output\share\CodeBlocks\docs
#   exchndl\<arch>\bin\*.dll, *.yes               -> output\ (not stripped)
# =============================================================================

include_guard(GLOBAL)

function(cb_install_finalize)
  if(NOT WIN32)
    cb_install_finalize_unix()
    return()
  endif()
  # Binaries: installed as targets so that "--strip" applies to them
  get_property(all GLOBAL PROPERTY CB_ALL_TARGETS)
  foreach(t IN LISTS all)
    if(NOT TARGET ${t})
      continue()
    endif()
    get_target_property(type ${t} TYPE)
    if(NOT type MATCHES "EXECUTABLE|SHARED_LIBRARY|STATIC_LIBRARY")
      continue()
    endif()
    if(type STREQUAL "STATIC_LIBRARY")
      get_target_property(dir ${t} ARCHIVE_OUTPUT_DIRECTORY)
    else()
      get_target_property(dir ${t} RUNTIME_OUTPUT_DIRECTORY)
    endif()
    string(REGEX REPLACE "^\\$<1:(.*)>$" "\\1" dir "${dir}")
    # only what update.bat transfers: devel\ (root) and devel\share\CodeBlocks\plugins
    if(dir STREQUAL "${CB_DEVEL_DIR}")
      set(dest ".")
    elseif(dir STREQUAL "${CB_DEVEL_DIR}/share/CodeBlocks/plugins")
      set(dest "share/CodeBlocks/plugins")
    else()
      continue()     # e.g. autorevision (object folder)
    endif()
    # import libraries (lib<name>.a next to the DLL in devel\) go along, like
    # "xcopy devel\*.a"; plugin import libraries are not installed ("plugins\*.dll")
    get_target_property(implib_prefix ${t} IMPORT_PREFIX)
    if(type STREQUAL "SHARED_LIBRARY" AND NOT implib_prefix STREQUAL "lib")
      install(TARGETS ${t} RUNTIME DESTINATION "${dest}" LIBRARY DESTINATION "${dest}"
                           ARCHIVE DESTINATION "${dest}" COMPONENT cb_implib EXCLUDE_FROM_ALL)
    else()
      install(TARGETS ${t} RUNTIME DESTINATION "${dest}" LIBRARY DESTINATION "${dest}"
                           ARCHIVE DESTINATION "${dest}")
    endif()
  endforeach()

  set(r "${CB_DEVEL_DIR}/share/CodeBlocks")
  install(DIRECTORY "${r}/" DESTINATION share/CodeBlocks
    FILES_MATCHING PATTERN "*.zip" PATTERN "tips.txt"
    PATTERN "lexers" EXCLUDE PATTERN "images" EXCLUDE PATTERN "compilers" EXCLUDE
    PATTERN "templates" EXCLUDE PATTERN "scripts" EXCLUDE PATTERN "plugins" EXCLUDE
    PATTERN "lib_finder" EXCLUDE PATTERN "SpellChecker" EXCLUDE PATTERN "docs" EXCLUDE)
  install(DIRECTORY "${r}/lexers/"    DESTINATION share/CodeBlocks/lexers    FILES_MATCHING PATTERN "lexer_*")
  install(DIRECTORY "${r}/compilers/" DESTINATION share/CodeBlocks/compilers FILES_MATCHING PATTERN "*.xml")
  install(DIRECTORY "${r}/templates/" DESTINATION share/CodeBlocks/templates)
  install(DIRECTORY "${r}/scripts/"   DESTINATION share/CodeBlocks/scripts)
  # images (incl. settings, wxsmith, fortranproject): *.png / *.svg
  install(DIRECTORY "${r}/images/"    DESTINATION share/CodeBlocks/images
    FILES_MATCHING PATTERN "*.png" PATTERN "*.svg")
  install(DIRECTORY "${r}/lib_finder/" DESTINATION share/CodeBlocks/lib_finder
    OPTIONAL FILES_MATCHING PATTERN "*.xml")
  install(DIRECTORY "${r}/SpellChecker/" DESTINATION share/CodeBlocks/SpellChecker OPTIONAL)
  # help plugin: "xcopy /Y index.ini ..\..\..\output33*\share\CodeBlocks\docs"
  install(DIRECTORY "${r}/docs/" DESTINATION share/CodeBlocks/docs OPTIONAL)

  # help files
  foreach(f codeblocks-en.chm index.ini)
    if(EXISTS "${CB_SRC}/setup/${f}")
      install(FILES "${CB_SRC}/setup/${f}" DESTINATION share/CodeBlocks/docs)
    endif()
  endforeach()

  # crash handler (copied after stripping in update.bat -> never stripped)
  file(GLOB handler "${CB_SRC}/exchndl/${CB_EXCHNDL_ARCH}/bin/*.dll"
                    "${CB_SRC}/exchndl/${CB_EXCHNDL_ARCH}/bin/*.yes")
  if(handler)
    install(FILES ${handler} DESTINATION .)
  endif()
endfunction()

# =============================================================================
# Unix: output32 tree of src/update (default prefix <build>/output32)
#   devel32/cb_console_runner, codeblocks, cb_share_config, cbp2make,
#   codesnippets (if present), *.so, lib*.a        -> output32/  (stripped)
#   devel32/share/codeblocks/plugins/*.so          -> .../plugins (stripped)
#   devel32/share/codeblocks/*.zip                 -> output32/share/codeblocks
#   lexers, images/*.png, images/settings, compilers, templates (+wizard),
#   scripts/*.script, scripts/tests/*.script, tips.txt (from the sources),
#   images/wxsmith (*.png, *.svg), lib_finder/*.xml,
#   SpellChecker (*.xml, <size>/*.png, svg/*.svg)  (from the devel tree)
#   run.sh                                         -> output32/
# =============================================================================
function(cb_install_finalize_unix)
  set(exes cb_console_runner codeblocks cb_share_config cbp2make codesnippets)
  get_property(all GLOBAL PROPERTY CB_ALL_TARGETS)
  foreach(t IN LISTS all)
    if(NOT TARGET ${t})
      continue()
    endif()
    get_target_property(type ${t} TYPE)
    get_target_property(dir ${t} RUNTIME_OUTPUT_DIRECTORY)
    if(type STREQUAL "STATIC_LIBRARY")
      get_target_property(dir ${t} ARCHIVE_OUTPUT_DIRECTORY)
    elseif(type STREQUAL "SHARED_LIBRARY")
      get_target_property(dir ${t} LIBRARY_OUTPUT_DIRECTORY)
    endif()
    string(REGEX REPLACE "^\\$<1:(.*)>$" "\\1" dir "${dir}")
    if(type STREQUAL "EXECUTABLE")
      get_target_property(name ${t} OUTPUT_NAME)
      if(dir STREQUAL "${CB_DEVEL_DIR}" AND name IN_LIST exes)
        install(TARGETS ${t} RUNTIME DESTINATION .)
      endif()
    elseif(type STREQUAL "SHARED_LIBRARY")
      if(dir STREQUAL "${CB_DEVEL_DIR}")
        install(TARGETS ${t} LIBRARY DESTINATION .)
      elseif(dir STREQUAL "${CB_DEVEL_DIR}/share/codeblocks/plugins")
        install(TARGETS ${t} LIBRARY DESTINATION share/codeblocks/plugins)
      endif()
    elseif(type STREQUAL "STATIC_LIBRARY")
      if(dir STREQUAL "${CB_DEVEL_DIR}")
        install(TARGETS ${t} ARCHIVE DESTINATION .)
      endif()
    endif()
  endforeach()

  set(r "${CB_DEVEL_DIR}/share/codeblocks")
  set(o share/codeblocks)
  set(excl REGEX "/(\\.svn|Makefile|Makefile\\.am|Makefile\\.in)$" EXCLUDE)
  # "cp -f ${CB_DEVEL_RESDIR}/*.zip ${CB_OUTPUT_RESDIR}" (archives exist only after the build)
  install(CODE "file(GLOB _z \"${r}/*.zip\")
    file(INSTALL \${_z} DESTINATION \"\${CMAKE_INSTALL_PREFIX}/${o}\")")
  # from the sources, as the script does ("cp -f dir/*.ext dest": no sub folders)
  foreach(spec "sdk/resources/lexers/lexer_*|lexers"
               "src/resources/images/*.png|images"
               "src/resources/images/settings/*.png|images/settings"
               "plugins/compilergcc/resources/compilers/*.xml|compilers"
               "scripts/*.script|scripts"
               "scripts/tests/*.script|scripts/tests"
               "tips.txt|.")
    string(REPLACE "|" ";" spec "${spec}")
    list(GET spec 0 pat)
    list(GET spec 1 dest)
    file(GLOB files LIST_DIRECTORIES false "${CB_SRC}/${pat}")
    install(FILES ${files} DESTINATION ${o}/${dest})
  endforeach()
  install(DIRECTORY "${CB_SRC}/plugins/scriptedwizard/resources/" DESTINATION ${o}/templates/wizard ${excl})
  install(DIRECTORY "${CB_SRC}/templates/common/" DESTINATION ${o}/templates ${excl})
  install(DIRECTORY "${CB_SRC}/templates/unix/"   DESTINATION ${o}/templates ${excl})
  # from the devel tree
  install(DIRECTORY "${r}/images/settings/" DESTINATION ${o}/images/settings
    FILES_MATCHING PATTERN "*.png")
  install(DIRECTORY "${r}/images/wxsmith/" DESTINATION ${o}/images/wxsmith OPTIONAL
    FILES_MATCHING PATTERN "*.png" PATTERN "*.svg")
  install(DIRECTORY "${r}/lib_finder/" DESTINATION ${o}/lib_finder OPTIONAL
    FILES_MATCHING PATTERN "*.xml")
  install(DIRECTORY "${r}/SpellChecker/" DESTINATION ${o}/SpellChecker OPTIONAL
    FILES_MATCHING PATTERN "*.xml" PATTERN "*.png" PATTERN "*.svg")
  install(PROGRAMS "${CB_RUN_SH}" DESTINATION .)
endfunction()
