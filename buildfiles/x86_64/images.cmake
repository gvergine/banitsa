# Image settings for x86_64 (see README.md, "Image settings").
#   banitsa_image_uses(<image> [<submodule>...])  submodules the image takes files from
#   banitsa_image_group(<group> <image>...)        target group-<group> builds these images

banitsa_image_uses(simple_ifs periscope-qnx)
banitsa_image_uses(minimal_ifs)
banitsa_image_uses(qnot_test_ifs periscope-qnx)

# Minimal boot image plus its configuration partition.
banitsa_image_group(minimal minimal_ifs config)

banitsa_image_group(qnot1 qnot_test_ifs config_1)
banitsa_image_group(qnot2 qnot_test_ifs config_2)
banitsa_image_group(qnot3 qnot_test_ifs config_3)
