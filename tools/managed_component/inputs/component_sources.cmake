# CHIP-specific source selection; SDK components supply their own declarations.
get_filename_component(MATTER_SDK_PATH ${CMAKE_CURRENT_SOURCE_DIR}/connectedhomeip/connectedhomeip/ REALPATH)

set(CHIP_ROOT "${MATTER_SDK_PATH}")

set(ESP_MATTER_PATH "${CMAKE_CURRENT_SOURCE_DIR}")
if(NOT DEFINED ESP_COMPONENTS_PATH)
    set(ESP_COMPONENTS_PATH "${ESP_MATTER_PATH}/components")
endif()

# Source inventories and backend selection are generated from upstream GN.
# Inet and SDK-generated/vendor sources remain explicit integration policy.
set(SRC_DIRS_LIST "${MATTER_SDK_PATH}/src/inet"
                  "${MATTER_SDK_PATH}/zzz_generated/app-common/app-common/zap-generated")
set(INCLUDE_DIRS_LIST "${MATTER_SDK_PATH}/src"
                      "${MATTER_SDK_PATH}/src/include"
                      "${MATTER_SDK_PATH}/src/lib"
                      "${MATTER_SDK_PATH}/src/lib/dnssd"
                      "${MATTER_SDK_PATH}/src/platform/OpenThread"
                      "${MATTER_SDK_PATH}/third_party/jsoncpp/repo/include"
                      "${MATTER_SDK_PATH}/third_party/nlfaultinjection/include"
                      "${MATTER_SDK_PATH}/third_party/nlassert/repo/include"
                      "${MATTER_SDK_PATH}/third_party/nlio/repo/include"
                      "${MATTER_SDK_PATH}/zzz_generated/app-common"
                      "${CMAKE_CURRENT_BINARY_DIR}")
set(PRIV_INCLUDE_DIRS_LIST "")
set(SRCS_LIST "")
set(EXCLUDE_SRCS_LIST
    "${MATTER_SDK_PATH}/src/inet/InetArgParser.cpp"
    "${MATTER_SDK_PATH}/src/inet/TCPEndPointImplSockets.cpp"
    "${MATTER_SDK_PATH}/src/inet/UDPEndPointImplSockets.cpp"
    "${MATTER_SDK_PATH}/src/inet/UDPEndPointImplNetworkFramework.cpp")
if(CONFIG_BUILD_CHIP_TESTS)
    list(APPEND SRC_DIRS_LIST "${MATTER_SDK_PATH}/third_party/nlfaultinjection/src")
else()
    list(APPEND EXCLUDE_SRCS_LIST "${MATTER_SDK_PATH}/src/inet/InetFaultInjection.cpp")
endif()

# The native esp_matter declaration already selects clusters and their exclusions.
# Cluster APIs use configuration data even when the ICD server is disabled.
list(APPEND SRCS_LIST "${MATTER_SDK_PATH}/src/app/icd/server/ICDConfigurationData.cpp")
if(CONFIG_ESP_MATTER_OTA_PROVIDER_ENABLED)
    list(APPEND SRC_DIRS_LIST "${ESP_COMPONENTS_PATH}/esp_matter_ota_provider/src")
    list(APPEND INCLUDE_DIRS_LIST "${ESP_COMPONENTS_PATH}/esp_matter_ota_provider/include")
    list(APPEND PRIV_INCLUDE_DIRS_LIST "${ESP_COMPONENTS_PATH}/esp_matter_ota_provider/private_include")
endif()
idf_build_get_property(rainmaker_enabled RAINMAKER_ENABLED)
if(rainmaker_enabled)
    list(APPEND SRC_DIRS_LIST "${ESP_COMPONENTS_PATH}/esp_matter_rainmaker")
    list(APPEND INCLUDE_DIRS_LIST "${ESP_COMPONENTS_PATH}/esp_matter_rainmaker")
endif()

# OTA build support owns these non-C++ runtime modules.
set(RUNTIME_SCOPES_LIST
    "${MATTER_SDK_PATH}/config/esp32/components/chip/*.cmake"
    "${MATTER_SDK_PATH}/src/controller/python/matter/tlv/*.py")
include("${_mc_artifacts}/chip_config.cmake")
include("${_mc_artifacts}/sources.cmake")
set(_mc_gn_groups base)
if(CONFIG_ENABLE_ESP_DIAGNOSTICS)
    list(APPEND _mc_gn_groups diagnostics)
endif()
if(CONFIG_ENABLE_ESP_INSIGHTS_TRACE)
    # This backend declares its stats argument only when GN loads the backend.
    list(APPEND SRCS_LIST "${MATTER_SDK_PATH}/src/tracing/esp32_trace/counter.cpp"
                          "${MATTER_SDK_PATH}/src/tracing/esp32_trace/esp32_tracing.cpp")
    if(CONFIG_ENABLE_ESP_INSIGHTS_SYSTEM_STATS)
        list(APPEND SRCS_LIST "${MATTER_SDK_PATH}/src/tracing/esp32_trace/insights_sys_stats.cpp")
    endif()
endif()

if(CONFIG_ENABLE_CHIP_CONTROLLER_BUILD)
    list(APPEND _mc_gn_groups controller)
    list(APPEND INCLUDE_DIRS_LIST "${MATTER_SDK_PATH}/src/controller")
endif()
if(CONFIG_USE_MINIMAL_MDNS)
    list(APPEND _mc_gn_groups minimal_mdns)
endif()
if(CONFIG_ENABLE_CHIP_SHELL)
    list(APPEND _mc_gn_groups shell)
endif()
if(CONFIG_ENABLE_ICD_SERVER)
    list(APPEND _mc_gn_groups icd)
endif()
if(CONFIG_CHIP_DEVICE_ENABLE_DYNAMIC_SERVER)
    list(APPEND INCLUDE_DIRS_LIST "${MATTER_SDK_PATH}/src/app/dynamic_server")
else()
    # This controller shim must not replace the SDK server data model.
    list(APPEND _mc_excluded_gn_sources "${MATTER_SDK_PATH}/src/controller/EmptyDataModelHandler.cpp")
endif()

if(CONFIG_CHIP_ENABLE_EXTERNAL_PLATFORM)
    # Native GN interprets both paths relative to its ESP32 root.
    foreach(_mc_dir IN ITEMS DIR INCLUDE_DIR)
        get_filename_component(EXTERNAL_PLATFORM_${_mc_dir} "${CONFIG_CHIP_EXTERNAL_PLATFORM_${_mc_dir}}"
                               ABSOLUTE BASE_DIR "${MATTER_SDK_PATH}/config/esp32")
    endforeach()
    # Older managed projects specified the CMake extension relative to the app.
    if(NOT EXISTS "${EXTERNAL_PLATFORM_DIR}/external_platform.cmake")
        get_filename_component(EXTERNAL_PLATFORM_DIR "${CONFIG_CHIP_EXTERNAL_PLATFORM_DIR}"
                               ABSOLUTE BASE_DIR "${CMAKE_SOURCE_DIR}")
    endif()
    idf_build_get_property(PYTHON PYTHON)
    include("${EXTERNAL_PLATFORM_DIR}/external_platform.cmake")
    configure_file("${CMAKE_CURRENT_BINARY_DIR}/platform/CHIPDeviceBuildConfig.h"
                   "${CMAKE_CURRENT_BINARY_DIR}/gen/include/platform/CHIPDeviceBuildConfig.h" COPYONLY)
    list(APPEND SRC_DIRS_LIST ${EXPLANT_SRC_DIRS_LIST})
    list(APPEND INCLUDE_DIRS_LIST ${EXPLANT_INCLUDE_DIRS_LIST})
    list(APPEND EXCLUDE_SRCS_LIST ${EXPLANT_EXCLUDE_SRCS_LIST})
else()
    list(APPEND _mc_gn_groups esp32)
    set(_mc_platform_dir "${MATTER_SDK_PATH}/src/platform/ESP32")
    list(APPEND INCLUDE_DIRS_LIST "${_mc_platform_dir}" "${_mc_platform_dir}/nimble"
                                  "${_mc_platform_dir}/bluedroid" "${_mc_platform_dir}/route_hook")
endif()

# Native OpenThread endpoints and lwIP endpoints cannot coexist in the IDF build.
if(CONFIG_CHIP_USE_OT_ENDPOINT)
    list(APPEND EXCLUDE_SRCS_LIST
        "${MATTER_SDK_PATH}/src/inet/EndPointStateLwIP.cpp"
        "${MATTER_SDK_PATH}/src/inet/TCPEndPointImplLwIP.cpp"
        "${MATTER_SDK_PATH}/src/inet/UDPEndPointImplLwIP.cpp")
else()
    list(APPEND EXCLUDE_SRCS_LIST
        "${MATTER_SDK_PATH}/src/inet/TCPEndPointImplOpenThread.cpp"
        "${MATTER_SDK_PATH}/src/inet/UDPEndPointImplOpenThread.cpp")
endif()
if(NOT CONFIG_ENABLE_TCP_TRANSPORT)
    list(APPEND EXCLUDE_SRCS_LIST
        "${MATTER_SDK_PATH}/src/inet/TCPEndPoint.cpp"
        "${MATTER_SDK_PATH}/src/inet/TCPEndPointImplLwIP.cpp")
endif()
