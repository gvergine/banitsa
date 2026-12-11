# qnx-fs-9p: virtio-mmio 9P filesystem for QEMU 'virt', aarch64le only.

if(NOT QNX_PROCESSOR STREQUAL "aarch64le")
    set(BANITSA_TP_qnx-fs-9p_SKIP ON)
endif()

# Its own toolchain file defines FS9P_USEMSG; ours does not.
set(BANITSA_TP_qnx-fs-9p_CMAKE_ARGS
    "-DFS9P_USEMSG=${QNX_HOST}/usr/bin/usemsg")
