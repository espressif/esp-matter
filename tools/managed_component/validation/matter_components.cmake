# Managed validation copies resolve Matter through the local component override.
list(REMOVE_ITEM EXTRA_COMPONENT_DIRS
    "${MATTER_SDK_PATH}/config/esp32/components"
    "${ESP_MATTER_PATH}/components")
# The baseline does not use this wrapper; avoid pulling it in via common/.
list(APPEND EXCLUDE_COMPONENTS app_bridge)
