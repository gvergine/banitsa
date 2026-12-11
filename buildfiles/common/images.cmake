# Image settings for every architecture (see README.md, "Image settings").
#   banitsa_image_uses(<image> [<submodule>...])  submodules the image takes files from
#   banitsa_image_group(<group> <image>...)        target group-<group> builds these images

# Configuration files only: no submodule.
banitsa_image_uses(config)
banitsa_image_uses(config_1)
banitsa_image_uses(config_2)
banitsa_image_uses(config_3)
