# Build every submodule found in third_party/ for the current architecture
# and install it into ${BANITSA_STAGE_PREFIX}.
#
# Each third_party/<name> becomes an ExternalProject target "tp-<name>",
# configured with the same toolchain file as the top-level project, built in
# ${CMAKE_BINARY_DIR}/third_party/<name> (so every architecture has its own
# build tree) and installed into the staging area.
#
# Per-project customisation goes in cmake/third_party/<name>.cmake, which is
# included (at directory scope) before the default ExternalProject is created.
# It may set:
#   BANITSA_TP_<name>_CMAKE_ARGS  extra -D... arguments for the project
#   BANITSA_TP_<name>_DEPENDS     other third_party names to build first
#   BANITSA_TP_<name>_SKIP        ON to leave the project out
# or define the target "tp-<name>" itself (e.g. for a non-CMake project); in
# that case it should call banitsa_register_third_party(<name> <done-file>)
# so the images are rebuilt when it changes.

include(ExternalProject)

set(BANITSA_THIRD_PARTY_DIR "${PROJECT_SOURCE_DIR}/third_party")
set(BANITSA_THIRD_PARTY_CMAKE_DIR "${PROJECT_SOURCE_DIR}/cmake/third_party")

add_custom_target(third_party)
set_property(GLOBAL PROPERTY BANITSA_THIRD_PARTY_NAMES "")
set_property(GLOBAL PROPERTY BANITSA_THIRD_PARTY_SKIPPED "")

# Hook a third_party target into the "third_party" aggregate target and record
# a file that changes whenever it is (re)installed (used by Images.cmake).
function(banitsa_register_third_party name stamp)
    add_dependencies(third_party tp-${name})
    set_property(GLOBAL APPEND PROPERTY BANITSA_THIRD_PARTY_NAMES "${name}")
    set_property(GLOBAL PROPERTY BANITSA_THIRD_PARTY_STAMP_${name} "${stamp}")
endfunction()

function(banitsa_add_cmake_third_party name)
    set(deps "")
    foreach(dep IN LISTS BANITSA_TP_${name}_DEPENDS)
        list(APPEND deps tp-${dep})
    endforeach()

    ExternalProject_Add(tp-${name}
        SOURCE_DIR   "${BANITSA_THIRD_PARTY_DIR}/${name}"
        BINARY_DIR   "${CMAKE_BINARY_DIR}/third_party/${name}"
        PREFIX       "${CMAKE_BINARY_DIR}/third_party/${name}-prefix"
        INSTALL_DIR  "${BANITSA_STAGE_PREFIX}"
        DEPENDS      ${deps}
        CMAKE_ARGS
            "-DCMAKE_TOOLCHAIN_FILE=${CMAKE_TOOLCHAIN_FILE}"
            "-DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE}"
            "-DCMAKE_INSTALL_PREFIX=<INSTALL_DIR>"
            "-DBANITSA_STAGE_DIR=${BANITSA_STAGE_DIR}"
            ${BANITSA_TP_${name}_CMAKE_ARGS}
        # Submodule sources change outside of CMake's knowledge: always run
        # the (incremental) build so edits are picked up.
        BUILD_ALWAYS ON
        USES_TERMINAL_CONFIGURE ON
        USES_TERMINAL_BUILD     ON
        USES_TERMINAL_INSTALL   ON
    )

    ExternalProject_Get_Property(tp-${name} STAMP_DIR)
    banitsa_register_third_party(${name} "${STAMP_DIR}/tp-${name}-done")
endfunction()

file(GLOB _tp_entries LIST_DIRECTORIES true RELATIVE "${BANITSA_THIRD_PARTY_DIR}"
     "${BANITSA_THIRD_PARTY_DIR}/*")
list(SORT _tp_entries)

foreach(name IN LISTS _tp_entries)
    set(src "${BANITSA_THIRD_PARTY_DIR}/${name}")
    if(NOT IS_DIRECTORY "${src}" OR name MATCHES "^\\.")
        continue()
    endif()

    if(EXISTS "${BANITSA_THIRD_PARTY_CMAKE_DIR}/${name}.cmake")
        include("${BANITSA_THIRD_PARTY_CMAKE_DIR}/${name}.cmake")
    endif()

    if(BANITSA_TP_${name}_SKIP)
        message(STATUS "banitsa: third_party/${name} skipped")
        set_property(GLOBAL APPEND PROPERTY BANITSA_THIRD_PARTY_SKIPPED "${name}")
        continue()
    endif()

    if(TARGET tp-${name})
        message(STATUS "banitsa: third_party/${name} (custom)")
        continue()
    endif()

    file(GLOB _contents "${src}/*")
    if(NOT _contents)
        message(FATAL_ERROR
            "third_party/${name} is empty: run\n"
            "  git submodule update --init --recursive")
    endif()
    if(NOT EXISTS "${src}/CMakeLists.txt")
        message(FATAL_ERROR
            "third_party/${name} is not a CMake project: describe how to "
            "build it in cmake/third_party/${name}.cmake (see README.md)")
    endif()

    message(STATUS "banitsa: third_party/${name}")
    banitsa_add_cmake_third_party(${name})
endforeach()
