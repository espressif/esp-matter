# Generated from SDK component CMakeLists; registration alone is adapted.
function(managed_component_sdk_declarations component)
  set(CMAKE_CURRENT_SOURCE_DIR "${ESP_COMPONENTS_PATH}/${component}")
  set(CMAKE_CURRENT_LIST_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
if(component STREQUAL "esp_matter")
    set(SRC_DIRS_LIST       "."
                            "utils"
                            "${MATTER_SDK_PATH}/zzz_generated/app-common/app-common/zap-generated/attributes"
    )

    set(INCLUDE_DIRS_LIST   "."
                            "utils"
                            "data_model_provider"
                            "${MATTER_SDK_PATH}/zzz_generated/app-common"
                            "${MATTER_SDK_PATH}/third_party/nlfaultinjection/include"
                            "${MATTER_SDK_PATH}/src")

    set(PRIV_INCLUDE_DIRS_LIST )

    if (CONFIG_ESP_MATTER_ENABLE_MATTER_SERVER)
        list(APPEND SRC_DIRS_LIST    "${MATTER_SDK_PATH}/src/app/server"
                                     "${MATTER_SDK_PATH}/src/app/reporting"
                                     "${MATTER_SDK_PATH}/src/app/persistence"
                                     "${MATTER_SDK_PATH}/src/app/server-cluster")
        if (CONFIG_ESP_MATTER_ENABLE_DATA_MODEL)
            include("${CMAKE_CURRENT_LIST_DIR}/utils/cluster_select/cluster_dir.cmake")
            get_supported_cluster_dirs(SUPPORTED_CLUSTER_DIRS)
            foreach(CLUSTER_DIR ${SUPPORTED_CLUSTER_DIRS})
                # If the cluster directory has .c/.cpp file, add it to SRC_DIRS_LIST
                file(GLOB_RECURSE C_CPP_FILES "${CLUSTER_DIR}/*.c" "${CLUSTER_DIR}/*.cpp")
                if (C_CPP_FILES)
                    list(APPEND SRC_DIRS_LIST "${CLUSTER_DIR}")
                endif()
                file(GLOB_RECURSE CODEGEN_INTEGRATION_FILE "${CLUSTER_DIR}/CodegenIntegration.cpp")
                if (CODEGEN_INTEGRATION_FILE)
                    list(APPEND EXCLUDE_SRCS_LIST "${CLUSTER_DIR}/CodegenIntegration.cpp")
                endif()
            endforeach()

            list(APPEND SRC_DIRS_LIST "data_model"
                                      "data_model_provider"
                                      "data_model_provider/clusters"
                                      "data_model/private"
                                      "data_model_provider/private")
            list(APPEND INCLUDE_DIRS_LIST "zap_common"
                                          "data_model")
            list(APPEND PRIV_INCLUDE_DIRS_LIST "data_model/private"
                                               "data_model_provider/private")
            list(APPEND EXCLUDE_SRCS_LIST "${MATTER_SDK_PATH}/src/app/clusters/network-commissioning/CodegenInstance.cpp"
                                          "${MATTER_SDK_PATH}/src/app/clusters/general-commissioning-server/TemporaryTestCoupling.cpp")
        endif(CONFIG_ESP_MATTER_ENABLE_DATA_MODEL)
    else()
        list(APPEND EXCLUDE_SRCS_LIST "esp_matter_identify.cpp"
                                      "esp_matter_ota.cpp")
    endif(CONFIG_ESP_MATTER_ENABLE_MATTER_SERVER)



    set(REQUIRES_LIST       chip bt esp_matter_console nvs_flash app_update esp_secure_cert_mgr mbedtls esp_system openthread json)

    managed_component_declare_sdk( SRC_DIRS        ${SRC_DIRS_LIST}
                            INCLUDE_DIRS    ${INCLUDE_DIRS_LIST}
                            EXCLUDE_SRCS    ${EXCLUDE_SRCS_LIST}
                            PRIV_INCLUDE_DIRS ${PRIV_INCLUDE_DIRS_LIST}
                            REQUIRES        ${REQUIRES_LIST})

    # This has been added to fix the error and should be removed once fixed:
    # esp-matter/connectedhomeip/connectedhomeip/src/app/EventManagement.cpp:467:23: error: 'writer' is
    # used uninitialized in this function
    idf_build_set_property(COMPILE_OPTIONS "-Wno-error=uninitialized;-Wno-error=maybe-uninitialized;-Wno-missing-field-initializers;" APPEND)
    idf_build_set_property(COMPILE_OPTIONS "-Wno-error=array-bounds" APPEND)

    if (CONFIG_ESP_MATTER_ENABLE_MATTER_SERVER)
        if (CONFIG_ESP_MATTER_ENABLE_DATA_MODEL)
            target_link_libraries(${COMPONENT_LIB} INTERFACE "-u data_model_utils_impl")
        else()
            target_include_directories(${COMPONENT_LIB} PUBLIC "${CMAKE_BINARY_DIR}/gen/__idf_main-codegen/cpp-app"
                                                               "${CMAKE_BINARY_DIR}/gen/__idf_main-zapgen/zapgen/app-templates")
        endif(CONFIG_ESP_MATTER_ENABLE_DATA_MODEL)
    endif(CONFIG_ESP_MATTER_ENABLE_MATTER_SERVER)

    target_sources(${COMPONENT_LIB} PRIVATE ${MATTER_SDK_PATH}/src/app/StorageDelegateWrapper.cpp
                                            ${MATTER_SDK_PATH}/src/app/SafeAttributePersistenceProvider.cpp)

    # For Xtensa chips, uint32_t was defined as 'unsigned' before v5.0, and after IDF v5.0 it is defined
    # as 'unsigned long', same as RISC-V. add this compile option to avoid format errors.
    # https://github.com/espressif/esp-idf/issues/6906#issuecomment-1207373706
    if (CONFIG_IDF_TARGET_ARCH_XTENSA AND (${IDF_VERSION_MAJOR} LESS 5))
        idf_build_set_property(COMPILE_OPTIONS "-Wno-format" APPEND)
    endif()
    target_compile_options(${COMPONENT_LIB} PUBLIC
                           "-DCHIP_ADDRESS_RESOLVE_IMPL_INCLUDE_HEADER=<lib/address_resolve/AddressResolve_DefaultImpl.h>")

    # Time sync client feature depends on read client, disable it when read client is disabled.
    if (CONFIG_DISABLE_READ_CLIENT)
        target_compile_options(${COMPONENT_LIB} PUBLIC "-DTIME_SYNC_ENABLE_TSC_FEATURE=0")
    endif()

elseif(component STREQUAL "esp_matter_bridge")
    set(src_dirs_list )
    set(include_dirs_list )

    if (CONFIG_ESP_MATTER_ENABLE_DATA_MODEL)
        list(APPEND src_dirs_list "${CMAKE_CURRENT_LIST_DIR}")
        list(APPEND include_dirs_list "${CMAKE_CURRENT_LIST_DIR}")
    endif()
    managed_component_declare_sdk(SRC_DIRS        ${src_dirs_list}
                           INCLUDE_DIRS    ${include_dirs_list}
                           REQUIRES        esp_matter)

elseif(component STREQUAL "esp_matter_console")
    set(src_dirs)
    if (CONFIG_ENABLE_CHIP_SHELL)
        list(APPEND src_dirs ".")
    endif()

    set(priv_req chip mbedtls esp_timer bt openthread esp_matter)
    if ("${IDF_VERSION_MAJOR}.${IDF_VERSION_MINOR}" VERSION_GREATER_EQUAL "5.0")
        list(APPEND priv_req esp_rcp_update)
    endif()

    if (NOT CONFIG_ESP_MATTER_ENABLE_DATA_MODEL)
        list(APPEND exclude_srcs_list "esp_matter_console_attribute.cpp")
    endif()

    managed_component_declare_sdk(SRC_DIRS ${src_dirs}
                        INCLUDE_DIRS .
                        EXCLUDE_SRCS ${exclude_srcs_list}
                        PRIV_REQUIRES ${priv_req})

elseif(component STREQUAL "esp_matter_controller")
    if(NOT DEFINED ENV{ESP_MATTER_PATH})
        message(FATAL_ERROR "Please set ESP_MATTER_PATH to the path of esp-matter repo")
    endif(NOT DEFINED ENV{ESP_MATTER_PATH})
    set(ESP_MATTER_PATH $ENV{ESP_MATTER_PATH})
    set(MATTER_SDK_PATH ${ESP_MATTER_PATH}/connectedhomeip/connectedhomeip)

    set(src_dirs_list )
    set(include_dirs_list )
    set(exclude_srcs_list )
    set(requires_list chip esp_matter esp_matter_console spiffs esp_matter_ota_provider esp_http_client)
    if (CONFIG_ESP_MATTER_CONTROLLER_ENABLE)
        list(APPEND src_dirs_list "${CMAKE_CURRENT_SOURCE_DIR}/core"
                                  "${CMAKE_CURRENT_SOURCE_DIR}/commands"
                                  "${MATTER_SDK_PATH}/src/app/icd/client"
                                  "${MATTER_SDK_PATH}/zzz_generated/chip-tool/zap-generated/cluster/logging")
        list(APPEND include_dirs_list "${CMAKE_CURRENT_SOURCE_DIR}/core"
                                      "${CMAKE_CURRENT_SOURCE_DIR}/commands"
                                      "${MATTER_SDK_PATH}/zzz_generated/chip-tool"
                                      "${MATTER_SDK_PATH}/examples/chip-tool/"
                                      "${CMAKE_CURRENT_SOURCE_DIR}/data_model_provider")

        if (CONFIG_ESP_MATTER_ENABLE_MATTER_SERVER)
            list(APPEND exclude_srcs_list "${CMAKE_CURRENT_SOURCE_DIR}/core/esp_matter_controller_client.cpp"
                                          "${CMAKE_CURRENT_SOURCE_DIR}/core/esp_matter_controller_credentials_issuer.cpp"
                                          "${CMAKE_CURRENT_SOURCE_DIR}/core/esp_matter_controller_group_settings.cpp"
                                          "${CMAKE_CURRENT_SOURCE_DIR}/core/esp_matter_controller_icd_client.cpp")
        endif()

        if (CONFIG_ESP_MATTER_COMMISSIONER_ENABLE)
            list(APPEND src_dirs_list "${CMAKE_CURRENT_SOURCE_DIR}/attestation_store")
            list(APPEND include_dirs_list "${CMAKE_CURRENT_SOURCE_DIR}/attestation_store")
        else()
            list(APPEND exclude_srcs_list "${CMAKE_CURRENT_SOURCE_DIR}/commands/esp_matter_controller_pairing_command.cpp")
        endif()

        if (CONFIG_CHIP_DEVICE_ENABLE_DYNAMIC_SERVER AND CONFIG_ESP_MATTER_OTA_PROVIDER_ENABLED)
            list(APPEND src_dirs_list "${MATTER_SDK_PATH}/src/app/clusters/ota-provider"
                                      "${MATTER_SDK_PATH}/src/app/server-cluster")
            list(APPEND exclude_srcs_list "${MATTER_SDK_PATH}/src/app/clusters/ota-provider/CodegenIntegration.cpp")
        endif()
    endif()

    managed_component_declare_sdk(SRC_DIRS ${src_dirs_list}
        EXCLUDE_SRCS ${exclude_srcs_list}
        INCLUDE_DIRS ${include_dirs_list}
        REQUIRES ${requires_list})

    idf_build_set_property(COMPILE_OPTIONS "-Wno-write-strings" APPEND)

  endif()
endfunction()
