# Image settings for aarch64le (see README.md, "Image settings").
#   banitsa_image_uses(<image> [<submodule>...])  submodules the image takes files from
#   banitsa_image_group(<group> <image>...)        target group-<group> builds these images

banitsa_image_uses(simple_ifs periscope-qnx qnx-fs-9p)
banitsa_image_uses(minimal_ifs)
banitsa_image_uses(qnot_test_ifs periscope-qnx qnot qnx-fs-9p)

# Minimal boot image plus its configuration partition.
banitsa_image_group(minimal minimal_ifs config)

banitsa_image_group(qnot qnot_test_ifs config)
