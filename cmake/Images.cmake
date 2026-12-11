# Turn buildfiles into images.
#
#   buildfiles/{common,<QNX_PROCESSOR>}/<name>.ifs.build     -> mkifs       -> images/<name>.ifs
#   buildfiles/{common,<QNX_PROCESSOR>}/<name>.qnx6fs.build  -> mkqnx6fsimg -> images/<name>.qnx6fs
#
# Any other *.build file is an error. An arch-specific buildfile replaces a
# common one with the same file name.
# Each image gets a target "image-<name>"; the "images" target (part of ALL)
# builds the ones selected by BANITSA_IMAGES (all of them when empty).
#
# Both tools run with MKIFS_PATH, PROCESSOR and PROCESSOR_BASE set. MKIFS_PATH
# is: BANITSA_MKIFS_PATH, then the stage, then $QNX_TARGET. mkqnx6fsimg only
# honours it if the buildfile contains [search=${MKIFS_PATH}].

set(BANITSA_IMAGES "" CACHE STRING
    "Semicolon-separated image names to build (buildfile name without .ifs.build/.qnx6fs.build); empty = all")
set(BANITSA_MKIFS_PATH "" CACHE STRING
    "Extra host directories searched first by mkifs/mkqnx6fsimg (;-separated)")
set(BANITSA_MKIFS_FLAGS "" CACHE STRING "Extra flags passed to mkifs")
set(BANITSA_MKQNX6FS_FLAGS "" CACHE STRING "Extra flags passed to mkqnx6fsimg")

find_program(MKIFS_EXECUTABLE mkifs HINTS "${QNX_HOST}/usr/bin" REQUIRED NO_CMAKE_FIND_ROOT_PATH)
find_program(MKQNX6FSIMG_EXECUTABLE mkqnx6fsimg HINTS "${QNX_HOST}/usr/bin" NO_CMAKE_FIND_ROOT_PATH)

# Standard mkifs search directories below a $QNX_TARGET-like root.
function(_banitsa_std_search_dirs root out)
    set(p "${root}/${QNX_PROCESSOR}")
    set(${out}
        "${p}/sbin" "${p}/usr/sbin"
        "${p}/boot/sys" "${root}/${QNX_PROCESSOR_BASE}/boot/sys"
        "${p}/bin" "${p}/usr/bin"
        "${p}/lib" "${p}/lib/dll" "${p}/usr/lib"
        PARENT_SCOPE)
endfunction()

_banitsa_std_search_dirs("${BANITSA_STAGE_DIR}" _stage_dirs)
_banitsa_std_search_dirs("${QNX_TARGET}" _target_dirs)
set(_search ${BANITSA_MKIFS_PATH} ${_stage_dirs} ${_target_dirs})
list(JOIN _search ":" BANITSA_MKIFS_SEARCH_PATH)

set(_image_env
    "MKIFS_PATH=${BANITSA_MKIFS_SEARCH_PATH}"
    "PROCESSOR=${QNX_PROCESSOR}"
    "PROCESSOR_BASE=${QNX_PROCESSOR_BASE}"
    "QNX_TARGET=${QNX_TARGET}"
    "QNX_HOST=${QNX_HOST}")

# Collect buildfiles: common first, so arch-specific ones override them.
# Every *.build file must be <name>.ifs.build or <name>.qnx6fs.build, and
# <name> must be unique: a name clash is an error, never a silent override,
# except for the documented case of an arch-specific buildfile replacing a
# common one of the same kind.
set(_buildfiles_root "${PROJECT_SOURCE_DIR}/buildfiles")
set(_names "")
foreach(dir IN ITEMS common ${QNX_PROCESSOR})
    file(GLOB _found CONFIGURE_DEPENDS "${_buildfiles_root}/${dir}/*.build")
    list(SORT _found)
    set(_names_in_dir "")
    foreach(bf IN LISTS _found)
        get_filename_component(fname "${bf}" NAME)
        file(RELATIVE_PATH bf_rel "${PROJECT_SOURCE_DIR}" "${bf}")
        if(NOT fname MATCHES "^(.+)\\.(ifs|qnx6fs)\\.build$")
            message(FATAL_ERROR "${bf_rel}: buildfiles must be named "
                "<name>.ifs.build (mkifs) or <name>.qnx6fs.build (mkqnx6fsimg)")
        endif()
        set(name "${CMAKE_MATCH_1}")
        set(kind "${CMAKE_MATCH_2}")
        if(NOT name MATCHES "^[A-Za-z0-9_-]+$")
            message(FATAL_ERROR "${bf_rel}: image name '${name}' may only "
                "contain letters, digits, '_' and '-'")
        endif()

        if(name IN_LIST _names_in_dir)
            file(RELATIVE_PATH other "${PROJECT_SOURCE_DIR}" "${_bf_${name}}")
            message(FATAL_ERROR "${bf_rel} and ${other} both define image "
                "'${name}': rename one of them")
        endif()
        if(name IN_LIST _names AND NOT kind STREQUAL _kind_${name})
            file(RELATIVE_PATH other "${PROJECT_SOURCE_DIR}" "${_bf_${name}}")
            message(FATAL_ERROR "${bf_rel} would replace ${other}, but they "
                "make different kinds of image: rename one of them")
        endif()

        list(APPEND _names_in_dir "${name}")
        list(APPEND _names "${name}")
        set(_bf_${name} "${bf}")
        set(_kind_${name} "${kind}")
    endforeach()
endforeach()
list(REMOVE_DUPLICATES _names)

if(BANITSA_IMAGES)
    foreach(name IN LISTS BANITSA_IMAGES)
        if(NOT name IN_LIST _names)
            message(FATAL_ERROR "BANITSA_IMAGES: no buildfile '${name}' for "
                "${QNX_PROCESSOR} (have: ${_names})")
        endif()
    endforeach()
    set(_selected ${BANITSA_IMAGES})
else()
    set(_selected ${_names})
endif()

# ---------------------------------------------------------------------------
# Per-image settings: buildfiles/common/images.cmake and
# buildfiles/<QNX_PROCESSOR>/images.cmake (both optional) can call
#
#   banitsa_image_uses(<image> [<submodule>...])
#       The third_party submodules whose files <image> takes from the stage.
#       Building image-<image> builds only those (none, if the list is empty).
#       Images without this call depend on every submodule.
#
#   banitsa_image_group(<group> <image>...)
#       Creates the target "group-<group>" that builds exactly those images.
# ---------------------------------------------------------------------------
set(BANITSA_AVAILABLE_IMAGES ${_names})
get_property(BANITSA_AVAILABLE_THIRD_PARTY GLOBAL PROPERTY BANITSA_THIRD_PARTY_NAMES)
get_property(BANITSA_SKIPPED_THIRD_PARTY GLOBAL PROPERTY BANITSA_THIRD_PARTY_SKIPPED)

function(_banitsa_check_image caller image)
    if(NOT image IN_LIST BANITSA_AVAILABLE_IMAGES)
        message(FATAL_ERROR "${caller}: no buildfile '${image}' for "
            "${QNX_PROCESSOR} (have: ${BANITSA_AVAILABLE_IMAGES})")
    endif()
endfunction()

function(banitsa_image_uses image)
    set(caller "banitsa_image_uses(${image})")
    _banitsa_check_image("${caller}" "${image}")
    get_property(already GLOBAL PROPERTY BANITSA_IMAGE_USES_${image} SET)
    if(already)
        message(FATAL_ERROR "${caller}: already declared")
    endif()
    foreach(tp IN LISTS ARGN)
        if(tp IN_LIST BANITSA_SKIPPED_THIRD_PARTY)
            message(FATAL_ERROR "${caller}: third_party/${tp} is skipped for "
                "${QNX_PROCESSOR}; remove it from this image")
        elseif(NOT tp IN_LIST BANITSA_AVAILABLE_THIRD_PARTY)
            message(FATAL_ERROR "${caller}: no submodule third_party/${tp} "
                "(have: ${BANITSA_AVAILABLE_THIRD_PARTY})")
        endif()
    endforeach()
    # Stored even when empty: "uses nothing" differs from "not declared".
    set_property(GLOBAL PROPERTY BANITSA_IMAGE_USES_${image} "${ARGN}")
endfunction()

function(banitsa_image_group group)
    if(NOT ARGN)
        message(FATAL_ERROR "banitsa_image_group(${group}): no images given")
    endif()
    if(TARGET group-${group})
        message(FATAL_ERROR "banitsa_image_group(${group}): group already defined")
    endif()
    add_custom_target(group-${group})
    foreach(image IN LISTS ARGN)
        _banitsa_check_image("banitsa_image_group(${group})" "${image}")
        # image-<image> is created below; add_dependencies resolves it later.
        add_dependencies(group-${group} image-${image})
    endforeach()
    message(STATUS "banitsa: group ${group} -> ${ARGN}")
endfunction()

foreach(dir IN ITEMS common ${QNX_PROCESSOR})
    set(_images_file "${_buildfiles_root}/${dir}/images.cmake")
    if(EXISTS "${_images_file}")
        # Re-run CMake when the file changes.
        set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${_images_file}")
        include("${_images_file}")
    endif()
endforeach()

# ---------------------------------------------------------------------------
# Image targets
# ---------------------------------------------------------------------------
file(MAKE_DIRECTORY "${BANITSA_IMAGE_DIR}")
add_custom_target(images ALL)

foreach(name IN LISTS _names)
    set(bf "${_bf_${name}}")
    file(RELATIVE_PATH bf_rel "${PROJECT_SOURCE_DIR}" "${bf}")

    if(_kind_${name} STREQUAL "qnx6fs")
        if(NOT MKQNX6FSIMG_EXECUTABLE)
            message(FATAL_ERROR "mkqnx6fsimg not found, needed by ${bf_rel}")
        endif()
        set(out "${BANITSA_IMAGE_DIR}/${name}.qnx6fs")
        set(cmd "${MKQNX6FSIMG_EXECUTABLE}" ${BANITSA_MKQNX6FS_FLAGS} "${bf}" "${out}")
    else()
        set(out "${BANITSA_IMAGE_DIR}/${name}.ifs")
        set(cmd "${MKIFS_EXECUTABLE}" ${BANITSA_MKIFS_FLAGS} "${bf}" "${out}")
    endif()

    get_property(_declared GLOBAL PROPERTY BANITSA_IMAGE_USES_${name} SET)
    if(_declared)
        get_property(_uses GLOBAL PROPERTY BANITSA_IMAGE_USES_${name})
        if(_uses)
            list(JOIN _uses ", " _uses_text)
        else()
            set(_uses_text "no submodules")
        endif()
    else()
        set(_uses ${BANITSA_AVAILABLE_THIRD_PARTY})
        set(_uses_text "all submodules")
    endif()

    set(_stamps "")
    foreach(tp IN LISTS _uses)
        get_property(_stamp GLOBAL PROPERTY BANITSA_THIRD_PARTY_STAMP_${tp})
        list(APPEND _stamps "${_stamp}")
    endforeach()

    add_custom_command(
        OUTPUT  "${out}"
        COMMAND "${CMAKE_COMMAND}" -E env ${_image_env} ${cmd}
        DEPENDS "${bf}" ${_stamps}
        WORKING_DIRECTORY "${BANITSA_IMAGE_DIR}"
        COMMENT "Building image ${name} from ${bf_rel}"
        VERBATIM)
    add_custom_target(image-${name} DEPENDS "${out}")
    foreach(tp IN LISTS _uses)
        add_dependencies(image-${name} tp-${tp})
    endforeach()

    if(name IN_LIST _selected)
        add_dependencies(images image-${name})
        set(_sel "")
    else()
        set(_sel " (not selected)")
    endif()
    message(STATUS "banitsa: image ${name} <- ${bf_rel}, uses ${_uses_text}${_sel}")
endforeach()
