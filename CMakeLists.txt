cmake_minimum_required(VERSION 3.21)

if(NOT CMAKE_TOOLCHAIN_FILE)
    message(FATAL_ERROR
        "No toolchain selected. Configure with a preset, e.g.\n"
        "  cmake --preset aarch64le\n"
        "or pass -DCMAKE_TOOLCHAIN_FILE=cmake/qnx8-<arch>.cmake and a "
        "build directory of the form build/<arch>.")
endif()

project(banitsa LANGUAGES C CXX)

if(NOT QNX_PROCESSOR OR NOT QNX_PROCESSOR_BASE)
    message(FATAL_ERROR
        "The toolchain file must set QNX_PROCESSOR and QNX_PROCESSOR_BASE")
endif()

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")

# Everything that ends up in an image is installed here, laid out like
# $QNX_TARGET: stage/<QNX_PROCESSOR>/usr/{bin,lib,include,...}
set(BANITSA_STAGE_DIR "${CMAKE_BINARY_DIR}/stage" CACHE PATH
    "Install root of the third_party projects (searched by mkifs/mkqnx6fsimg)")
set(BANITSA_STAGE_PREFIX "${BANITSA_STAGE_DIR}/${QNX_PROCESSOR}/usr")

set(BANITSA_IMAGE_DIR "${CMAKE_BINARY_DIR}/images" CACHE PATH
    "Where the generated images are written")

message(STATUS "banitsa: target ${QNX_PROCESSOR}")
message(STATUS "banitsa: stage  ${BANITSA_STAGE_DIR}")
message(STATUS "banitsa: images ${BANITSA_IMAGE_DIR}")

include(ThirdParty)
include(Images)
