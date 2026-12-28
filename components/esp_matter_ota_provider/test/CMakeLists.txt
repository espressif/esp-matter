set(srcs_list )

# Matter start helpers come from components/esp_matter/test.
if (CONFIG_ESP_MATTER_OTA_PROVIDER_ENABLED AND CONFIG_ESP_MATTER_ENABLE_DATA_MODEL)
    list(APPEND srcs_list "ota_bdx_sender.cpp")
    list(APPEND srcs_list "ota_http_downloader.cpp")
    list(APPEND srcs_list "ota_provider_commands.cpp")
    list(APPEND srcs_list "$ENV{ESP_MATTER_PATH}/connectedhomeip/connectedhomeip/src/app/server-cluster/testing/MockCommandHandler.cpp")
endif()

idf_component_register(SRCS ${srcs_list}
                       PRIV_INCLUDE_DIRS "." "../private_include" "../../esp_matter/test"
                       REQUIRES unity esp_matter esp_matter_ota_provider esp_http_client esp_http_server
                                esp_https_server nvs_flash)

if (srcs_list)
    # The tests use private members of EspOtaProvider and OtaBdxSender.
    target_compile_options(${COMPONENT_LIB} PRIVATE "-fno-access-control")
endif()
