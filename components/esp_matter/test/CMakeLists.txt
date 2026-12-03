list(APPEND srcs_list "attribute_get_val.cpp")
list(APPEND srcs_list "event_info.cpp")
list(APPEND srcs_list "attr_val_ember_buffer.cpp")
list(APPEND srcs_list "ember_locate_attribute_metadata.cpp")
list(APPEND srcs_list "ember_read_attribute_bounds.cpp")
list(APPEND srcs_list "attribute_create_value_persistence.cpp")
list(APPEND srcs_list "attribute_get_val_type.cpp")
list(APPEND srcs_list "attribute_report.cpp")
list(APPEND srcs_list "attribute_write_post_update.cpp")
list(APPEND srcs_list "cluster_lifecycle_basic.cpp")
list(APPEND srcs_list "cluster_lifecycle_managed_delegate.cpp")
list(APPEND srcs_list "test_optional_clusters_validation.cpp")
list(APPEND srcs_list "data_model_common.cpp")
list(APPEND srcs_list "jsontlv.cpp")
list(APPEND srcs_list "attribute_helpers.cpp")
list(APPEND srcs_list "client_basic.cpp")
list(APPEND srcs_list "client_binding.cpp")
list(APPEND srcs_list "client_local.cpp")
list(APPEND srcs_list "$ENV{ESP_MATTER_PATH}/connectedhomeip/connectedhomeip/src/app/server-cluster/testing/EmptyProvider.cpp")

idf_component_register(SRCS ${srcs_list}
                       INCLUDE_DIRS "."
                       PRIV_INCLUDE_DIRS "../client/private" "../data_model_provider/private" "../data_model/private"
                       REQUIRES unity esp_matter nvs_flash esp_event)
