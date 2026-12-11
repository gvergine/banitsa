# Toolchain file for cross-compiling with QNX SDP 8.0, aarch64le target.
# Requires the SDP environment: source ~/qnx800/qnxsdp-env.sh
#
# Every toolchain file used by banitsa must define:
#   QNX_PROCESSOR       - the QNX target directory name (e.g. aarch64le, x86_64)
#   QNX_PROCESSOR_BASE  - the base processor name (e.g. aarch64, x86_64)
# They are used to pick buildfiles/<QNX_PROCESSOR>/, to lay out the staging
# area and to set PROCESSOR/PROCESSOR_BASE for mkifs / mkqnx6fsimg.

if(NOT DEFINED ENV{QNX_HOST} OR NOT DEFINED ENV{QNX_TARGET})
    message(FATAL_ERROR "QNX_HOST/QNX_TARGET not set; source qnxsdp-env.sh first")
endif()

set(CMAKE_SYSTEM_NAME QNX)
set(CMAKE_SYSTEM_VERSION 8.0.0)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

set(QNX_PROCESSOR      aarch64le)
set(QNX_PROCESSOR_BASE aarch64)

set(QNX_HOST   "$ENV{QNX_HOST}")
set(QNX_TARGET "$ENV{QNX_TARGET}")

set(CMAKE_C_COMPILER   "${QNX_HOST}/usr/bin/qcc")
set(CMAKE_CXX_COMPILER "${QNX_HOST}/usr/bin/q++")
# CMake's QCC module turns *_COMPILER_TARGET into "-V<target>". Target name
# verified with `qcc -V` on SDP 8.0 (gcc 12.2.0).
set(CMAKE_C_COMPILER_TARGET   gcc_ntoaarch64le)
set(CMAKE_CXX_COMPILER_TARGET gcc_ntoaarch64le_cxx)

set(CMAKE_FIND_ROOT_PATH "${QNX_TARGET}" "${QNX_TARGET}/${QNX_PROCESSOR}")
# banitsa passes its staging dir to the third_party builds, so that a
# submodule can find_package()/find_library() another one installed before it.
if(BANITSA_STAGE_DIR)
    list(PREPEND CMAKE_FIND_ROOT_PATH "${BANITSA_STAGE_DIR}/${QNX_PROCESSOR}")
endif()
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

set(USEMSG_TOOL "${QNX_HOST}/usr/bin/usemsg" CACHE FILEPATH "usemsg tool")
