# banitsa

Builds QNX 8.0 boot images (IFS) and filesystem images (QNX6 / Power-Safe)
from the buildfiles in `buildfiles/`, together with the third-party software
in `third_party/` (git submodules), for a chosen target architecture.

## Requirements

- QNX SDP 8.0, with its environment loaded:
  `source ~/qnx800/qnxsdp-env.sh` (sets `QNX_HOST` / `QNX_TARGET`)
- CMake >= 3.21
- git

## Quick start

```sh
git clone --recurse-submodules <url> banitsa
cd banitsa
# already cloned without submodules?  git submodule update --init --recursive

source ~/qnx800/qnxsdp-env.sh
cmake --preset aarch64le
cmake --build --preset aarch64le
```

The images end up in `build/aarch64le/images/`.

To try `simple_ifs` in QEMU (exit with `Ctrl-A x`):

```sh
# aarch64le
qemu-system-aarch64 -machine virt -cpu cortex-a57 -m 1G -nographic \
    -kernel build/aarch64le/images/simple_ifs.ifs

# x86_64 (needs -cpu max: QEMU's default CPU model is too old for QNX 8.0)
qemu-system-x86_64 -machine q35 -cpu max -m 1G -nographic \
    -kernel build/x86_64/images/simple_ifs.ifs
```

## Architectures

Each architecture has a toolchain file `cmake/qnx8-<arch>.cmake` and a preset
of the same name in `CMakePresets.json`. Each one builds in its own
`build/<arch>/` directory, so you can build several architectures from the same
checkout:

```
build/<arch>/
├── third_party/<name>/   build tree of each submodule
├── stage/<arch>/usr/     where the submodules are installed (bin, lib, include, ...)
└── images/               the generated *.ifs / *.qnx6fs
```

Available presets: `aarch64le`, `x86_64`.

### Adding an architecture

1. Copy `cmake/qnx8-aarch64le.cmake` to `cmake/qnx8-<arch>.cmake` and change
   `CMAKE_SYSTEM_PROCESSOR`, `QNX_PROCESSOR`, `QNX_PROCESSOR_BASE` and the
   `*_COMPILER_TARGET` values (`qcc -V` lists the available targets).
2. Add a configure preset and a build preset named `<arch>` to
   `CMakePresets.json`, the same way as `aarch64le`.
3. Put that architecture's buildfiles in `buildfiles/<arch>/`.

## Buildfiles

| Location                         | Used for                  |
|----------------------------------|---------------------------|
| `buildfiles/common/*.build`      | every architecture        |
| `buildfiles/<arch>/*.build`      | only that architecture    |

Every buildfile must be named `<name>.ifs.build` or `<name>.qnx6fs.build`.
The suffix chooses the tool, and `<name>` is the image name, used in target
names such as `image-<name>`:

| File                    | Tool          | Output                    |
|-------------------------|---------------|---------------------------|
| `<name>.ifs.build`      | `mkifs`       | `images/<name>.ifs`       |
| `<name>.qnx6fs.build`   | `mkqnx6fsimg` | `images/<name>.qnx6fs`    |

`<name>` may contain only letters, digits, `_` and `-`.

These are configure errors, so a buildfile is never ignored or silently
replaced:

- a `*.build` file with any other name, such as `config.build`,
- two buildfiles in the same folder with the same `<name>`, such as
  `config.ifs.build` and `config.qnx6fs.build`,
- a `buildfiles/<arch>/` buildfile with the same `<name>` as a
  `buildfiles/common/` one, but a different suffix.

If both folders have a buildfile with exactly the same file name, the one in
`buildfiles/<arch>/` replaces the common one for that architecture.

Both tools run with these environment variables set:

- `MKIFS_PATH`: the directories in `BANITSA_MKIFS_PATH`, then the standard
  directories under `build/<arch>/stage`, then the standard directories under
  `$QNX_TARGET` (`<arch>/sbin`, `<arch>/usr/sbin`, `<arch>/boot/sys`,
  `<arch>/bin`, `<arch>/usr/bin`, `<arch>/lib`, `<arch>/lib/dll`,
  `<arch>/usr/lib`). Files installed by the submodules are therefore found by
  name, the same way as SDP files (for example `hello` or `libfoo.so`).
- `PROCESSOR` and `PROCESSOR_BASE`: the target architecture.

`mkqnx6fsimg` uses `MKIFS_PATH` only if the buildfile asks for it, so start
QNX6 buildfiles with:

```
[search=${MKIFS_PATH}]
```

### Available images

| Buildfile                          | Output           | Contents |
|------------------------------------|------------------|----------|
| `common/config.qnx6fs.build`       | `config.qnx6fs`  | QNX6 filesystem with architecture-independent configuration files only (`/config.txt`) |
| `aarch64le/minimal_ifs.ifs.build`  | `minimal_ifs.ifs`| QEMU `virt` boot image, SDP files only |
| `aarch64le/simple_ifs.ifs.build`   | `simple_ifs.ifs` | as `minimal_ifs`, plus `periscoped`, `fs-9p` and `libperiscope.so` (not started) |
| `x86_64/minimal_ifs.ifs.build`     | `minimal_ifs.ifs`| QEMU x86_64 PC (multiboot) boot image, SDP files only |
| `x86_64/simple_ifs.ifs.build`      | `simple_ifs.ifs` | as `minimal_ifs`, plus `periscoped` and `libperiscope.so` (not started); no `fs-9p`, which supports only aarch64le |

Every architecture builds `config.qnx6fs`, in its own `build/<arch>/images/`.

### Build targets

- `images` (built by default): the selected images
- `image-<name>`: a single image
- `group-<group>`: the images of a group (see below)
- `third_party`: build and install all submodules
- `tp-<name>`: a single submodule

Build a single image (its submodules are built first, see
[Image settings](#image-settings)):

```sh
cmake --build --preset aarch64le --target image-simple_ifs   # images/simple_ifs.ifs
cmake --build --preset aarch64le --target image-minimal_ifs  # images/minimal_ifs.ifs
cmake --build --preset aarch64le --target image-config       # images/config.qnx6fs
```

`--target` accepts several targets:
`--target image-minimal_ifs image-config`.

### Image settings

Per-image settings go in `buildfiles/<arch>/images.cmake`, or in
`buildfiles/common/images.cmake` for every architecture. Both files are
optional.

```cmake
# buildfiles/common/images.cmake
banitsa_image_uses(config)

# buildfiles/aarch64le/images.cmake
banitsa_image_uses(simple_ifs periscope-qnx qnx-fs-9p)
banitsa_image_uses(minimal_ifs)

banitsa_image_group(minimal minimal_ifs config)
```

Settings for an image in `buildfiles/common/` belong in
`buildfiles/common/images.cmake`. Groups are per architecture, and may include
common images.

#### Which submodules an image needs

CMake does not read the buildfiles, so it cannot tell which submodules an image
takes files from. `banitsa_image_uses(<image> [<submodule>...])` tells it:

- `image-<image>` builds and installs only the submodules listed, then makes
  the image.
- With no submodules listed (`banitsa_image_uses(config)`), no submodule is
  built.
- An image without `banitsa_image_uses()` depends on **every** submodule.

When you add a stage file from a new submodule to a buildfile, add the
submodule here too. Otherwise a build of that image alone may fail with "Host
file not available", or use an old copy left in the stage by an earlier build.

These are configure errors:

- an image with no buildfile for the current architecture,
- a submodule that does not exist,
- a submodule that is skipped for this architecture (such as `qnx-fs-9p` on
  `x86_64`),
- declaring the same image twice.

#### Image groups

`banitsa_image_group(<group> <image>...)` creates the target `group-<group>`,
which builds exactly those images. The example above creates `group-minimal`,
which builds `minimal_ifs.ifs` and `config.qnx6fs` and nothing else:

```sh
cmake --build --preset aarch64le --target group-minimal
```

An image can be in several groups. A group that names an image with no
buildfile for the current architecture is a configure error.

### Options

Pass them with `-D` when configuring, e.g.
`cmake --preset aarch64le -DBANITSA_IMAGES="simple_ifs"`.

| Variable                 | Default | Meaning                                                |
|--------------------------|---------|--------------------------------------------------------|
| `BANITSA_IMAGES`         | (all)   | `;`-separated names of the images built by `images`    |
| `BANITSA_MKIFS_PATH`     |         | extra host directories searched first (`;`-separated)  |
| `BANITSA_MKIFS_FLAGS`    |         | extra `mkifs` flags                                    |
| `BANITSA_MKQNX6FS_FLAGS` |         | extra `mkqnx6fsimg` flags                              |
| `CMAKE_BUILD_TYPE`       | Release | also used for the submodules                           |

## Third-party submodules

Add a submodule with:

```sh
git submodule add <url> third_party/<name>
```

Every folder in `third_party/` is built for the selected architecture:

- it is configured with the same toolchain file as the main project,
- it is built in `build/<arch>/third_party/<name>`,
- it is installed with `CMAKE_INSTALL_PREFIX=build/<arch>/stage/<arch>/usr`.

The stage is also added to the CMake find root, so one submodule can
`find_package()` or `find_library()` another one that was installed before it.

Each submodule's build runs every time it is needed, because CMake cannot see
changes inside the submodule. If nothing changed, the build does nothing, but
every image that uses the submodule is made again afterwards. Which images use
which submodules is set in [Image settings](#image-settings).

### Per-submodule settings

If a submodule needs settings, create `cmake/third_party/<name>.cmake`. It is
read before the submodule is added, and can set:

```cmake
# cmake/third_party/foo.cmake
set(BANITSA_TP_foo_CMAKE_ARGS -DFOO_BUILD_TESTS=OFF -DFOO_SHARED=ON)
set(BANITSA_TP_foo_DEPENDS bar)   # build third_party/bar first
# set(BANITSA_TP_foo_SKIP ON)     # do not build it
```

A submodule that does not use CMake must be built by its own `tp-<name>`
target, defined in that file. Install it into `${BANITSA_STAGE_PREFIX}`, and
register it so the images are rebuilt when it changes:

```cmake
# cmake/third_party/baz.cmake
ExternalProject_Add(tp-baz
    SOURCE_DIR        ${BANITSA_THIRD_PARTY_DIR}/baz
    BUILD_IN_SOURCE   OFF
    CONFIGURE_COMMAND <SOURCE_DIR>/configure --host=aarch64-unknown-nto-qnx8.0.0
                      --prefix=${BANITSA_STAGE_PREFIX} CC=${CMAKE_C_COMPILER}
    BUILD_COMMAND     make
    INSTALL_COMMAND   make install
    BUILD_ALWAYS      ON)
ExternalProject_Get_Property(tp-baz STAMP_DIR)
banitsa_register_third_party(baz "${STAMP_DIR}/tp-baz-done")
```

## Layout

```
CMakeLists.txt          entry point
CMakePresets.json       one preset per architecture -> build/<arch>
cmake/
  qnx8-<arch>.cmake     toolchain files
  ThirdParty.cmake      builds third_party/* into the stage
  Images.cmake          turns buildfiles into images
  third_party/          optional per-submodule settings
buildfiles/
  common/               buildfiles for every architecture
  <arch>/               buildfiles for one architecture
  */images.cmake        optional image settings (submodules used, groups)
third_party/            git submodules
```

## License

Copyright 2026 Giovanni Vergine

Licensed under the Apache License, Version 2.0; see [LICENSE](LICENSE).

The submodules in `third_party/` have their own licenses. QNX SDP is not part
of this repository and is subject to its own license terms.
