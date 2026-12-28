# Resolve sources relative to the selected platform, not this shared file.
set(EXPLANT_INCLUDE_DIRS_LIST "${EXTERNAL_PLATFORM_INCLUDE_DIR}" "${EXTERNAL_PLATFORM_DIR}"
    "${EXTERNAL_PLATFORM_DIR}/nimble" "${EXTERNAL_PLATFORM_DIR}/bluedroid" "${EXTERNAL_PLATFORM_DIR}/route_hook")
set(platform_headers ConfigurationManagerImpl CHIPDevicePlatformEvent ConnectivityManagerImpl
                     BLEManagerImpl KeyValueStoreManagerImpl PlatformManagerImpl)

macro(esp32_sources_if option)
    if(${option})
        list(APPEND platform_sources ${ARGN})
    endif()
endmacro()

macro(esp32_network_sources)
    if(NOT CONFIG_USE_MINIMAL_MDNS)
        list(APPEND platform_sources ESP32DnssdImpl.cpp)
    endif()
    esp32_sources_if(CONFIG_ENABLE_ROUTE_HOOK route_hook/ESP32RouteHook.c route_hook/ESP32RouteTable.c)
endmacro()

function(esp32_configure)
    list(APPEND platform_sources ConfigurationManagerImpl.cpp ConnectivityManagerImpl.cpp
        DiagnosticDataProviderImpl.cpp ESP32Config.cpp ESP32Utils.cpp KeyValueStoreManagerImpl.cpp
        Logging.cpp PlatformManagerImpl.cpp SystemTimeSupport.cpp)
    if(CONFIG_CHIP_MEM_ALLOC_MODE_INTERNAL)
        list(APPEND platform_sources CHIPMem-PlatformInternal.cpp)
    elseif(CONFIG_CHIP_MEM_ALLOC_MODE_EXTERNAL)
        list(APPEND platform_sources CHIPMem-PlatformExternal.cpp)
    else()
        list(APPEND platform_sources CHIPMem-PlatformDefault.cpp)
    endif()
    esp32_sources_if(CONFIG_ENABLE_OTA_REQUESTOR OTAImageProcessorImpl.cpp)
    if(CONFIG_BT_ENABLED AND CONFIG_ENABLE_CHIPOBLE)
        if(CONFIG_BT_NIMBLE_ENABLED)
            list(APPEND platform_sources nimble/BLEManagerImpl.cpp)
            esp32_sources_if(CONFIG_ENABLE_ESP32_BLE_CONTROLLER
                nimble/ChipDeviceScanner.cpp nimble/misc.c nimble/peer.c)
        else()
            list(APPEND platform_sources bluedroid/BLEManagerImpl.cpp)
            esp32_sources_if(CONFIG_ENABLE_ESP32_BLE_CONTROLLER bluedroid/ChipDeviceScanner.cpp)
        endif()
    endif()
    if(NOT CONFIG_USE_MINIMAL_MDNS)
        list(APPEND platform_sources DnssdImpl.cpp)
    endif()
    esp32_sources_if(CONFIG_ENABLE_ESP32_FACTORY_DATA_PROVIDER ESP32FactoryDataProvider.cpp)
    esp32_sources_if(CONFIG_ENABLE_ESP32_DEVICE_INFO_PROVIDER ESP32DeviceInfoProvider.cpp)
    if(CONFIG_ENABLE_MATTER_OVER_THREAD)
        list(APPEND platform_sources OpenthreadLauncher.cpp ThreadStackManagerImpl.cpp)
        set(ot "${CHIP_ROOT}/src/platform/OpenThread")
        list(APPEND SRCS_LIST "${ot}/GenericNetworkCommissioningThreadDriver.cpp" "${ot}/OpenThreadUtils.cpp")
        if(NOT CONFIG_USE_MINIMAL_MDNS)
            list(APPEND SRCS_LIST "${ot}/OpenThreadDnssdImpl.cpp")
        endif()
    endif()
    list(TRANSFORM platform_sources PREPEND "${EXTERNAL_PLATFORM_DIR}/")
    list(APPEND SRCS_LIST "${CHIP_ROOT}/src/platform/SingletonConfigurationManager.cpp" ${platform_sources})
    set(SRCS_LIST "${SRCS_LIST}" PARENT_SCOPE)

    set(device_defines ${ARGN}
        BLE_PLATFORM_CONFIG_INCLUDE=<platform/ESP32_custom/BlePlatformConfig.h>
        CHIP_DEVICE_PLATFORM_CONFIG_INCLUDE=<platform/ESP32_custom/CHIPDevicePlatformConfig.h>
        CHIP_PLATFORM_CONFIG_INCLUDE=<platform/ESP32_custom/CHIPPlatformConfig.h>
        INET_CONFIG_INCLUDE=<platform/ESP32_custom/InetPlatformConfig.h>
        SYSTEM_PLATFORM_CONFIG_INCLUDE=<platform/ESP32_custom/SystemPlatformConfig.h>)
    foreach(header IN LISTS platform_headers)
        string(TOUPPER "${header}" name)
        list(APPEND device_defines "EXTERNAL_${name}_HEADER=<platform/ESP32_custom/${header}.h>")
    endforeach()
    if(CONFIG_APP_PROJECT_VER_FROM_CONFIG)
        set(PROJECT_VER_NUMBER ${CONFIG_DEVICE_SOFTWARE_VERSION_NUMBER})
    elseif(NOT DEFINED PROJECT_VER_NUMBER)
        set(PROJECT_VER_NUMBER 0)
    endif()
    list(APPEND device_defines
        EXTERNAL_ESP32UTILS_HEADER=<platform/ESP32_custom/ESP32Utils.h>
        EXTERNAL_ESP32OTAIMAGEPROCESSORIMPL_HEADER=<platform/ESP32_custom/OTAImageProcessorImpl.h>
        EXTERNAL_ESP32DEVICEINFOPROVIDER_HEADER=<platform/ESP32_custom/ESP32DeviceInfoProvider.h>
        EXTERNAL_ESP32FACTORYDATAPROVIDER_HEADER=<platform/ESP32_custom/ESP32FactoryDataProvider.h>
        EXTERNAL_ESP32SECURECERTDACPROVIDER_HEADER=<platform/ESP32_custom/ESP32SecureCertDACProvider.h>
        EXTERNAL_ESP32SECURECERTDATAPROVIDER_HEADER=<platform/ESP32_custom/ESP32SecureCertDataProvider.h>
        CHIP_CONFIG_SOFTWARE_VERSION_NUMBER=${PROJECT_VER_NUMBER} CHIP_DEVICE_CONFIG_MAX_DISCOVERED_IP_ADDRESSES=5)
    if(CONFIG_ENABLE_OTA_REQUESTOR)
        list(APPEND device_defines CHIP_DEVICE_CONFIG_ENABLE_OTA_REQUESTOR=1)
    endif()
    set(device_header_dir platform)
    set(device_header CHIPDeviceBuildConfig.h)
    managed_component_write_header(device "${CMAKE_CURRENT_BINARY_DIR}"
        "${EXTERNAL_PLATFORM_DIR}:gen_custom_buildconfig" "${PYTHON}")
endfunction()
