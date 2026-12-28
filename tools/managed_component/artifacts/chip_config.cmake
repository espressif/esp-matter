# Generated from upstream GN declarations. Do not edit.
# SDK-configurable values remain runtime inputs; the ESP32 profile is immutable.
function(managed_component_assert_profile)
  if(DEFINED MC_GN_chip_ble_project_config_include AND NOT "${MC_GN_chip_ble_project_config_include}" STREQUAL "")
    message(FATAL_ERROR "chip_ble_project_config_include is fixed by the published ESP32 GN profile")
  endif()
  if(DEFINED MC_GN_chip_config_memory_management AND NOT "${MC_GN_chip_config_memory_management}" STREQUAL "platform")
    message(FATAL_ERROR "chip_config_memory_management is fixed by the published ESP32 GN profile")
  endif()
  if(DEFINED MC_GN_chip_inet_config_enable_udp_endpoint AND NOT "${MC_GN_chip_inet_config_enable_udp_endpoint}" STREQUAL "true")
    message(FATAL_ERROR "chip_inet_config_enable_udp_endpoint is fixed by the published ESP32 GN profile")
  endif()
  if(DEFINED MC_GN_custom_toolchain AND NOT "${MC_GN_custom_toolchain}" STREQUAL "//third_party/connectedhomeip/config/esp32/toolchain:esp32")
    message(FATAL_ERROR "custom_toolchain is fixed by the published ESP32 GN profile")
  endif()
  if(DEFINED MC_GN_lwip_platform AND NOT "${MC_GN_lwip_platform}" STREQUAL "external")
    message(FATAL_ERROR "lwip_platform is fixed by the published ESP32 GN profile")
  endif()
  if(DEFINED MC_GN_mbedtls_target AND NOT "${MC_GN_mbedtls_target}" STREQUAL "//mbedtls:mbedtls")
    message(FATAL_ERROR "mbedtls_target is fixed by the published ESP32 GN profile")
  endif()
  if(DEFINED MC_GN_target_cpu AND NOT "${MC_GN_target_cpu}" STREQUAL "esp32")
    message(FATAL_ERROR "target_cpu is fixed by the published ESP32 GN profile")
  endif()
  if(DEFINED MC_GN_target_os AND NOT "${MC_GN_target_os}" STREQUAL "freertos")
    message(FATAL_ERROR "target_os is fixed by the published ESP32 GN profile")
  endif()
  if(DEFINED MC_GN_chip_device_platform)
    set(_mc_allowed "esp32" "external" )
    if(NOT "${MC_GN_chip_device_platform}" IN_LIST _mc_allowed)
      message(FATAL_ERROR "chip_device_platform is outside the SDK bridge's published argument domain")
    endif()
  endif()
  if(DEFINED MC_GN_pw_assert_BACKEND)
    set(_mc_allowed "//third_party/connectedhomeip/third_party/pigweed/repo/pw_assert_log" "//third_party/connectedhomeip/third_party/pigweed/repo/pw_assert_log:check_backend" )
    if(NOT "${MC_GN_pw_assert_BACKEND}" IN_LIST _mc_allowed)
      message(FATAL_ERROR "pw_assert_BACKEND is outside the SDK bridge's published argument domain")
    endif()
  endif()
  if(DEFINED MC_GN_pw_log_BACKEND)
    set(_mc_allowed "//third_party/connectedhomeip/third_party/pigweed/repo/pw_log_basic" )
    if(NOT "${MC_GN_pw_log_BACKEND}" IN_LIST _mc_allowed)
      message(FATAL_ERROR "pw_log_BACKEND is outside the SDK bridge's published argument domain")
    endif()
  endif()
  if(DEFINED MC_GN_pw_sys_io_BACKEND)
    set(_mc_allowed "//third_party/connectedhomeip/examples/platform/esp32/pw_sys_io:pw_sys_io_esp32" "//third_party/connectedhomeip/third_party/pigweed/repo/pw_sys_io_stdio" )
    if(NOT "${MC_GN_pw_sys_io_BACKEND}" IN_LIST _mc_allowed)
      message(FATAL_ERROR "pw_sys_io_BACKEND is outside the SDK bridge's published argument domain")
    endif()
  endif()
endfunction()
function(_managed_component_require_defined variable reason)
  if(NOT DEFINED ${variable})
    message(FATAL_ERROR "${reason}")
  endif()
endfunction()

function(_managed_component_require_list_item value origin)
  if("${value}" STREQUAL "")
    message(FATAL_ERROR "${origin}: Empty string list elements are unsupported")
  endif()
endfunction()

function(_managed_component_check_input name kind)
  set(variable "MC_GN_${name}")
  if(NOT DEFINED ${variable})
    message(FATAL_ERROR "Required generated input: ${variable} (${kind})")
  endif()
  set(value "${${variable}}")
  if(kind STREQUAL "bool")
    if(NOT value MATCHES "^(true|false)$")
      message(FATAL_ERROR "Invalid bool input: ${variable}")
    endif()
  elseif(kind STREQUAL "int")
    if(NOT value MATCHES "^(0|-?[1-9][0-9]*)$")
      message(FATAL_ERROR "Invalid int input: ${variable}")
    endif()
    string(REGEX REPLACE "^-" "" magnitude "${value}")
    string(LENGTH "${magnitude}" digits)
    if(value MATCHES "^-")
      set(limit "9223372036854775808")
    else()
      set(limit "9223372036854775807")
    endif()
    if(digits GREATER 19 OR (digits EQUAL 19 AND "${magnitude}" STRGREATER "${limit}"))
      message(FATAL_ERROR "Integer outside GN int64 range: ${variable}")
    endif()
  elseif(kind STREQUAL "string")
    if(value MATCHES "[;\n\r]")
      message(FATAL_ERROR "Unsupported string input: ${variable}")
    endif()
  elseif(NOT kind STREQUAL "list")
    message(FATAL_ERROR "Unsupported generated input type: ${kind}")
  endif()
endfunction()

function(_managed_component_check_inputs kind)
  foreach(name IN LISTS ARGN)
    _managed_component_check_input("${name}" "${kind}")
  endforeach()
endfunction()
function(_managed_component_compare_values left right operator output)
  set(_mc_comparison "!=")
  if("${left}" STREQUAL "${right}")
    set(_mc_comparison "==")
  endif()
  set(${output} false PARENT_SCOPE)
  if("${operator}" STREQUAL "${_mc_comparison}")
    set(${output} true PARENT_SCOPE)
  endif()
endfunction()

# Validate the GN invocation before running its bundled generator.
function(managed_component_write_action prefix root_directory resource_file script_label source_directory header python)
  set(_mc_script "${${prefix}_script}")
  if(_mc_script MATCHES "^//")
    string(SUBSTRING "${_mc_script}" 2 -1 _mc_script)
  else()
    set(_mc_script "${source_directory}/${_mc_script}")
  endif()
  get_filename_component(_mc_script "/${_mc_script}" ABSOLUTE)
  string(SUBSTRING "${_mc_script}" 1 -1 _mc_script)
  string(SUBSTRING "${script_label}" 2 -1 _mc_expected_script)
  if(NOT _mc_script STREQUAL _mc_expected_script)
    message(FATAL_ERROR "GN action selected an uncopied generator: ${_mc_script}")
  endif()
  set(_mc_expected "${root_directory}/gen/include/${header}")
  if(NOT "${${prefix}_outputs}" STREQUAL "${_mc_expected}")
    message(FATAL_ERROR "GN header action changed its output path: ${${prefix}_outputs}")
  endif()
  get_filename_component(_mc_directory "${_mc_expected}" DIRECTORY)
  file(MAKE_DIRECTORY "${_mc_directory}")
  set(_mc_staged_root "${root_directory}/.managed-component-actions")
  set(_mc_staged "${_mc_staged_root}/gen/include/${header}")
  get_filename_component(_mc_staged_parent "${_mc_staged}" DIRECTORY)
  file(MAKE_DIRECTORY "${_mc_staged_parent}")
  set(_mc_args "")
  set(_mc_output_argument FALSE)
  foreach(_mc_arg IN LISTS ${prefix}_args)
    set(_mc_arg_value "${_mc_arg}")
    set(_mc_arg_prefix "")
    if(_mc_arg MATCHES "^(--[^=]+=)(.*)$")
      set(_mc_arg_prefix "${CMAKE_MATCH_1}")
      set(_mc_arg_value "${CMAKE_MATCH_2}")
    endif()
    if(_mc_arg_value STREQUAL _mc_expected OR _mc_arg_value STREQUAL "gen/include/${header}")
      list(APPEND _mc_args "${_mc_arg_prefix}${_mc_staged}")
      set(_mc_output_argument TRUE)
    elseif(_mc_arg_value STREQUAL "gen/include" OR _mc_arg_value STREQUAL "${root_directory}/gen/include")
      list(APPEND _mc_args "${_mc_arg_prefix}${_mc_staged_root}/gen/include")
      set(_mc_output_argument TRUE)
    else()
      list(APPEND _mc_args "${_mc_arg}")
    endif()
  endforeach()
  if(NOT _mc_output_argument)
    message(FATAL_ERROR "Header action has no explicit output argument: ${script_label}")
  endif()
  execute_process(COMMAND "${python}" "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/${resource_file}" ${_mc_args}
    WORKING_DIRECTORY "${root_directory}" RESULT_VARIABLE _mc_result ERROR_VARIABLE _mc_error)
  if(NOT _mc_result STREQUAL "0" OR NOT EXISTS "${_mc_staged}")
    message(FATAL_ERROR "Upstream header action failed: ${_mc_error}")
  endif()
  configure_file("${_mc_staged}" "${_mc_expected}" COPYONLY)
  file(REMOVE "${_mc_staged}")
endfunction()
# Macros keep defaults and overrides in the resolver scope, including exports.
macro(_managed_component_check_override name kind)
  if(DEFINED MC_GN_${name})
    _managed_component_check_input("${name}" "${kind}")
  endif()
endmacro()

macro(_managed_component_capture_override name)
  if(DEFINED MC_GN_${name})
    set(_mc_override_${name} "${MC_GN_${name}}")
  endif()
endmacro()

macro(_managed_component_begin_defaults)
  foreach(_mc_name ${ARGN})
    unset(_mc_default_${_mc_name})
  endforeach()
endmacro()

macro(_managed_component_finish_defaults)
  foreach(_mc_name ${ARGN})
    if(NOT DEFINED _mc_default_${_mc_name})
      message(FATAL_ERROR "Undefined GN default: ${_mc_name}")
    endif()
    if(DEFINED _mc_override_${_mc_name})
      set(_mc_resolved_${_mc_name} "${_mc_override_${_mc_name}}")
    else()
      set(_mc_resolved_${_mc_name} "${_mc_default_${_mc_name}}")
    endif()
  endforeach()
endmacro()

macro(_managed_component_export_argument name)
  if(NOT DEFINED _mc_resolved_${name})
    message(FATAL_ERROR "Unresolved GN argument: ${name}")
  endif()
  set(MC_GN_${name} "${_mc_resolved_${name}}" PARENT_SCOPE)
endmacro()

function(managed_component_resolve_args)
  set(
    _mc_arguments_bool "chip_automation_logging" "chip_bt_bluedroid_enabled"
    "chip_bt_nimble_enabled" "chip_build_controller"
    "chip_build_controller_dynamic_server" "chip_build_example_creds" "chip_build_tests"
    "chip_build_tests_googletest" "chip_build_tools"
    "chip_config_cancelable_has_info_string_field" "chip_config_enable_arg_parser"
    "chip_config_memory_debug_checks" "chip_config_memory_debug_dmalloc"
    "chip_config_minmdns_dynamic_operational_responder_list"
    "chip_config_network_layer_ble" "chip_config_short_error_str"
    "chip_crypto_psa_aead_single_part" "chip_crypto_psa_spake2p"
    "chip_data_model_extra_logging" "chip_detail_logging"
    "chip_device_config_enable_dynamic_mrp_config"
    "chip_device_config_enable_joint_fabric" "chip_device_config_enable_wifipaf"
    "chip_device_config_run_as_root" "chip_device_config_thread_ftd"
    "chip_disable_platform_kvs" "chip_enable_access_restrictions"
    "chip_enable_additional_data_advertising" "chip_enable_ble"
    "chip_enable_ble_controller" "chip_enable_busy_handling_for_operational_session_setup"
    "chip_enable_codegen_integration_lookup_errors" "chip_enable_ethernet"
    "chip_enable_icd_checkin" "chip_enable_icd_checkin_on_report_timeout"
    "chip_enable_icd_defer_activemode_thread_attach" "chip_enable_icd_dsls"
    "chip_enable_icd_lit" "chip_enable_icd_server"
    "chip_enable_icd_user_active_mode_trigger" "chip_enable_mrp_analytics"
    "chip_enable_nfc_based_commissioning" "chip_enable_nfc_onboarding_payload"
    "chip_enable_openthread" "chip_enable_ota_requestor" "chip_enable_read_client"
    "chip_enable_rotating_device_id" "chip_enable_route_hook"
    "chip_enable_sending_batch_commands" "chip_enable_session_resumption"
    "chip_enable_thread_safety_checks" "chip_enable_transport_pw_trace"
    "chip_enable_transport_trace" "chip_enable_wifi" "chip_error_logging"
    "chip_exchange_node_id_logging" "chip_external_mbedtls"
    "chip_icd_report_on_active_mode" "chip_im_force_fabric_quota_check"
    "chip_im_static_global_interaction_model_engine" "chip_inet_config_enable_ipv4"
    "chip_inet_config_enable_tcp_endpoint" "chip_logging" "chip_mdns_minimal"
    "chip_mdns_platform" "chip_minmdns_high_verbosity" "chip_openthread_border_router"
    "chip_openthread_ftd" "chip_persist_subscriptions" "chip_progress_logging"
    "chip_pw_tokenizer_logging" "chip_subscription_timeout_resumption"
    "chip_support_commissioning_in_controller" "chip_system_config_provide_statistics"
    "chip_system_config_use_dispatch" "chip_system_config_use_libev"
    "chip_system_config_use_lwip" "chip_system_config_use_network_framework"
    "chip_system_config_use_openthread_inet_endpoints" "chip_system_config_use_sockets"
    "chip_target_is_big_endian" "chip_terms_and_conditions_required"
    "chip_tlv_validate_char_string_on_read" "chip_tlv_validate_char_string_on_write"
    "chip_use_device_info_provider" "chip_use_esp32_ecdsa_peripheral"
    "chip_use_factory_data_provider" "chip_use_secure_cert_dac_provider"
    "chip_use_transitional_commissionable_data_provider"
    "chip_use_transitional_device_instance_info_provider" "chip_with_lwip"
    "chip_with_nlfaultinjection" "chip_with_trusty_os" "enable_im_pretty_print" "is_clang"
    "is_debug" "matter_enable_recommended" "matter_enable_tracing_support"
    "update_last_known_good_time"
  )
  foreach(_mc_argument IN LISTS _mc_arguments_bool)
    _managed_component_check_override("${_mc_argument}" "bool")
  endforeach()
  set(
    _mc_arguments_int "chip_access_control_policy_logging_verbosity"
    "chip_config_minmdns_max_parallel_resolves"
    "chip_device_config_thread_network_endpoint_id" "chip_log_message_max_size"
    "chip_max_discovered_ip_addresses" "chip_version_major" "chip_version_minor"
    "chip_version_patch" "icd_max_notification_subscribers"
    "non_spec_compliant_ota_action_delay_floor" "time_sync_enable_tsc_feature"
  )
  foreach(_mc_argument IN LISTS _mc_arguments_int)
    _managed_component_check_override("${_mc_argument}" "int")
  endforeach()
  set(
    _mc_arguments_string "chip_address_resolve_strategy"
    "chip_ble_platform_config_include" "chip_crypto" "chip_crypto_keystore"
    "chip_device_config_device_hardware_version_string"
    "chip_device_config_device_product_id" "chip_device_config_device_product_name"
    "chip_device_config_device_serial_number" "chip_device_config_device_software_version"
    "chip_device_config_device_software_version_string"
    "chip_device_config_device_vendor_id" "chip_device_config_device_vendor_name"
    "chip_device_config_firmware_build_date" "chip_device_config_firmware_build_time"
    "chip_device_platform" "chip_device_platform_config_include"
    "chip_device_project_config_include" "chip_inet_platform_config_include"
    "chip_inet_project_config_include" "chip_mdns" "chip_memory_alloc_mode"
    "chip_platform_config_include" "chip_platform_target" "chip_project_config_include"
    "chip_root" "chip_shell_platform" "chip_stack_lock_tracking"
    "chip_system_config_clock" "chip_system_config_event_loop" "chip_system_config_inet"
    "chip_system_config_locking" "chip_system_layer_impl_config_file"
    "chip_system_platform_config_include" "chip_system_project_config_include"
    "chip_target_style" "chip_version_extra" "current_os"
  )
  foreach(_mc_argument IN LISTS _mc_arguments_string)
    _managed_component_check_override("${_mc_argument}" "string")
  endforeach()
  set(_mc_arguments ${_mc_arguments_bool} ${_mc_arguments_int} ${_mc_arguments_string})
  # //.gn default_args:18
  set(_mc_override_chip_device_platform "esp32")
  set(_mc_override_chip_project_config_include "")
  set(_mc_override_chip_system_project_config_include "")
  foreach(_mc_argument IN LISTS _mc_arguments)
    _managed_component_capture_override("${_mc_argument}")
  endforeach()
  if(DEFINED _mc_override_current_os)
  set(_mc_resolved_current_os "${_mc_override_current_os}")
  else()
  set(_mc_resolved_current_os "")
  endif()
  # //build_overrides/chip.gni:15
  _managed_component_begin_defaults("chip_root")
  # //build_overrides/chip.gni:17
  set(_mc_default_chip_root "//third_party/connectedhomeip")
  _managed_component_finish_defaults("chip_root")
  # //third_party/connectedhomeip/build/chip/chip_version.gni:17
  _managed_component_begin_defaults(
    "chip_version_extra" "chip_version_major" "chip_version_minor" "chip_version_patch"
  )
  # //third_party/connectedhomeip/build/chip/chip_version.gni:19
  set(_mc_default_chip_version_major "0")
  set(_mc_default_chip_version_minor "0")
  set(_mc_default_chip_version_patch "0")
  set(_mc_default_chip_version_extra "")
  _managed_component_finish_defaults(
    "chip_version_extra" "chip_version_major" "chip_version_minor" "chip_version_patch"
  )
  # //third_party/connectedhomeip/build/config/BUILDCONFIG.gn:31
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/build/config/BUILDCONFIG.gn: undefined GN binding current_os")
  if("${_mc_resolved_current_os}" STREQUAL "")
  # //third_party/connectedhomeip/build/config/BUILDCONFIG.gn:32
  set(_mc_resolved_current_os "freertos")
  endif()
  # //third_party/connectedhomeip/build/chip/tests.gni:26
  _managed_component_begin_defaults("chip_build_tests" "chip_build_tests_googletest")
  # //third_party/connectedhomeip/build/chip/tests.gni:28
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/build/chip/tests.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "freertos" "!=" _mc_default_chip_build_tests)
  set(_mc_default_chip_build_tests_googletest "false")
  _managed_component_finish_defaults("chip_build_tests" "chip_build_tests_googletest")
  # //third_party/connectedhomeip/build/chip/tools.gni:17
  _managed_component_begin_defaults("chip_build_tools")
  # //third_party/connectedhomeip/build/chip/tools.gni:19
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/build/chip/tools.gni: undefined GN binding current_os")
  set(_mc_value_1 false)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "freertos"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/build/chip/tools.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "!=" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 false)
  if("${_mc_value_1}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/build/chip/tools.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "zephyr" "!=" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_default_chip_build_tools false)
  if("${_mc_value_3}" STREQUAL "true")
  set(_mc_default_chip_build_tools "true")
  endif()
  _managed_component_finish_defaults("chip_build_tools")
  # //third_party/connectedhomeip/build/chip/tests.gni:57
  _managed_component_begin_defaults("chip_with_nlfaultinjection")
  # //third_party/connectedhomeip/build/chip/tests.gni:59
  _managed_component_require_defined("_mc_resolved_chip_build_tests" "//third_party/connectedhomeip/build/chip/tests.gni: undefined GN binding chip_build_tests")
  set(_mc_default_chip_with_nlfaultinjection true)
  if(NOT ("${_mc_resolved_chip_build_tests}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_build_tools" "//third_party/connectedhomeip/build/chip/tests.gni: undefined GN binding chip_build_tools")
  set(_mc_default_chip_with_nlfaultinjection "${_mc_resolved_chip_build_tools}")
  endif()
  _managed_component_finish_defaults("chip_with_nlfaultinjection")
  # //third_party/connectedhomeip/build/config/BUILDCONFIG.gn:15
  _managed_component_begin_defaults("is_debug")
  # //third_party/connectedhomeip/build/config/BUILDCONFIG.gn:17
  set(_mc_default_is_debug "true")
  _managed_component_finish_defaults("is_debug")
  # //third_party/connectedhomeip/build/config/compiler/compiler.gni:15
  _managed_component_begin_defaults("is_clang")
  # //third_party/connectedhomeip/build/config/compiler/compiler.gni:17
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/build/config/compiler/compiler.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "==" _mc_default_is_clang)
  _managed_component_finish_defaults("is_clang")
  # //third_party/connectedhomeip/config/recommended.gni:15
  _managed_component_begin_defaults("matter_enable_recommended")
  # //third_party/connectedhomeip/config/recommended.gni:30
  set(_mc_default_matter_enable_recommended "true")
  _managed_component_finish_defaults("matter_enable_recommended")
  # //third_party/connectedhomeip/src/access/access.gni:15
  _managed_component_begin_defaults("chip_enable_access_restrictions")
  # //third_party/connectedhomeip/src/access/access.gni:17
  set(_mc_default_chip_enable_access_restrictions "false")
  _managed_component_finish_defaults("chip_enable_access_restrictions")
  # //third_party/connectedhomeip/src/app/BUILD.gn:22
  _managed_component_begin_defaults(
    "chip_access_control_policy_logging_verbosity" "chip_enable_session_resumption"
    "chip_im_force_fabric_quota_check" "chip_im_static_global_interaction_model_engine"
    "enable_im_pretty_print" "non_spec_compliant_ota_action_delay_floor"
    "time_sync_enable_tsc_feature"
  )
  # //third_party/connectedhomeip/src/app/BUILD.gn:24
  _managed_component_require_defined("_mc_resolved_is_debug" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding is_debug")
  set(_mc_default_enable_im_pretty_print false)
  if("${_mc_resolved_is_debug}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_default_enable_im_pretty_print "${_mc_value_5}")
  endif()
  set(_mc_default_chip_access_control_policy_logging_verbosity "0")
  _managed_component_require_defined("_mc_resolved_is_debug" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding is_debug")
  set(_mc_value_7 false)
  if("${_mc_resolved_is_debug}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  set(_mc_value_8 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_9)
  set(_mc_value_8 "${_mc_value_9}")
  endif()
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  if("${_mc_value_7}" STREQUAL "true")
  # //third_party/connectedhomeip/src/app/BUILD.gn:36
  set(_mc_default_chip_access_control_policy_logging_verbosity "2")
  endif()
  set(_mc_default_chip_enable_session_resumption "true")
  set(_mc_default_chip_im_force_fabric_quota_check "false")
  set(_mc_default_non_spec_compliant_ota_action_delay_floor "-1")
  set(_mc_default_time_sync_enable_tsc_feature "1")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  set(_mc_value_10 false)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "!=" _mc_value_11)
  set(_mc_value_10 "${_mc_value_11}")
  endif()
  set(_mc_value_12 false)
  if("${_mc_value_10}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "!=" _mc_value_13)
  set(_mc_value_12 "${_mc_value_13}")
  endif()
  set(_mc_default_chip_im_static_global_interaction_model_engine false)
  if("${_mc_value_12}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "!=" _mc_value_14)
  set(_mc_default_chip_im_static_global_interaction_model_engine "${_mc_value_14}")
  endif()
  _managed_component_finish_defaults(
    "chip_access_control_policy_logging_verbosity" "chip_enable_session_resumption"
    "chip_im_force_fabric_quota_check" "chip_im_static_global_interaction_model_engine"
    "enable_im_pretty_print" "non_spec_compliant_ota_action_delay_floor"
    "time_sync_enable_tsc_feature"
  )
  # //third_party/connectedhomeip/src/app/common_flags.gni:18
  _managed_component_begin_defaults(
    "chip_build_controller_dynamic_server" "chip_data_model_extra_logging"
    "chip_enable_busy_handling_for_operational_session_setup" "chip_enable_read_client"
    "chip_terms_and_conditions_required"
  )
  # //third_party/connectedhomeip/src/app/common_flags.gni:21
  set(_mc_default_chip_enable_read_client "true")
  set(_mc_default_chip_build_controller_dynamic_server "false")
  set(_mc_default_chip_enable_busy_handling_for_operational_session_setup "true")
  set(_mc_default_chip_terms_and_conditions_required "false")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/common_flags.gni: undefined GN binding current_os")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/common_flags.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/common_flags.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_default_chip_data_model_extra_logging true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/app/common_flags.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "==" _mc_value_5)
  set(_mc_default_chip_data_model_extra_logging "${_mc_value_5}")
  endif()
  _managed_component_finish_defaults(
    "chip_build_controller_dynamic_server" "chip_data_model_extra_logging"
    "chip_enable_busy_handling_for_operational_session_setup" "chip_enable_read_client"
    "chip_terms_and_conditions_required"
  )
  # //third_party/connectedhomeip/src/app/icd/icd.gni:15
  _managed_component_begin_defaults(
    "chip_enable_icd_checkin_on_report_timeout"
    "chip_enable_icd_defer_activemode_thread_attach" "chip_enable_icd_dsls"
    "chip_enable_icd_lit" "chip_enable_icd_server" "chip_icd_report_on_active_mode"
    "icd_max_notification_subscribers"
  )
  # //third_party/connectedhomeip/src/app/icd/icd.gni:17
  set(_mc_default_chip_enable_icd_server "false")
  set(_mc_default_chip_enable_icd_checkin_on_report_timeout "true")
  set(_mc_default_chip_enable_icd_lit "false")
  set(_mc_default_chip_icd_report_on_active_mode "false")
  set(_mc_default_icd_max_notification_subscribers "1")
  set(_mc_default_chip_enable_icd_dsls "false")
  set(_mc_default_chip_enable_icd_defer_activemode_thread_attach "true")
  _managed_component_finish_defaults(
    "chip_enable_icd_checkin_on_report_timeout"
    "chip_enable_icd_defer_activemode_thread_attach" "chip_enable_icd_dsls"
    "chip_enable_icd_lit" "chip_enable_icd_server" "chip_icd_report_on_active_mode"
    "icd_max_notification_subscribers"
  )
  # //third_party/connectedhomeip/src/app/icd/icd.gni:37
  _managed_component_begin_defaults(
    "chip_enable_icd_checkin" "chip_enable_icd_user_active_mode_trigger"
  )
  # //third_party/connectedhomeip/src/app/icd/icd.gni:38
  _managed_component_require_defined("_mc_resolved_chip_enable_icd_lit" "//third_party/connectedhomeip/src/app/icd/icd.gni: undefined GN binding chip_enable_icd_lit")
  set(_mc_default_chip_enable_icd_checkin "${_mc_resolved_chip_enable_icd_lit}")
  _managed_component_require_defined("_mc_resolved_chip_enable_icd_lit" "//third_party/connectedhomeip/src/app/icd/icd.gni: undefined GN binding chip_enable_icd_lit")
  set(_mc_default_chip_enable_icd_user_active_mode_trigger "${_mc_resolved_chip_enable_icd_lit}")
  _managed_component_finish_defaults(
    "chip_enable_icd_checkin" "chip_enable_icd_user_active_mode_trigger"
  )
  # //third_party/connectedhomeip/src/ble/ble.gni:15
  _managed_component_begin_defaults("chip_config_network_layer_ble")
  # //third_party/connectedhomeip/src/ble/ble.gni:17
  set(_mc_default_chip_config_network_layer_ble "true")
  _managed_component_finish_defaults("chip_config_network_layer_ble")
  # //third_party/connectedhomeip/src/controller/flags.gni:17
  _managed_component_begin_defaults("chip_support_commissioning_in_controller")
  # //third_party/connectedhomeip/src/controller/flags.gni:19
  set(_mc_default_chip_support_commissioning_in_controller "true")
  _managed_component_finish_defaults("chip_support_commissioning_in_controller")
  # //third_party/connectedhomeip/src/credentials/BUILD.gn:22
  _managed_component_begin_defaults(
    "chip_build_example_creds" "update_last_known_good_time"
  )
  # //third_party/connectedhomeip/src/credentials/BUILD.gn:23
  set(_mc_default_chip_build_example_creds "true")
  set(_mc_default_update_last_known_good_time "false")
  _managed_component_finish_defaults(
    "chip_build_example_creds" "update_last_known_good_time"
  )
  # //third_party/connectedhomeip/src/crypto/crypto.gni:15
  _managed_component_begin_defaults(
    "chip_crypto" "chip_crypto_keystore" "chip_crypto_psa_aead_single_part"
    "chip_crypto_psa_spake2p" "chip_external_mbedtls" "chip_with_trusty_os"
  )
  # //third_party/connectedhomeip/src/crypto/crypto.gni:17
  set(_mc_default_chip_crypto "")
  set(_mc_default_chip_external_mbedtls "false")
  set(_mc_default_chip_crypto_psa_spake2p "false")
  set(_mc_default_chip_crypto_psa_aead_single_part "false")
  set(_mc_default_chip_crypto_keystore "")
  set(_mc_default_chip_with_trusty_os "false")
  _managed_component_finish_defaults(
    "chip_crypto" "chip_crypto_keystore" "chip_crypto_psa_aead_single_part"
    "chip_crypto_psa_spake2p" "chip_external_mbedtls" "chip_with_trusty_os"
  )
  # //third_party/connectedhomeip/src/crypto/crypto.gni:40
  _managed_component_require_defined("_mc_resolved_chip_external_mbedtls" "//third_party/connectedhomeip/src/crypto/crypto.gni: undefined GN binding chip_external_mbedtls")
  set(_mc_value_1 true)
  if(NOT (NOT ("${_mc_resolved_chip_external_mbedtls}" STREQUAL "true")))
  _managed_component_require_defined("_mc_resolved_chip_crypto" "//third_party/connectedhomeip/src/crypto/crypto.gni: undefined GN binding chip_crypto")
  _managed_component_compare_values("${_mc_resolved_chip_crypto}" "mbedtls" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_crypto" "//third_party/connectedhomeip/src/crypto/crypto.gni: undefined GN binding chip_crypto")
  _managed_component_compare_values("${_mc_resolved_chip_crypto}" "psa" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/crypto/crypto.gni:40: upstream GN assertion failed")
  endif()
  # //third_party/connectedhomeip/src/crypto/crypto.gni:44
  _managed_component_require_defined("_mc_resolved_chip_crypto_psa_spake2p" "//third_party/connectedhomeip/src/crypto/crypto.gni: undefined GN binding chip_crypto_psa_spake2p")
  set(_mc_value_1 true)
  if(NOT (NOT ("${_mc_resolved_chip_crypto_psa_spake2p}" STREQUAL "true")))
  _managed_component_require_defined("_mc_resolved_chip_crypto" "//third_party/connectedhomeip/src/crypto/crypto.gni: undefined GN binding chip_crypto")
  _managed_component_compare_values("${_mc_resolved_chip_crypto}" "psa" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/crypto/crypto.gni:44: upstream GN assertion failed")
  endif()
  # //third_party/connectedhomeip/src/data-model-providers/codegen/BUILD.gn:16
  _managed_component_begin_defaults("chip_enable_codegen_integration_lookup_errors")
  # //third_party/connectedhomeip/src/data-model-providers/codegen/BUILD.gn:22
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/data-model-providers/codegen/BUILD.gn: undefined GN binding current_os")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/data-model-providers/codegen/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/data-model-providers/codegen/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_default_chip_enable_codegen_integration_lookup_errors true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/data-model-providers/codegen/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "==" _mc_value_5)
  set(_mc_default_chip_enable_codegen_integration_lookup_errors "${_mc_value_5}")
  endif()
  _managed_component_finish_defaults("chip_enable_codegen_integration_lookup_errors")
  # //third_party/connectedhomeip/src/inet/BUILD.gn:38
  _managed_component_begin_defaults("chip_inet_project_config_include")
  # //third_party/connectedhomeip/src/inet/BUILD.gn:40
  set(_mc_default_chip_inet_project_config_include "")
  _managed_component_finish_defaults("chip_inet_project_config_include")
  # //third_party/connectedhomeip/src/lwip/lwip.gni:15
  _managed_component_begin_defaults("chip_with_lwip")
  # //third_party/connectedhomeip/src/lwip/lwip.gni:17
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lwip/lwip.gni: undefined GN binding current_os")
  set(_mc_value_1 false)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "zephyr"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lwip/lwip.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "!=" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_default_chip_with_lwip false)
  if("${_mc_value_1}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lwip/lwip.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "!=" _mc_value_3)
  set(_mc_default_chip_with_lwip "${_mc_value_3}")
  endif()
  _managed_component_finish_defaults("chip_with_lwip")
  # //third_party/connectedhomeip/src/system/system.gni:19
  _managed_component_begin_defaults(
    "chip_system_config_clock" "chip_system_config_locking"
    "chip_system_config_provide_statistics" "chip_system_config_use_lwip"
    "chip_system_config_use_network_framework"
    "chip_system_config_use_openthread_inet_endpoints"
  )
  # //third_party/connectedhomeip/src/system/system.gni:21
  _managed_component_require_defined("_mc_resolved_chip_with_lwip" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_with_lwip")
  set(_mc_default_chip_system_config_use_lwip false)
  if("${_mc_resolved_chip_with_lwip}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "freertos" "==" _mc_value_1)
  set(_mc_default_chip_system_config_use_lwip "${_mc_value_1}")
  endif()
  set(_mc_default_chip_system_config_use_network_framework "false")
  set(_mc_default_chip_system_config_locking "")
  set(_mc_default_chip_system_config_clock "clock_gettime")
  set(_mc_default_chip_system_config_provide_statistics "true")
  set(_mc_default_chip_system_config_use_openthread_inet_endpoints "false")
  _managed_component_finish_defaults(
    "chip_system_config_clock" "chip_system_config_locking"
    "chip_system_config_provide_statistics" "chip_system_config_use_lwip"
    "chip_system_config_use_network_framework"
    "chip_system_config_use_openthread_inet_endpoints"
  )
  # //third_party/connectedhomeip/src/inet/inet.gni:19
  _managed_component_begin_defaults(
    "chip_inet_config_enable_ipv4" "chip_inet_config_enable_tcp_endpoint"
    "chip_system_config_inet"
  )
  # //third_party/connectedhomeip/src/inet/inet.gni:21
  set(_mc_default_chip_inet_config_enable_ipv4 "true")
  set(_mc_default_chip_inet_config_enable_tcp_endpoint "true")
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_network_framework" "//third_party/connectedhomeip/src/inet/inet.gni: undefined GN binding chip_system_config_use_network_framework")
  if("${_mc_resolved_chip_system_config_use_network_framework}" STREQUAL "true")
  # //third_party/connectedhomeip/src/inet/inet.gni:31
  set(_mc_default_chip_inet_config_enable_tcp_endpoint "false")
  endif()
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_openthread_inet_endpoints" "//third_party/connectedhomeip/src/inet/inet.gni: undefined GN binding chip_system_config_use_openthread_inet_endpoints")
  if("${_mc_resolved_chip_system_config_use_openthread_inet_endpoints}" STREQUAL "true")
  # //third_party/connectedhomeip/src/inet/inet.gni:36
  set(_mc_default_chip_system_config_inet "OpenThread")
  else()
  # //third_party/connectedhomeip/src/inet/inet.gni:37
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_lwip" "//third_party/connectedhomeip/src/inet/inet.gni: undefined GN binding chip_system_config_use_lwip")
  if("${_mc_resolved_chip_system_config_use_lwip}" STREQUAL "true")
  # //third_party/connectedhomeip/src/inet/inet.gni:38
  set(_mc_default_chip_system_config_inet "LwIP")
  else()
  # //third_party/connectedhomeip/src/inet/inet.gni:39
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_network_framework" "//third_party/connectedhomeip/src/inet/inet.gni: undefined GN binding chip_system_config_use_network_framework")
  if("${_mc_resolved_chip_system_config_use_network_framework}" STREQUAL "true")
  # //third_party/connectedhomeip/src/inet/inet.gni:40
  set(_mc_default_chip_system_config_inet "NetworkFramework")
  else()
  # //third_party/connectedhomeip/src/inet/inet.gni:42
  set(_mc_default_chip_system_config_inet "Sockets")
  endif()
  endif()
  endif()
  _managed_component_finish_defaults(
    "chip_inet_config_enable_ipv4" "chip_inet_config_enable_tcp_endpoint"
    "chip_system_config_inet"
  )
  # //third_party/connectedhomeip/src/lib/address_resolve/address_resolve.gni:15
  _managed_component_begin_defaults("chip_address_resolve_strategy")
  # //third_party/connectedhomeip/src/lib/address_resolve/address_resolve.gni:23
  set(_mc_default_chip_address_resolve_strategy "default")
  _managed_component_finish_defaults("chip_address_resolve_strategy")
  # //third_party/connectedhomeip/src/lib/core/core.gni:18
  _managed_component_begin_defaults("chip_logging")
  # //third_party/connectedhomeip/src/lib/core/core.gni:20
  set(_mc_default_chip_logging "true")
  _managed_component_finish_defaults("chip_logging")
  # //third_party/connectedhomeip/src/lib/core/core.gni:23
  _managed_component_begin_defaults(
    "chip_automation_logging" "chip_detail_logging" "chip_error_logging"
    "chip_progress_logging" "chip_target_style"
  )
  # //third_party/connectedhomeip/src/lib/core/core.gni:25
  set(_mc_default_chip_target_style "")
  _managed_component_require_defined("_mc_resolved_chip_logging" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding chip_logging")
  set(_mc_default_chip_error_logging "${_mc_resolved_chip_logging}")
  _managed_component_require_defined("_mc_resolved_chip_logging" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding chip_logging")
  set(_mc_default_chip_progress_logging "${_mc_resolved_chip_logging}")
  _managed_component_require_defined("_mc_resolved_matter_enable_recommended" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding matter_enable_recommended")
  set(_mc_default_chip_detail_logging false)
  if("${_mc_resolved_matter_enable_recommended}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_chip_logging" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding chip_logging")
  set(_mc_default_chip_detail_logging "${_mc_resolved_chip_logging}")
  endif()
  _managed_component_require_defined("_mc_resolved_matter_enable_recommended" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding matter_enable_recommended")
  set(_mc_default_chip_automation_logging false)
  if("${_mc_resolved_matter_enable_recommended}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_chip_logging" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding chip_logging")
  set(_mc_default_chip_automation_logging "${_mc_resolved_chip_logging}")
  endif()
  _managed_component_finish_defaults(
    "chip_automation_logging" "chip_detail_logging" "chip_error_logging"
    "chip_progress_logging" "chip_target_style"
  )
  # //third_party/connectedhomeip/src/lib/core/core.gni:40
  _managed_component_begin_defaults(
    "chip_exchange_node_id_logging" "chip_log_message_max_size"
    "chip_pw_tokenizer_logging"
  )
  # //third_party/connectedhomeip/src/lib/core/core.gni:42
  _managed_component_require_defined("_mc_resolved_matter_enable_recommended" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding matter_enable_recommended")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_matter_enable_recommended}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_detail_logging" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding chip_detail_logging")
  set(_mc_value_1 "${_mc_resolved_chip_detail_logging}")
  endif()
  set(_mc_value_2 false)
  if("${_mc_value_1}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  set(_mc_value_3 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_value_2 "${_mc_value_5}")
  endif()
  if("${_mc_value_2}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/core/core.gni:45
  set(_mc_default_chip_log_message_max_size "1708")
  else()
  # //third_party/connectedhomeip/src/lib/core/core.gni:47
  set(_mc_default_chip_log_message_max_size "256")
  endif()
  set(_mc_default_chip_pw_tokenizer_logging "false")
  set(_mc_default_chip_exchange_node_id_logging "false")
  _managed_component_finish_defaults(
    "chip_exchange_node_id_logging" "chip_log_message_max_size"
    "chip_pw_tokenizer_logging"
  )
  # //third_party/connectedhomeip/src/lib/core/core.gni:64
  _managed_component_begin_defaults(
    "chip_config_cancelable_has_info_string_field" "chip_config_enable_arg_parser"
    "chip_config_memory_debug_checks" "chip_config_memory_debug_dmalloc"
    "chip_config_minmdns_dynamic_operational_responder_list"
    "chip_config_minmdns_max_parallel_resolves" "chip_config_short_error_str"
    "chip_enable_mrp_analytics" "chip_enable_sending_batch_commands"
    "chip_enable_transport_pw_trace" "chip_enable_transport_trace"
    "chip_target_is_big_endian" "chip_tlv_validate_char_string_on_read"
    "chip_tlv_validate_char_string_on_write"
  )
  # //third_party/connectedhomeip/src/lib/core/core.gni:79
  set(_mc_default_chip_config_short_error_str "false")
  set(_mc_default_chip_config_enable_arg_parser "true")
  set(_mc_default_chip_config_memory_debug_checks "false")
  set(_mc_default_chip_config_memory_debug_dmalloc "false")
  _managed_component_require_defined("_mc_resolved_matter_enable_recommended" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding matter_enable_recommended")
  set(_mc_default_chip_enable_transport_trace false)
  if("${_mc_resolved_matter_enable_recommended}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_default_chip_enable_transport_trace "${_mc_value_1}")
  endif()
  set(_mc_default_chip_enable_transport_pw_trace "false")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  set(_mc_value_3 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_default_chip_config_minmdns_dynamic_operational_responder_list true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "==" _mc_value_7)
  set(_mc_default_chip_config_minmdns_dynamic_operational_responder_list "${_mc_value_7}")
  endif()
  set(_mc_default_chip_config_minmdns_max_parallel_resolves "2")
  set(_mc_default_chip_config_cancelable_has_info_string_field "false")
  set(_mc_default_chip_target_is_big_endian "false")
  set(_mc_default_chip_tlv_validate_char_string_on_write "true")
  set(_mc_default_chip_tlv_validate_char_string_on_read "false")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  set(_mc_value_8 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_9)
  set(_mc_value_8 "${_mc_value_9}")
  endif()
  set(_mc_value_10 true)
  if(NOT ("${_mc_value_8}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "==" _mc_value_11)
  set(_mc_value_10 "${_mc_value_11}")
  endif()
  set(_mc_default_chip_enable_sending_batch_commands true)
  if(NOT ("${_mc_value_10}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "==" _mc_value_12)
  set(_mc_default_chip_enable_sending_batch_commands "${_mc_value_12}")
  endif()
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  set(_mc_value_13 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "linux"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "==" _mc_value_14)
  set(_mc_value_13 "${_mc_value_14}")
  endif()
  set(_mc_value_15 true)
  if(NOT ("${_mc_value_13}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "mac" "==" _mc_value_16)
  set(_mc_value_15 "${_mc_value_16}")
  endif()
  set(_mc_default_chip_enable_mrp_analytics true)
  if(NOT ("${_mc_value_15}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "==" _mc_value_17)
  set(_mc_default_chip_enable_mrp_analytics "${_mc_value_17}")
  endif()
  _managed_component_finish_defaults(
    "chip_config_cancelable_has_info_string_field" "chip_config_enable_arg_parser"
    "chip_config_memory_debug_checks" "chip_config_memory_debug_dmalloc"
    "chip_config_minmdns_dynamic_operational_responder_list"
    "chip_config_minmdns_max_parallel_resolves" "chip_config_short_error_str"
    "chip_enable_mrp_analytics" "chip_enable_sending_batch_commands"
    "chip_enable_transport_pw_trace" "chip_enable_transport_trace"
    "chip_target_is_big_endian" "chip_tlv_validate_char_string_on_read"
    "chip_tlv_validate_char_string_on_write"
  )
  # //third_party/connectedhomeip/src/lib/core/core.gni:135
  _managed_component_require_defined("_mc_resolved_chip_target_style" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding chip_target_style")
  if("${_mc_resolved_chip_target_style}" STREQUAL "")
  # //third_party/connectedhomeip/src/lib/core/core.gni:136
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  set(_mc_value_1 false)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "freertos"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "zephyr" "!=" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 false)
  if("${_mc_value_1}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "cmsis-rtos" "!=" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  if("${_mc_value_3}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/core/core.gni:138
  set(_mc_resolved_chip_target_style "unix")
  else()
  # //third_party/connectedhomeip/src/lib/core/core.gni:140
  set(_mc_resolved_chip_target_style "embedded")
  endif()
  endif()
  # //third_party/connectedhomeip/src/lib/core/core.gni:153
  _managed_component_require_defined("_mc_resolved_chip_target_style" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding chip_target_style")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_chip_target_style}" STREQUAL "unix"))
  _managed_component_require_defined("_mc_resolved_chip_target_style" "//third_party/connectedhomeip/src/lib/core/core.gni: undefined GN binding chip_target_style")
  _managed_component_compare_values("${_mc_resolved_chip_target_style}" "embedded" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/lib/core/core.gni:153: upstream GN assertion failed")
  endif()
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/BUILD.gn:18
  _managed_component_begin_defaults("chip_minmdns_high_verbosity")
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/BUILD.gn:35
  set(_mc_default_chip_minmdns_high_verbosity "false")
  _managed_component_finish_defaults("chip_minmdns_high_verbosity")
  # //third_party/connectedhomeip/src/lib/lib.gni:18
  _managed_component_begin_defaults("chip_build_controller")
  # //third_party/connectedhomeip/src/lib/lib.gni:20
  _managed_component_require_defined("_mc_resolved_chip_target_style" "//third_party/connectedhomeip/src/lib/lib.gni: undefined GN binding chip_target_style")
  _managed_component_compare_values("${_mc_resolved_chip_target_style}" "embedded" "!=" _mc_default_chip_build_controller)
  _managed_component_finish_defaults("chip_build_controller")
  # //third_party/connectedhomeip/src/lib/shell/shell_device.gni:15
  _managed_component_begin_defaults("chip_shell_platform")
  # //third_party/connectedhomeip/src/lib/shell/shell_device.gni:17
  set(_mc_default_chip_shell_platform "")
  _managed_component_finish_defaults("chip_shell_platform")
  # //third_party/connectedhomeip/src/platform/device.gni:18
  _managed_component_begin_defaults("chip_device_platform" "chip_platform_target")
  # //third_party/connectedhomeip/src/platform/device.gni:21
  set(_mc_default_chip_device_platform "auto")
  set(_mc_default_chip_platform_target "")
  _managed_component_finish_defaults("chip_device_platform" "chip_platform_target")
  # //third_party/connectedhomeip/src/platform/device.gni:50
  _managed_component_begin_defaults("chip_enable_openthread")
  # //third_party/connectedhomeip/src/platform/device.gni:52
  set(_mc_default_chip_enable_openthread "false")
  _managed_component_finish_defaults("chip_enable_openthread")
  # //third_party/connectedhomeip/src/platform/device.gni:59
  _managed_component_begin_defaults(
    "chip_enable_ble" "chip_enable_ethernet" "chip_enable_nfc_based_commissioning"
    "chip_enable_nfc_onboarding_payload" "chip_enable_ota_requestor" "chip_enable_wifi"
    "chip_mdns" "chip_openthread_border_router" "chip_openthread_ftd"
    "chip_persist_subscriptions"
  )
  # //third_party/connectedhomeip/src/platform/device.gni:60
  _managed_component_require_defined("_mc_resolved_chip_enable_openthread" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_enable_openthread")
  set(_mc_default_chip_openthread_ftd "${_mc_resolved_chip_enable_openthread}")
  set(_mc_default_chip_openthread_border_router "false")
  set(_mc_value_1 true)
  if(NOT ("false" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_device_platform" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_device_platform")
  _managed_component_compare_values("${_mc_resolved_chip_device_platform}" "esp32" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  set(_mc_value_3 "false")
  endif()
  set(_mc_value_4 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  set(_mc_value_4 "false")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_4}" STREQUAL "true"))
  set(_mc_value_5 "false")
  endif()
  set(_mc_value_6 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  set(_mc_value_6 "false")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_6}" STREQUAL "true"))
  set(_mc_value_7 "false")
  endif()
  set(_mc_value_8 true)
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  set(_mc_value_8 "false")
  endif()
  set(_mc_value_9 true)
  if(NOT ("${_mc_value_8}" STREQUAL "true"))
  set(_mc_value_9 "false")
  endif()
  set(_mc_value_10 true)
  if(NOT ("${_mc_value_9}" STREQUAL "true"))
  set(_mc_value_10 "false")
  endif()
  set(_mc_value_11 true)
  if(NOT ("${_mc_value_10}" STREQUAL "true"))
  set(_mc_value_11 "false")
  endif()
  set(_mc_default_chip_enable_wifi true)
  if(NOT ("${_mc_value_11}" STREQUAL "true"))
  set(_mc_default_chip_enable_wifi "false")
  endif()
  set(_mc_default_chip_enable_ethernet "false")
  _managed_component_require_defined("_mc_resolved_chip_config_network_layer_ble" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_config_network_layer_ble")
  set(_mc_default_chip_enable_ble "${_mc_resolved_chip_config_network_layer_ble}")
  set(_mc_default_chip_enable_nfc_onboarding_payload "false")
  set(_mc_default_chip_enable_nfc_based_commissioning "false")
  set(_mc_default_chip_enable_ota_requestor "false")
  set(_mc_value_12 true)
  if(NOT ("false" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_device_platform" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_device_platform")
  _managed_component_compare_values("${_mc_resolved_chip_device_platform}" "esp32" "==" _mc_value_13)
  set(_mc_value_12 "${_mc_value_13}")
  endif()
  set(_mc_value_14 true)
  if(NOT ("${_mc_value_12}" STREQUAL "true"))
  set(_mc_value_14 "false")
  endif()
  set(_mc_value_15 true)
  if(NOT ("${_mc_value_14}" STREQUAL "true"))
  set(_mc_value_15 "false")
  endif()
  set(_mc_value_16 true)
  if(NOT ("${_mc_value_15}" STREQUAL "true"))
  set(_mc_value_16 "false")
  endif()
  set(_mc_value_17 true)
  if(NOT ("${_mc_value_16}" STREQUAL "true"))
  set(_mc_value_17 "false")
  endif()
  set(_mc_value_18 true)
  if(NOT ("${_mc_value_17}" STREQUAL "true"))
  set(_mc_value_18 "false")
  endif()
  set(_mc_value_19 true)
  if(NOT ("${_mc_value_18}" STREQUAL "true"))
  set(_mc_value_19 "false")
  endif()
  set(_mc_value_20 true)
  if(NOT ("${_mc_value_19}" STREQUAL "true"))
  set(_mc_value_20 "false")
  endif()
  set(_mc_value_21 true)
  if(NOT ("${_mc_value_20}" STREQUAL "true"))
  set(_mc_value_21 "false")
  endif()
  if("${_mc_value_21}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/device.gni:102
  set(_mc_default_chip_mdns "minimal")
  else()
  # //third_party/connectedhomeip/src/platform/device.gni:103
  set(_mc_value_22 true)
  if(NOT ("false" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "==" _mc_value_23)
  set(_mc_value_22 "${_mc_value_23}")
  endif()
  set(_mc_value_24 true)
  if(NOT ("${_mc_value_22}" STREQUAL "true"))
  set(_mc_value_24 "false")
  endif()
  set(_mc_value_25 true)
  if(NOT ("${_mc_value_24}" STREQUAL "true"))
  set(_mc_value_25 "false")
  endif()
  set(_mc_value_26 true)
  if(NOT ("${_mc_value_25}" STREQUAL "true"))
  set(_mc_value_26 "false")
  endif()
  if("${_mc_value_26}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/device.gni:108
  set(_mc_default_chip_mdns "platform")
  else()
  # //third_party/connectedhomeip/src/platform/device.gni:110
  set(_mc_default_chip_mdns "none")
  endif()
  endif()
  set(_mc_default_chip_persist_subscriptions "false")
  _managed_component_finish_defaults(
    "chip_enable_ble" "chip_enable_ethernet" "chip_enable_nfc_based_commissioning"
    "chip_enable_nfc_onboarding_payload" "chip_enable_ota_requestor" "chip_enable_wifi"
    "chip_mdns" "chip_openthread_border_router" "chip_openthread_ftd"
    "chip_persist_subscriptions"
  )
  # //third_party/connectedhomeip/src/platform/BUILD.gn:22
  set(_mc_value_1 false)
  if("true" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_chip_device_platform" "//third_party/connectedhomeip/src/platform/BUILD.gn: undefined GN binding chip_device_platform")
  _managed_component_compare_values("${_mc_resolved_chip_device_platform}" "external" "!=" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if("${_mc_value_1}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/BUILD.gn:23
  _managed_component_begin_defaults(
    "chip_device_config_device_hardware_version_string"
    "chip_device_config_device_product_id" "chip_device_config_device_product_name"
    "chip_device_config_device_serial_number" "chip_device_config_device_software_version"
    "chip_device_config_device_software_version_string"
    "chip_device_config_device_vendor_id" "chip_device_config_device_vendor_name"
    "chip_device_config_enable_dynamic_mrp_config"
    "chip_device_config_firmware_build_date" "chip_device_config_firmware_build_time"
    "chip_device_config_run_as_root" "chip_device_config_thread_ftd"
    "chip_device_config_thread_network_endpoint_id" "chip_device_project_config_include"
    "chip_enable_additional_data_advertising" "chip_max_discovered_ip_addresses"
    "chip_stack_lock_tracking" "chip_use_transitional_commissionable_data_provider"
    "chip_use_transitional_device_instance_info_provider"
  )
  # //third_party/connectedhomeip/src/platform/BUILD.gn:25
  set(_mc_default_chip_device_project_config_include "")
  set(_mc_default_chip_device_config_firmware_build_date "")
  set(_mc_default_chip_device_config_firmware_build_time "")
  _managed_component_require_defined("_mc_resolved_chip_openthread_ftd" "//third_party/connectedhomeip/src/platform/BUILD.gn: undefined GN binding chip_openthread_ftd")
  set(_mc_default_chip_device_config_thread_ftd "${_mc_resolved_chip_openthread_ftd}")
  set(_mc_default_chip_enable_additional_data_advertising "false")
  set(_mc_default_chip_use_transitional_commissionable_data_provider "true")
  set(_mc_default_chip_use_transitional_device_instance_info_provider "true")
  set(_mc_default_chip_stack_lock_tracking "auto")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/platform/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "android" "!=" _mc_default_chip_device_config_run_as_root)
  set(_mc_default_chip_device_config_device_software_version "")
  set(_mc_default_chip_device_config_device_software_version_string "")
  set(_mc_default_chip_device_config_device_vendor_id "")
  set(_mc_default_chip_device_config_device_vendor_name "")
  set(_mc_default_chip_device_config_device_product_id "")
  set(_mc_default_chip_device_config_device_product_name "")
  set(_mc_default_chip_device_config_device_hardware_version_string "")
  set(_mc_default_chip_device_config_device_serial_number "")
  set(_mc_default_chip_max_discovered_ip_addresses "5")
  set(_mc_default_chip_device_config_enable_dynamic_mrp_config "false")
  set(_mc_default_chip_device_config_thread_network_endpoint_id "0")
  _managed_component_finish_defaults(
    "chip_device_config_device_hardware_version_string"
    "chip_device_config_device_product_id" "chip_device_config_device_product_name"
    "chip_device_config_device_serial_number" "chip_device_config_device_software_version"
    "chip_device_config_device_software_version_string"
    "chip_device_config_device_vendor_id" "chip_device_config_device_vendor_name"
    "chip_device_config_enable_dynamic_mrp_config"
    "chip_device_config_firmware_build_date" "chip_device_config_firmware_build_time"
    "chip_device_config_run_as_root" "chip_device_config_thread_ftd"
    "chip_device_config_thread_network_endpoint_id" "chip_device_project_config_include"
    "chip_enable_additional_data_advertising" "chip_max_discovered_ip_addresses"
    "chip_stack_lock_tracking" "chip_use_transitional_commissionable_data_provider"
    "chip_use_transitional_device_instance_info_provider"
  )
  _managed_component_require_defined("_mc_resolved_chip_stack_lock_tracking" "//third_party/connectedhomeip/src/platform/BUILD.gn: undefined GN binding chip_stack_lock_tracking")
  if("${_mc_resolved_chip_stack_lock_tracking}" STREQUAL "auto")
  # //third_party/connectedhomeip/src/platform/BUILD.gn:96
  set(_mc_value_3 true)
  if(NOT ("false" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/platform/BUILD.gn: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "freertos" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  set(_mc_value_5 "false")
  endif()
  set(_mc_value_6 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  set(_mc_value_6 "false")
  endif()
  if("${_mc_value_6}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/BUILD.gn:100
  set(_mc_resolved_chip_stack_lock_tracking "fatal")
  else()
  # //third_party/connectedhomeip/src/platform/BUILD.gn:105
  set(_mc_resolved_chip_stack_lock_tracking "none")
  endif()
  else()
  # //third_party/connectedhomeip/src/platform/BUILD.gn:108
  _managed_component_require_defined("_mc_resolved_chip_stack_lock_tracking" "//third_party/connectedhomeip/src/platform/BUILD.gn: undefined GN binding chip_stack_lock_tracking")
  set(_mc_value_7 true)
  if(NOT ("${_mc_resolved_chip_stack_lock_tracking}" STREQUAL "none"))
  _managed_component_require_defined("_mc_resolved_chip_stack_lock_tracking" "//third_party/connectedhomeip/src/platform/BUILD.gn: undefined GN binding chip_stack_lock_tracking")
  _managed_component_compare_values("${_mc_resolved_chip_stack_lock_tracking}" "log" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  set(_mc_value_9 true)
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_stack_lock_tracking" "//third_party/connectedhomeip/src/platform/BUILD.gn: undefined GN binding chip_stack_lock_tracking")
  _managed_component_compare_values("${_mc_resolved_chip_stack_lock_tracking}" "fatal" "==" _mc_value_10)
  set(_mc_value_9 "${_mc_value_10}")
  endif()
  if(NOT ("${_mc_value_9}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/platform/BUILD.gn:108: upstream GN assertion failed")
  endif()
  endif()
  endif()
  if("${_mc_resolved_chip_device_platform}" STREQUAL "esp32")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:21
  _managed_component_require_defined("_mc_resolved_chip_device_platform" "//third_party/connectedhomeip/src/platform/ESP32/BUILD.gn: undefined GN binding chip_device_platform")
  if(NOT ("${_mc_resolved_chip_device_platform}" STREQUAL "esp32"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:21: upstream GN assertion failed")
  endif()
  endif()
  if("${_mc_resolved_chip_device_platform}" STREQUAL "esp32")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:23
  _managed_component_begin_defaults(
    "chip_bt_bluedroid_enabled" "chip_bt_nimble_enabled" "chip_enable_ble_controller"
    "chip_enable_route_hook" "chip_memory_alloc_mode" "chip_use_device_info_provider"
    "chip_use_esp32_ecdsa_peripheral" "chip_use_factory_data_provider"
    "chip_use_secure_cert_dac_provider"
  )
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:26
  set(_mc_default_chip_use_factory_data_provider "false")
  set(_mc_default_chip_use_device_info_provider "false")
  set(_mc_default_chip_bt_nimble_enabled "false")
  set(_mc_default_chip_bt_bluedroid_enabled "false")
  set(_mc_default_chip_enable_ble_controller "false")
  set(_mc_default_chip_use_secure_cert_dac_provider "false")
  set(_mc_default_chip_use_esp32_ecdsa_peripheral "false")
  set(_mc_default_chip_enable_route_hook "false")
  set(_mc_default_chip_memory_alloc_mode "default")
  _managed_component_finish_defaults(
    "chip_bt_bluedroid_enabled" "chip_bt_nimble_enabled" "chip_enable_ble_controller"
    "chip_enable_route_hook" "chip_memory_alloc_mode" "chip_use_device_info_provider"
    "chip_use_esp32_ecdsa_peripheral" "chip_use_factory_data_provider"
    "chip_use_secure_cert_dac_provider"
  )
  endif()
  # //third_party/connectedhomeip/src/platform/device.gni:124
  _managed_component_begin_defaults(
    "chip_device_config_enable_joint_fabric" "chip_device_config_enable_wifipaf"
  )
  # //third_party/connectedhomeip/src/platform/device.gni:126
  set(_mc_default_chip_device_config_enable_joint_fabric "false")
  _managed_component_require_defined("_mc_resolved_chip_enable_wifi" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_enable_wifi")
  set(_mc_default_chip_device_config_enable_wifipaf false)
  if("${_mc_resolved_chip_enable_wifi}" STREQUAL "true")
  set(_mc_default_chip_device_config_enable_wifipaf "false")
  endif()
  _managed_component_finish_defaults(
    "chip_device_config_enable_joint_fabric" "chip_device_config_enable_wifipaf"
  )
  # //third_party/connectedhomeip/src/platform/device.gni:135
  _managed_component_begin_defaults("chip_subscription_timeout_resumption")
  # //third_party/connectedhomeip/src/platform/device.gni:137
  _managed_component_require_defined("_mc_resolved_chip_persist_subscriptions" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_persist_subscriptions")
  set(_mc_default_chip_subscription_timeout_resumption "${_mc_resolved_chip_persist_subscriptions}")
  _managed_component_finish_defaults("chip_subscription_timeout_resumption")
  # //third_party/connectedhomeip/src/platform/device.gni:147
  _managed_component_begin_defaults("chip_mdns_minimal" "chip_mdns_platform")
  # //third_party/connectedhomeip/src/platform/device.gni:149
  _managed_component_require_defined("_mc_resolved_chip_mdns" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_mdns")
  _managed_component_compare_values("${_mc_resolved_chip_mdns}" "minimal" "==" _mc_default_chip_mdns_minimal)
  _managed_component_require_defined("_mc_resolved_chip_mdns" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_mdns")
  _managed_component_compare_values("${_mc_resolved_chip_mdns}" "platform" "==" _mc_default_chip_mdns_platform)
  _managed_component_finish_defaults("chip_mdns_minimal" "chip_mdns_platform")
  # //third_party/connectedhomeip/src/platform/device.gni:153
  set(_mc_resolved__chip_device_layer "none")
  # //third_party/connectedhomeip/src/platform/device.gni:164
  _managed_component_require_defined("_mc_resolved_chip_device_platform" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_device_platform")
  if("${_mc_resolved_chip_device_platform}" STREQUAL "esp32")
  # //third_party/connectedhomeip/src/platform/device.gni:165
  set(_mc_resolved__chip_device_layer "ESP32")
  endif()
  # //third_party/connectedhomeip/src/platform/device.gni:216
  _managed_component_begin_defaults("chip_disable_platform_kvs")
  # //third_party/connectedhomeip/src/platform/device.gni:219
  set(_mc_default_chip_disable_platform_kvs "false")
  _managed_component_finish_defaults("chip_disable_platform_kvs")
  # //third_party/connectedhomeip/src/platform/device.gni:225
  _managed_component_require_defined("_mc_resolved_chip_disable_platform_kvs" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_disable_platform_kvs")
  set(_mc_value_1 true)
  if(NOT (NOT ("${_mc_resolved_chip_disable_platform_kvs}" STREQUAL "true")))
  set(_mc_value_1 "false")
  endif()
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/platform/device.gni:225: upstream GN assertion failed")
  endif()
  # //third_party/connectedhomeip/src/platform/device.gni:228
  _managed_component_begin_defaults(
    "chip_ble_platform_config_include" "chip_device_platform_config_include"
    "chip_inet_platform_config_include" "chip_platform_config_include"
    "chip_system_layer_impl_config_file" "chip_system_platform_config_include"
  )
  # //third_party/connectedhomeip/src/platform/device.gni:231
  _managed_component_require_defined("_mc_resolved__chip_device_layer" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding _chip_device_layer")
  set(_mc_value_1 false)
  if(NOT ("${_mc_resolved__chip_device_layer}" STREQUAL "none"))
  _managed_component_require_defined("_mc_resolved_chip_device_platform" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_device_platform")
  _managed_component_compare_values("${_mc_resolved_chip_device_platform}" "external" "!=" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if("${_mc_value_1}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/device.gni:232
  _managed_component_require_defined("_mc_resolved__chip_device_layer" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding _chip_device_layer")
  set(_mc_value_3 "<platform/")
  string(APPEND _mc_value_3 "${_mc_resolved__chip_device_layer}")
  set(_mc_default_chip_ble_platform_config_include "${_mc_value_3}")
  string(APPEND _mc_default_chip_ble_platform_config_include "/BlePlatformConfig.h>")
  _managed_component_require_defined("_mc_resolved__chip_device_layer" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding _chip_device_layer")
  set(_mc_value_4 "<platform/")
  string(APPEND _mc_value_4 "${_mc_resolved__chip_device_layer}")
  set(_mc_default_chip_device_platform_config_include "${_mc_value_4}")
  string(APPEND _mc_default_chip_device_platform_config_include "/CHIPDevicePlatformConfig.h>")
  _managed_component_require_defined("_mc_resolved__chip_device_layer" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding _chip_device_layer")
  set(_mc_value_5 "<platform/")
  string(APPEND _mc_value_5 "${_mc_resolved__chip_device_layer}")
  set(_mc_default_chip_platform_config_include "${_mc_value_5}")
  string(APPEND _mc_default_chip_platform_config_include "/CHIPPlatformConfig.h>")
  _managed_component_require_defined("_mc_resolved__chip_device_layer" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding _chip_device_layer")
  set(_mc_value_6 "<platform/")
  string(APPEND _mc_value_6 "${_mc_resolved__chip_device_layer}")
  set(_mc_default_chip_inet_platform_config_include "${_mc_value_6}")
  string(APPEND _mc_default_chip_inet_platform_config_include "/InetPlatformConfig.h>")
  _managed_component_require_defined("_mc_resolved__chip_device_layer" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding _chip_device_layer")
  set(_mc_value_7 "<platform/")
  string(APPEND _mc_value_7 "${_mc_resolved__chip_device_layer}")
  set(_mc_default_chip_system_platform_config_include "${_mc_value_7}")
  string(APPEND _mc_default_chip_system_platform_config_include "/SystemPlatformConfig.h>")
  else()
  # //third_party/connectedhomeip/src/platform/device.gni:248
  set(_mc_default_chip_ble_platform_config_include "")
  set(_mc_default_chip_device_platform_config_include "")
  set(_mc_default_chip_platform_config_include "")
  set(_mc_default_chip_inet_platform_config_include "")
  set(_mc_default_chip_system_platform_config_include "")
  endif()
  set(_mc_default_chip_system_layer_impl_config_file "")
  _managed_component_finish_defaults(
    "chip_ble_platform_config_include" "chip_device_platform_config_include"
    "chip_inet_platform_config_include" "chip_platform_config_include"
    "chip_system_layer_impl_config_file" "chip_system_platform_config_include"
  )
  # //third_party/connectedhomeip/src/platform/device.gni:266
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding current_os")
  set(_mc_value_1 false)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "freertos"))
  set(_mc_value_1 "false")
  endif()
  set(_mc_value_2 true)
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  set(_mc_value_2 "false")
  endif()
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_2}" STREQUAL "true"))
  set(_mc_value_3 "false")
  endif()
  set(_mc_value_4 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  set(_mc_value_4 "false")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_4}" STREQUAL "true"))
  set(_mc_value_5 "false")
  endif()
  set(_mc_value_6 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  set(_mc_value_6 "false")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_6}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_device_platform" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_device_platform")
  _managed_component_compare_values("${_mc_resolved_chip_device_platform}" "esp32" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  set(_mc_value_9 true)
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_device_platform" "//third_party/connectedhomeip/src/platform/device.gni: undefined GN binding chip_device_platform")
  _managed_component_compare_values("${_mc_resolved_chip_device_platform}" "external" "==" _mc_value_10)
  set(_mc_value_9 "${_mc_value_10}")
  endif()
  set(_mc_value_11 true)
  if(NOT ("${_mc_value_9}" STREQUAL "true"))
  set(_mc_value_11 "false")
  endif()
  set(_mc_value_12 true)
  if(NOT ("${_mc_value_11}" STREQUAL "true"))
  set(_mc_value_12 "false")
  endif()
  set(_mc_value_13 true)
  if(NOT ("${_mc_value_12}" STREQUAL "true"))
  set(_mc_value_13 "false")
  endif()
  set(_mc_value_14 true)
  if(NOT ("${_mc_value_13}" STREQUAL "true"))
  set(_mc_value_14 "false")
  endif()
  set(_mc_value_15 true)
  if(NOT ("${_mc_value_14}" STREQUAL "true"))
  set(_mc_value_15 "false")
  endif()
  set(_mc_value_16 true)
  if(NOT ("${_mc_value_15}" STREQUAL "true"))
  set(_mc_value_16 "false")
  endif()
  set(_mc_value_17 true)
  if(NOT ("${_mc_value_16}" STREQUAL "true"))
  set(_mc_value_17 "false")
  endif()
  set(_mc_value_18 true)
  if(NOT ("${_mc_value_17}" STREQUAL "true"))
  set(_mc_value_18 "false")
  endif()
  set(_mc_value_19 true)
  if(NOT ("${_mc_value_18}" STREQUAL "true"))
  set(_mc_value_19 "false")
  endif()
  set(_mc_value_20 true)
  if(NOT ("${_mc_value_19}" STREQUAL "true"))
  set(_mc_value_20 "false")
  endif()
  set(_mc_value_21 true)
  if(NOT ("${_mc_value_20}" STREQUAL "true"))
  set(_mc_value_21 "false")
  endif()
  set(_mc_value_22 true)
  if(NOT ("${_mc_value_21}" STREQUAL "true"))
  set(_mc_value_22 "false")
  endif()
  set(_mc_value_23 true)
  if(NOT ("${_mc_value_22}" STREQUAL "true"))
  set(_mc_value_23 "false")
  endif()
  set(_mc_value_24 true)
  if(NOT ("${_mc_value_23}" STREQUAL "true"))
  set(_mc_value_24 "false")
  endif()
  set(_mc_value_25 true)
  if(NOT ("${_mc_value_24}" STREQUAL "true"))
  set(_mc_value_25 "false")
  endif()
  set(_mc_value_26 true)
  if(NOT ("${_mc_value_25}" STREQUAL "true"))
  set(_mc_value_26 "false")
  endif()
  set(_mc_value_27 true)
  if(NOT ("${_mc_value_26}" STREQUAL "true"))
  set(_mc_value_27 "false")
  endif()
  set(_mc_value_28 true)
  if(NOT ("${_mc_value_27}" STREQUAL "true"))
  set(_mc_value_28 "false")
  endif()
  set(_mc_value_29 true)
  if(NOT ("${_mc_value_28}" STREQUAL "true"))
  set(_mc_value_29 "false")
  endif()
  set(_mc_value_30 true)
  if(NOT ("${_mc_value_29}" STREQUAL "true"))
  set(_mc_value_30 "false")
  endif()
  set(_mc_value_31 true)
  if(NOT ("${_mc_value_30}" STREQUAL "true"))
  set(_mc_value_31 "false")
  endif()
  set(_mc_value_32 true)
  if(NOT ("${_mc_value_31}" STREQUAL "true"))
  set(_mc_value_32 "false")
  endif()
  set(_mc_value_33 true)
  if(NOT ("${_mc_value_32}" STREQUAL "true"))
  set(_mc_value_33 "false")
  endif()
  set(_mc_value_34 true)
  if(NOT ("${_mc_value_33}" STREQUAL "true"))
  set(_mc_value_34 "false")
  endif()
  if(NOT ("${_mc_value_34}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/platform/device.gni:266: upstream GN assertion failed")
  endif()
  # //third_party/connectedhomeip/src/setup_payload/BUILD.gn:19
  _managed_component_begin_defaults("chip_enable_rotating_device_id")
  # //third_party/connectedhomeip/src/setup_payload/BUILD.gn:21
  set(_mc_default_chip_enable_rotating_device_id "false")
  _managed_component_finish_defaults("chip_enable_rotating_device_id")
  # //third_party/connectedhomeip/src/system/BUILD.gn:30
  _managed_component_begin_defaults(
    "chip_enable_thread_safety_checks" "chip_project_config_include"
    "chip_system_project_config_include"
  )
  # //third_party/connectedhomeip/src/system/BUILD.gn:33
  set(_mc_default_chip_project_config_include "<CHIPProjectConfig.h>")
  set(_mc_default_chip_system_project_config_include "<SystemProjectConfig.h>")
  _managed_component_require_defined("_mc_resolved_is_clang" "//third_party/connectedhomeip/src/system/BUILD.gn: undefined GN binding is_clang")
  set(_mc_default_chip_enable_thread_safety_checks "${_mc_resolved_is_clang}")
  _managed_component_finish_defaults(
    "chip_enable_thread_safety_checks" "chip_project_config_include"
    "chip_system_project_config_include"
  )
  # //third_party/connectedhomeip/src/system/system.gni:39
  _managed_component_begin_defaults("chip_system_config_use_sockets")
  # //third_party/connectedhomeip/src/system/system.gni:41
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding current_os")
  set(_mc_default_chip_system_config_use_sockets false)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "freertos"))
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_network_framework" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_network_framework")
  _managed_component_compare_values("${_mc_resolved_chip_system_config_use_network_framework}" "true" "!=" _mc_value_1)
  set(_mc_default_chip_system_config_use_sockets "${_mc_value_1}")
  endif()
  _managed_component_finish_defaults("chip_system_config_use_sockets")
  # //third_party/connectedhomeip/src/system/system.gni:45
  _managed_component_begin_defaults(
    "chip_system_config_use_dispatch" "chip_system_config_use_libev"
  )
  # //third_party/connectedhomeip/src/system/system.gni:47
  set(_mc_default_chip_system_config_use_libev "false")
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_sockets" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_sockets")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_chip_system_config_use_sockets}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_network_framework" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_network_framework")
  set(_mc_value_1 "${_mc_resolved_chip_system_config_use_network_framework}")
  endif()
  set(_mc_default_chip_system_config_use_dispatch false)
  if("${_mc_value_1}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding current_os")
  set(_mc_value_2 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "mac"))
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding current_os")
  _managed_component_compare_values("${_mc_resolved_current_os}" "ios" "==" _mc_value_3)
  set(_mc_value_2 "${_mc_value_3}")
  endif()
  set(_mc_default_chip_system_config_use_dispatch "${_mc_value_2}")
  endif()
  _managed_component_finish_defaults(
    "chip_system_config_use_dispatch" "chip_system_config_use_libev"
  )
  # //third_party/connectedhomeip/src/system/system.gni:56
  _managed_component_begin_defaults("chip_system_config_event_loop")
  # //third_party/connectedhomeip/src/system/system.gni:58
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding current_os")
  set(_mc_value_1 false)
  if("${_mc_resolved_current_os}" STREQUAL "zephyr")
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_sockets" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_sockets")
  _managed_component_compare_values("${_mc_resolved_chip_system_config_use_sockets}" "true" "!=" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if("${_mc_value_1}" STREQUAL "true")
  # //third_party/connectedhomeip/src/system/system.gni:59
  set(_mc_default_chip_system_config_event_loop "Zephyr")
  else()
  # //third_party/connectedhomeip/src/system/system.gni:60
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_lwip" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_lwip")
  set(_mc_value_3 true)
  if(NOT ("${_mc_resolved_chip_system_config_use_lwip}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_openthread_inet_endpoints" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_openthread_inet_endpoints")
  set(_mc_value_3 "${_mc_resolved_chip_system_config_use_openthread_inet_endpoints}")
  endif()
  if("${_mc_value_3}" STREQUAL "true")
  # //third_party/connectedhomeip/src/system/system.gni:62
  set(_mc_default_chip_system_config_event_loop "FreeRTOS")
  else()
  # //third_party/connectedhomeip/src/system/system.gni:63
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_dispatch" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_dispatch")
  if("${_mc_resolved_chip_system_config_use_dispatch}" STREQUAL "true")
  # //third_party/connectedhomeip/src/system/system.gni:64
  set(_mc_default_chip_system_config_event_loop "Dispatch")
  else()
  # //third_party/connectedhomeip/src/system/system.gni:66
  set(_mc_default_chip_system_config_event_loop "Select")
  endif()
  endif()
  endif()
  _managed_component_finish_defaults("chip_system_config_event_loop")
  # //third_party/connectedhomeip/src/system/system.gni:70
  _managed_component_require_defined("_mc_resolved_chip_system_config_locking" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_locking")
  if("${_mc_resolved_chip_system_config_locking}" STREQUAL "")
  # //third_party/connectedhomeip/src/system/system.gni:71
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding current_os")
  if("${_mc_resolved_current_os}" STREQUAL "freertos")
  # //third_party/connectedhomeip/src/system/system.gni:72
  set(_mc_resolved_chip_system_config_locking "freertos")
  else()
  # //third_party/connectedhomeip/src/system/system.gni:73
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding current_os")
  if("${_mc_resolved_current_os}" STREQUAL "cmsis-rtos")
  # //third_party/connectedhomeip/src/system/system.gni:74
  set(_mc_resolved_chip_system_config_locking "cmsis-rtos")
  else()
  # //third_party/connectedhomeip/src/system/system.gni:75
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding current_os")
  if("${_mc_resolved_current_os}" STREQUAL "zephyr")
  # //third_party/connectedhomeip/src/system/system.gni:76
  set(_mc_resolved_chip_system_config_locking "zephyr")
  else()
  # //third_party/connectedhomeip/src/system/system.gni:77
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_dispatch" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_dispatch")
  if("${_mc_resolved_chip_system_config_use_dispatch}" STREQUAL "false")
  # //third_party/connectedhomeip/src/system/system.gni:78
  set(_mc_resolved_chip_system_config_locking "posix")
  else()
  # //third_party/connectedhomeip/src/system/system.gni:80
  set(_mc_resolved_chip_system_config_locking "none")
  endif()
  endif()
  endif()
  endif()
  endif()
  # //third_party/connectedhomeip/src/system/system.gni:88
  _managed_component_require_defined("_mc_resolved_chip_system_config_locking" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_locking")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_chip_system_config_locking}" STREQUAL "posix"))
  _managed_component_require_defined("_mc_resolved_chip_system_config_locking" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_locking")
  _managed_component_compare_values("${_mc_resolved_chip_system_config_locking}" "freertos" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_system_config_locking" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_locking")
  _managed_component_compare_values("${_mc_resolved_chip_system_config_locking}" "none" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_system_config_locking" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_locking")
  _managed_component_compare_values("${_mc_resolved_chip_system_config_locking}" "cmsis-rtos" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  _managed_component_require_defined("_mc_resolved_chip_system_config_locking" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_locking")
  _managed_component_compare_values("${_mc_resolved_chip_system_config_locking}" "zephyr" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/system/system.gni:88: upstream GN assertion failed")
  endif()
  # //third_party/connectedhomeip/src/system/system.gni:96
  _managed_component_require_defined("_mc_resolved_chip_system_config_use_dispatch" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_use_dispatch")
  set(_mc_value_1 true)
  if(NOT (NOT ("${_mc_resolved_chip_system_config_use_dispatch}" STREQUAL "true")))
  _managed_component_require_defined("_mc_resolved_chip_system_config_locking" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_locking")
  _managed_component_compare_values("${_mc_resolved_chip_system_config_locking}" "none" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/system/system.gni:96: upstream GN assertion failed")
  endif()
  # //third_party/connectedhomeip/src/system/system.gni:100
  _managed_component_require_defined("_mc_resolved_chip_system_config_clock" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_clock")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_chip_system_config_clock}" STREQUAL "clock_gettime"))
  _managed_component_require_defined("_mc_resolved_chip_system_config_clock" "//third_party/connectedhomeip/src/system/system.gni: undefined GN binding chip_system_config_clock")
  _managed_component_compare_values("${_mc_resolved_chip_system_config_clock}" "gettimeofday" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/system/system.gni:100: upstream GN assertion failed")
  endif()
  # //third_party/connectedhomeip/src/tracing/tracing_args.gni:18
  _managed_component_begin_defaults("matter_enable_tracing_support")
  # //third_party/connectedhomeip/src/tracing/tracing_args.gni:25
  _managed_component_require_defined("_mc_resolved_matter_enable_recommended" "//third_party/connectedhomeip/src/tracing/tracing_args.gni: undefined GN binding matter_enable_recommended")
  set(_mc_default_matter_enable_tracing_support false)
  if("${_mc_resolved_matter_enable_recommended}" STREQUAL "true")
  _managed_component_require_defined("_mc_resolved_current_os" "//third_party/connectedhomeip/src/tracing/tracing_args.gni: undefined GN binding current_os")
  set(_mc_value_1 true)
  if(NOT ("${_mc_resolved_current_os}" STREQUAL "android"))
  set(_mc_value_1 "false")
  endif()
  set(_mc_default_matter_enable_tracing_support "${_mc_value_1}")
  endif()
  _managed_component_finish_defaults("matter_enable_tracing_support")
  foreach(_mc_argument IN LISTS _mc_arguments)
    if(DEFINED _mc_resolved_${_mc_argument})
      _managed_component_export_argument("${_mc_argument}")
    endif()
  endforeach()
  _managed_component_export_argument("_chip_device_layer")
endfunction()
# //third_party/connectedhomeip/src/access:access
function(managed_component_sources_8c478858b736 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_enable_access_restrictions")
  # //third_party/connectedhomeip/src/access/BUILD.gn:55
  set(_mc_value_1 "AccessControl.cpp" "AccessControl.h" "examples/ExampleAccessControlDelegate.cpp" "examples/ExampleAccessControlDelegate.h" "examples/PermissiveAccessControlDelegate.cpp" "examples/PermissiveAccessControlDelegate.h")
  if("${MC_GN_chip_enable_access_restrictions}" STREQUAL "true")
  # //third_party/connectedhomeip/src/access/BUILD.gn:76
  list(APPEND _mc_value_1 "AccessRestrictionProvider.cpp" "AccessRestrictionProvider.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:app
function(managed_component_sources_563ee4c2b0c8 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_build_controller_dynamic_server")
  set(_mc_includes "")
  if(("${MC_GN_chip_build_controller_dynamic_server}" STREQUAL "true"))
  list(APPEND _mc_includes "src/app/dynamic_server/mock_includes")
  endif()
  list(REMOVE_DUPLICATES _mc_includes)
  set(${output_prefix}_include_dirs "${_mc_includes}" PARENT_SCOPE)
  _managed_component_check_inputs("bool" "chip_enable_read_client")
  # //third_party/connectedhomeip/src/app/BUILD.gn:533
  set(_mc_value_1 "ChunkedWriteCallback.cpp" "ChunkedWriteCallback.h" "CommandResponseHelper.h" "CommandResponseSender.cpp" "EventLogging.h" "EventManagement.cpp" "EventManagement.h" "FailSafeContext.cpp" "FailSafeContext.h" "ReadHandler.cpp" "WriteHandler.cpp")
  if("${MC_GN_chip_enable_read_client}" STREQUAL "true")
  # //third_party/connectedhomeip/src/app/BUILD.gn:574
  list(APPEND _mc_value_1 "BufferedReadCallback.cpp" "BufferedReadCallback.h" "ClusterStateCache.cpp" "ClusterStateCache.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:attribute-access
function(managed_component_sources_e596513ffc98 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:308
  set(_mc_value_1 "AttributeAccessInterface.h" "AttributeAccessInterfaceCache.h" "AttributeAccessInterfaceRegistry.cpp" "AttributeAccessInterfaceRegistry.h" "AttributeEncodeState.h" "AttributeReportBuilder.cpp" "AttributeReportBuilder.h" "AttributeValueDecoder.h" "AttributeValueEncoder.cpp" "AttributeValueEncoder.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:attribute-persistence
function(managed_component_sources_2e594f6659a4 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:490
  set(_mc_value_1 "DefaultSafeAttributePersistenceProvider.h" "SafeAttributePersistenceProvider.cpp" "SafeAttributePersistenceProvider.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:command-handler
function(managed_component_sources_a178f2d9b295 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:403
  set(_mc_value_1 "CommandHandler.cpp" "CommandHandler.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:command-handler-impl
function(managed_component_sources_22ba95820498 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:442
  set(_mc_value_1 "CommandHandlerImpl.cpp" "CommandHandlerImpl.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:command-handler-interface
function(managed_component_sources_86f39ff7443e output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:420
  set(_mc_value_1 "CommandHandlerExchangeInterface.h" "CommandHandlerInterface.h" "CommandHandlerInterfaceRegistry.cpp" "CommandHandlerInterfaceRegistry.h" "CommandHandlerInterfaceShim.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:global-attributes
function(managed_component_sources_f6fb7866c68f output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:119
  set(_mc_value_1 "GlobalAttributes.cpp" "GlobalAttributes.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:interaction-model
function(managed_component_sources_ca5c82b7c2d4 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_build_controller_dynamic_server")
  set(_mc_includes "")
  if(("${MC_GN_chip_build_controller_dynamic_server}" STREQUAL "true"))
  list(APPEND _mc_includes "src/app/dynamic_server/mock_includes")
  endif()
  list(REMOVE_DUPLICATES _mc_includes)
  set(${output_prefix}_include_dirs "${_mc_includes}" PARENT_SCOPE)
  _managed_component_check_inputs(
    "bool" "chip_enable_read_client" "chip_persist_subscriptions"
  )
  # //third_party/connectedhomeip/src/app/BUILD.gn:170
  set(_mc_value_1 "CASEClient.cpp" "CASEClient.h" "CASEClientPool.h" "CASESessionManager.cpp" "CASESessionManager.h" "CommandSender.cpp" "CommandSender.h" "DefaultTimerDelegate.cpp" "DefaultTimerDelegate.h" "DeviceProxy.cpp" "DeviceProxy.h" "InteractionModelDelegatePointers.cpp" "InteractionModelDelegatePointers.h" "InteractionModelEngine.cpp" "InteractionModelEngine.h" "InteractionModelHelper.h" "OperationalSessionSetup.cpp" "OperationalSessionSetup.h" "OperationalSessionSetupPool.h" "PendingResponseTracker.h" "PendingResponseTrackerImpl.cpp" "PendingResponseTrackerImpl.h" "ReadClient.h" "ReadPrepareParams.h" "SubscriptionResumptionStorage.h" "TimedHandler.cpp" "TimedHandler.h" "TimedRequest.cpp" "TimedRequest.h" "WriteClient.cpp" "WriteClient.h" "reporting/Engine.cpp" "reporting/Engine.h" "reporting/ReportScheduler.h" "reporting/ReportSchedulerImpl.cpp" "reporting/ReportSchedulerImpl.h" "reporting/SynchronizedReportSchedulerImpl.cpp" "reporting/SynchronizedReportSchedulerImpl.h" "reporting/reporting.cpp" "reporting/reporting.h")
  if("${MC_GN_chip_enable_read_client}" STREQUAL "true")
  # //third_party/connectedhomeip/src/app/BUILD.gn:250
  list(APPEND _mc_value_1 "ReadClient.cpp")
  endif()
  if("${MC_GN_chip_persist_subscriptions}" STREQUAL "true")
  # //third_party/connectedhomeip/src/app/BUILD.gn:254
  list(APPEND _mc_value_1 "SimpleSubscriptionResumptionStorage.cpp" "SimpleSubscriptionResumptionStorage.h" "SubscriptionResumptionSessionEstablisher.cpp" "SubscriptionResumptionSessionEstablisher.h")
  endif()
  if("${MC_GN_chip_build_controller_dynamic_server}" STREQUAL "true")
  # //third_party/connectedhomeip/src/app/BUILD.gn:263
  list(APPEND _mc_value_1 "dynamic_server/AccessControl.cpp" "dynamic_server/AccessControl.h")
  list(APPEND _mc_value_1 "//third_party/connectedhomeip/src/app/util/ember-io-storage.cpp" "dynamic_server/DynamicDispatcher.cpp")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:path-expansion
function(managed_component_sources_45ebbe26cca5 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:475
  set(_mc_value_1 "AttributePathExpandIterator.cpp" "AttributePathExpandIterator.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:required-privileges
function(managed_component_sources_639597ae1abe output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_build_controller_dynamic_server")
  set(_mc_includes "")
  if(("${MC_GN_chip_build_controller_dynamic_server}" STREQUAL "true"))
  list(APPEND _mc_includes "src/app/dynamic_server/mock_includes")
  endif()
  list(REMOVE_DUPLICATES _mc_includes)
  set(${output_prefix}_include_dirs "${_mc_includes}" PARENT_SCOPE)
  # //third_party/connectedhomeip/src/app/BUILD.gn:334
  set(_mc_value_1 "RequiredPrivilege.h")
  if("${MC_GN_chip_build_controller_dynamic_server}" STREQUAL "true")
  # //third_party/connectedhomeip/src/app/BUILD.gn:342
  list(APPEND _mc_value_1 "util/privilege-storage.cpp" "util/privilege-storage.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:status-response
function(managed_component_sources_d2f3a33d640d output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:390
  set(_mc_value_1 "StatusResponse.cpp" "StatusResponse.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:storage-wrapper
function(managed_component_sources_3785fada6bec output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/BUILD.gn:463
  set(_mc_value_1 "StorageDelegateWrapper.cpp" "StorageDelegateWrapper.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/data-model:data-model
function(managed_component_sources_2a7d54925713 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/data-model/BUILD.gn:31
  set(_mc_value_1 "BasicTypes.h" "DecodableList.h" "Decode.h" "EncodableToTLV.h" "Encode.h" "FabricScoped.h" "FabricScopedPreEncodedValue.cpp" "FabricScopedPreEncodedValue.h" "List.h" "PreEncodedValue.cpp" "PreEncodedValue.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/data-model:encode-decode
function(managed_component_sources_de9bf6412d58 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/data-model/BUILD.gn:57
  set(_mc_value_1 "StructDecodeIterator.cpp" "StructDecodeIterator.h" "WrappedStructEncoder.cpp" "WrappedStructEncoder.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/data-model-provider:data-model-provider
function(managed_component_sources_fc66e2461e95 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/data-model-provider/BUILD.gn:41
  set(_mc_value_1 "ActionContext.h" "ActionReturnStatus.cpp" "ActionReturnStatus.h" "ClusterMetadataProvider.h" "Context.h" "EventsGenerator.cpp" "EventsGenerator.h" "MetadataLookup.cpp" "MetadataLookup.h" "Provider.h" "ProviderChangeListener.h" "ProviderMetadataTree.cpp" "ProviderMetadataTree.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/MessageDef:MessageDef
function(managed_component_sources_2a3453dda838 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/MessageDef/BUILD.gn:17
  set(_mc_value_1 "ArrayBuilder.cpp" "ArrayBuilder.h" "ArrayParser.cpp" "ArrayParser.h" "AttributeDataIB.cpp" "AttributeDataIB.h" "AttributeDataIBs.cpp" "AttributeDataIBs.h" "AttributePathIB.cpp" "AttributePathIB.h" "AttributePathIBs.cpp" "AttributePathIBs.h" "AttributeReportIB.cpp" "AttributeReportIB.h" "AttributeReportIBs.cpp" "AttributeReportIBs.h" "AttributeStatusIB.cpp" "AttributeStatusIB.h" "AttributeStatusIBs.cpp" "AttributeStatusIBs.h" "Builder.cpp" "Builder.h" "ClusterPathIB.cpp" "ClusterPathIB.h" "CommandDataIB.cpp" "CommandDataIB.h" "CommandPathIB.cpp" "CommandPathIB.h" "CommandStatusIB.cpp" "CommandStatusIB.h" "DataVersionFilterIB.cpp" "DataVersionFilterIB.h" "DataVersionFilterIBs.cpp" "DataVersionFilterIBs.h" "EventDataIB.cpp" "EventDataIB.h" "EventFilterIB.cpp" "EventFilterIB.h" "EventFilterIBs.cpp" "EventFilterIBs.h" "EventPathIB.cpp" "EventPathIB.h" "EventPathIBs.cpp" "EventPathIBs.h" "EventReportIB.cpp" "EventReportIB.h" "EventReportIBs.cpp" "EventReportIBs.h" "EventStatusIB.cpp" "EventStatusIB.h" "InvokeRequestMessage.cpp" "InvokeRequestMessage.h" "InvokeRequests.cpp" "InvokeRequests.h" "InvokeResponseIB.cpp" "InvokeResponseIB.h" "InvokeResponseIBs.cpp" "InvokeResponseIBs.h" "InvokeResponseMessage.cpp" "InvokeResponseMessage.h" "ListBuilder.cpp" "ListBuilder.h" "ListParser.cpp" "ListParser.h" "MessageBuilder.cpp" "MessageBuilder.h" "MessageDefHelper.cpp" "MessageDefHelper.h" "MessageParser.cpp" "MessageParser.h" "Parser.cpp" "Parser.h" "ReadRequestMessage.cpp" "ReadRequestMessage.h" "ReportDataMessage.cpp" "ReportDataMessage.h" "StatusIB.cpp" "StatusIB.h" "StatusResponseMessage.cpp" "StatusResponseMessage.h" "StructBuilder.cpp" "StructBuilder.h" "StructParser.cpp" "StructParser.h" "SubscribeRequestMessage.cpp" "SubscribeRequestMessage.h" "SubscribeResponseMessage.cpp" "SubscribeResponseMessage.h" "TimedRequestMessage.cpp" "TimedRequestMessage.h" "WriteRequestMessage.cpp" "WriteRequestMessage.h" "WriteResponseMessage.cpp" "WriteResponseMessage.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/server:joint_fabric
function(managed_component_sources_48d1fae558f4 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/server/BUILD.gn:46
  set(_mc_value_1 "JointFabricAdministrator.cpp" "JointFabricAdministrator.h" "JointFabricDatastore.cpp" "JointFabricDatastore.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/server:server
function(managed_component_sources_3186d1fe609b output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_build_controller_dynamic_server")
  set(_mc_includes "")
  if(("${MC_GN_chip_build_controller_dynamic_server}" STREQUAL "true"))
  list(APPEND _mc_includes "src/app/dynamic_server/mock_includes")
  endif()
  list(REMOVE_DUPLICATES _mc_includes)
  set(${output_prefix}_include_dirs "${_mc_includes}" PARENT_SCOPE)
  # //third_party/connectedhomeip/src/app/server/BUILD.gn:64
  set(_mc_value_1 "AclStorage.cpp" "AclStorage.h" "AppDelegate.h" "CommissioningModeProvider.h" "CommissioningWindowManager.cpp" "CommissioningWindowManager.h" "DefaultAclStorage.cpp" "DefaultAclStorage.h" "Dnssd.cpp" "Dnssd.h" "EchoHandler.cpp" "EchoHandler.h" "Server.cpp" "Server.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/server:terms_and_conditions
function(managed_component_sources_4066d8922893 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/server/BUILD.gn:30
  set(_mc_value_1 "DefaultTermsAndConditionsProvider.cpp" "DefaultTermsAndConditionsProvider.h" "TermsAndConditionsManager.cpp" "TermsAndConditionsManager.h" "TermsAndConditionsProvider.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/util:callbacks
function(managed_component_sources_ff91a88580e7 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/util/BUILD.gn:73
  set(_mc_value_1 "MatterCallbacks.cpp" "MatterCallbacks.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/util:types
function(managed_component_sources_07ab6fe78b9a output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/util/BUILD.gn:34
  set(_mc_value_1 "attribute-metadata.cpp" "attribute-metadata.h" "basic-types.h" "cluster-config.h" "ember-strings.cpp" "ember-strings.h" "endpoint-config-defines.h" "types_stub.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/ble:ble
function(managed_component_sources_2a2919592c05 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_config_network_layer_ble")
  if(NOT ("${MC_GN_chip_config_network_layer_ble}" STREQUAL "true"))
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  # //third_party/connectedhomeip/src/ble/BUILD.gn:63
  set(_mc_value_1 "BLEEndPoint.cpp" "BLEEndPoint.h" "Ble.h" "BleApplicationDelegate.h" "BleConnectionDelegate.h" "BleError.cpp" "BleError.h" "BleLayer.cpp" "BleLayer.h" "BleLayerDelegate.h" "BlePlatformDelegate.h" "BleRole.h" "BleUUID.cpp" "BleUUID.h" "BtpEngine.cpp" "BtpEngine.h" "CHIPBleServiceData.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/credentials:credentials
function(managed_component_sources_ab85836a01b6 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_build_example_creds")
  # //third_party/connectedhomeip/src/credentials/BUILD.gn:62
  set(_mc_value_1 "CHIPCert.cpp" "CHIPCert.h" "CHIPCertFromX509.cpp" "CHIPCertToX509.cpp" "CHIPCert_Internal.h" "CHIPCertificateSet.h" "CertificateValidityPolicy.h" "CertificationDeclaration.cpp" "CertificationDeclaration.h" "DeviceAttestationConstructor.cpp" "DeviceAttestationConstructor.h" "DeviceAttestationCredsProvider.cpp" "DeviceAttestationCredsProvider.h" "DeviceAttestationVendorReserved.h" "FabricTable.cpp" "FabricTable.h" "GenerateChipX509Cert.cpp" "GroupDataProvider.h" "GroupDataProviderImpl.cpp" "GroupDataProviderImpl.h" "LastKnownGoodTime.cpp" "LastKnownGoodTime.h" "OperationalCertificateStore.h" "PersistentStorageOpCertStore.cpp" "PersistentStorageOpCertStore.h" "TestOnlyLocalCertificateAuthority.h" "attestation_verifier/DeviceAttestationDelegate.h" "attestation_verifier/DeviceAttestationVerifier.cpp" "attestation_verifier/DeviceAttestationVerifier.h")
  if("${MC_GN_chip_build_example_creds}" STREQUAL "true")
  # //third_party/connectedhomeip/src/credentials/BUILD.gn:95
  list(APPEND _mc_value_1 "examples/DeviceAttestationCredsExample.cpp" "examples/DeviceAttestationCredsExample.h" "examples/ExampleDACs.cpp" "examples/ExampleDACs.h" "examples/ExamplePAI.cpp" "examples/ExamplePAI.h" "examples/LastKnownGoodTimeCertificateValidityPolicyExample.h" "examples/StrictCertificateValidityPolicyExample.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/credentials:default_attestation_verifier
function(managed_component_sources_a48e95eb7123 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/credentials/BUILD.gn:155
  set(_mc_value_1 "attestation_verifier/DacOnlyPartialAttestationVerifier.cpp" "attestation_verifier/DacOnlyPartialAttestationVerifier.h" "attestation_verifier/DefaultDeviceAttestationVerifier.cpp" "attestation_verifier/DefaultDeviceAttestationVerifier.h" "attestation_verifier/DeviceAttestationDelegate.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/credentials:test_paa_store
function(managed_component_sources_fe294ab8bc73 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/credentials/BUILD.gn:144
  set(_mc_value_1 "attestation_verifier/TestPAAStore.cpp" "attestation_verifier/TestPAAStore.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/crypto:crypto
function(managed_component_sources_49271306f0b7 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "chip_crypto" "chip_crypto_keystore")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:23
  unset(_mc_value_2)
  if("${MC_GN_chip_crypto}" STREQUAL "")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:27
  set(_mc_value_1 "mbedtls")
  set(_mc_value_2 "${_mc_value_1}")
  else()
  set(_mc_value_2 "${MC_GN_chip_crypto}")
  endif()
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_2}" STREQUAL "mbedtls"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "psa" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "openssl" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "boringssl" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  set(_mc_value_9 true)
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "platform" "==" _mc_value_10)
  set(_mc_value_9 "${_mc_value_10}")
  endif()
  if(NOT ("${_mc_value_9}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/crypto/BUILD.gn:35: upstream GN assertion failed")
  endif()
  unset(_mc_value_14)
  if("${MC_GN_chip_crypto_keystore}" STREQUAL "")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:42
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  unset(_mc_value_13)
  if("${_mc_value_2}" STREQUAL "psa")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:43
  set(_mc_value_11 "psa")
  set(_mc_value_13 "${_mc_value_11}")
  else()
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:45
  set(_mc_value_12 "raw")
  set(_mc_value_13 "${_mc_value_12}")
  endif()
  set(_mc_value_14 "${_mc_value_13}")
  else()
  set(_mc_value_14 "${MC_GN_chip_crypto_keystore}")
  endif()
  _managed_component_require_defined("_mc_value_14" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  set(_mc_value_15 true)
  if(NOT ("${_mc_value_14}" STREQUAL "psa"))
  _managed_component_require_defined("_mc_value_14" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  _managed_component_compare_values("${_mc_value_14}" "raw" "==" _mc_value_16)
  set(_mc_value_15 "${_mc_value_16}")
  endif()
  set(_mc_value_17 true)
  if(NOT ("${_mc_value_15}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_14" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  _managed_component_compare_values("${_mc_value_14}" "app" "==" _mc_value_18)
  set(_mc_value_17 "${_mc_value_18}")
  endif()
  if(NOT ("${_mc_value_17}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/crypto/BUILD.gn:49: upstream GN assertion failed")
  endif()
  _managed_component_check_inputs("bool" "chip_crypto_psa_spake2p")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:183
  set(_mc_value_19 "CHIPCryptoPAL.cpp" "DefaultSessionKeystore.h" "PersistentStorageOperationalKeystore.cpp" "PersistentStorageOperationalKeystore.h" "RandUtils.cpp" "RandUtils.h")
  if("${_mc_value_14}" STREQUAL "psa")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:193
  list(APPEND _mc_value_19 "PSAOperationalKeystore.cpp" "PSAOperationalKeystore.h" "PSASessionKeystore.cpp" "PSASessionKeystore.h")
  else()
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:199
  if("${_mc_value_14}" STREQUAL "raw")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:200
  list(APPEND _mc_value_19 "RawKeySessionKeystore.cpp" "RawKeySessionKeystore.h")
  endif()
  endif()
  if("${MC_GN_chip_crypto_psa_spake2p}" STREQUAL "true")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:209
  list(APPEND _mc_value_19 "PSASpake2p.cpp" "PSASpake2p.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_19}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/crypto:cryptopal_boringssl
function(managed_component_sources_69e1ad6f8421 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "chip_crypto")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:23
  unset(_mc_value_2)
  if("${MC_GN_chip_crypto}" STREQUAL "")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:27
  set(_mc_value_1 "mbedtls")
  set(_mc_value_2 "${_mc_value_1}")
  else()
  set(_mc_value_2 "${MC_GN_chip_crypto}")
  endif()
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_2}" STREQUAL "mbedtls"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "psa" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "openssl" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "boringssl" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  set(_mc_value_9 true)
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "platform" "==" _mc_value_10)
  set(_mc_value_9 "${_mc_value_10}")
  endif()
  if(NOT ("${_mc_value_9}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/crypto/BUILD.gn:35: upstream GN assertion failed")
  endif()
  if("${_mc_value_2}" STREQUAL "openssl")
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  if(NOT ("${_mc_value_2}" STREQUAL "boringssl"))
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  _managed_component_check_inputs("bool" "chip_with_trusty_os")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:130
  set(_mc_value_11 "CHIPCryptoPALOpenSSL.cpp" "CHIPCryptoPALOpenSSL.h")
  if("${MC_GN_chip_with_trusty_os}" STREQUAL "true")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:136
  list(APPEND _mc_value_11 "P256KeyPairTrustyImpl.cpp")
  else()
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:138
  list(APPEND _mc_value_11 "P256KeyPairOpenSSL.cpp")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_11}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/crypto:cryptopal_mbedtls
function(managed_component_sources_b35282b5b721 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "chip_crypto")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:23
  unset(_mc_value_2)
  if("${MC_GN_chip_crypto}" STREQUAL "")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:27
  set(_mc_value_1 "mbedtls")
  set(_mc_value_2 "${_mc_value_1}")
  else()
  set(_mc_value_2 "${MC_GN_chip_crypto}")
  endif()
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_2}" STREQUAL "mbedtls"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "psa" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "openssl" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "boringssl" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  set(_mc_value_9 true)
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "platform" "==" _mc_value_10)
  set(_mc_value_9 "${_mc_value_10}")
  endif()
  if(NOT ("${_mc_value_9}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/crypto/BUILD.gn:35: upstream GN assertion failed")
  endif()
  if("${_mc_value_2}" STREQUAL "openssl")
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  if("${_mc_value_2}" STREQUAL "boringssl")
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  if(NOT ("${_mc_value_2}" STREQUAL "mbedtls"))
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:150
  set(_mc_value_11 "CHIPCryptoPALmbedTLS.cpp" "CHIPCryptoPALmbedTLS.h" "CHIPCryptoPALmbedTLSCert.cpp")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_11}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/crypto:cryptopal_openssl
function(managed_component_sources_bd1a10c39374 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "chip_crypto")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:23
  unset(_mc_value_2)
  if("${MC_GN_chip_crypto}" STREQUAL "")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:27
  set(_mc_value_1 "mbedtls")
  set(_mc_value_2 "${_mc_value_1}")
  else()
  set(_mc_value_2 "${MC_GN_chip_crypto}")
  endif()
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_2}" STREQUAL "mbedtls"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "psa" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "openssl" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "boringssl" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  set(_mc_value_9 true)
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "platform" "==" _mc_value_10)
  set(_mc_value_9 "${_mc_value_10}")
  endif()
  if(NOT ("${_mc_value_9}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/crypto/BUILD.gn:35: upstream GN assertion failed")
  endif()
  if(NOT ("${_mc_value_2}" STREQUAL "openssl"))
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  _managed_component_check_inputs("bool" "chip_with_trusty_os")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:111
  set(_mc_value_11 "CHIPCryptoPALOpenSSL.cpp" "CHIPCryptoPALOpenSSL.h")
  if("${MC_GN_chip_with_trusty_os}" STREQUAL "true")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:117
  list(APPEND _mc_value_11 "P256KeyPairTrustyImpl.cpp")
  else()
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:119
  list(APPEND _mc_value_11 "P256KeyPairOpenSSL.cpp")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_11}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/crypto:cryptopal_psa
function(managed_component_sources_52e53d6cc77e output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "chip_crypto")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:23
  unset(_mc_value_2)
  if("${MC_GN_chip_crypto}" STREQUAL "")
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:27
  set(_mc_value_1 "mbedtls")
  set(_mc_value_2 "${_mc_value_1}")
  else()
  set(_mc_value_2 "${MC_GN_chip_crypto}")
  endif()
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_2}" STREQUAL "mbedtls"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "psa" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "openssl" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "boringssl" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  set(_mc_value_9 true)
  if(NOT ("${_mc_value_7}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_2" "//third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_2}" "platform" "==" _mc_value_10)
  set(_mc_value_9 "${_mc_value_10}")
  endif()
  if(NOT ("${_mc_value_9}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/crypto/BUILD.gn:35: upstream GN assertion failed")
  endif()
  if("${_mc_value_2}" STREQUAL "openssl")
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  if("${_mc_value_2}" STREQUAL "boringssl")
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  if("${_mc_value_2}" STREQUAL "mbedtls")
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  if(NOT ("${_mc_value_2}" STREQUAL "psa"))
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  # //third_party/connectedhomeip/src/crypto/BUILD.gn:165
  set(_mc_value_11 "CHIPCryptoPALPSA.cpp" "CHIPCryptoPALPSA.h" "CHIPCryptoPALmbedTLS.h" "CHIPCryptoPALmbedTLSCert.cpp" "PSAKeyAllocator.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_11}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/address_resolve:address_resolve
function(managed_component_sources_7f3e64b6f81e output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "chip_address_resolve_strategy")
  # //third_party/connectedhomeip/src/lib/address_resolve/BUILD.gn:32
  set(_mc_value_1 "AddressResolve.cpp" "AddressResolve.h" "TracingStructs.h")
  if("${MC_GN_chip_address_resolve_strategy}" STREQUAL "default")
  # //third_party/connectedhomeip/src/lib/address_resolve/BUILD.gn:39
  list(APPEND _mc_value_1 "AddressResolve_DefaultImpl.cpp" "AddressResolve_DefaultImpl.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/asn1:asn1
function(managed_component_sources_ceb44cd8599e output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/asn1/BUILD.gn:34
  set(_mc_value_1 "ASN1.h" "ASN1Config.h" "ASN1Error.cpp" "ASN1Error.h" "ASN1Macros.h" "ASN1OID.cpp" "ASN1Reader.cpp" "ASN1Time.cpp" "ASN1Writer.cpp")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/core:core
function(managed_component_sources_eb6468d526cd output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/core/BUILD.gn:162
  set(_mc_value_1 "CASEAuthTag.h" "CHIPCallback.h" "CHIPCore.h" "CHIPKeyIds.cpp" "CHIPKeyIds.h" "CHIPPersistentStorageDelegate.h" "ClusterEnums.h" "GroupedCallbackList.h" "OTAImageHeader.cpp" "OTAImageHeader.h" "PeerId.h" "ScopedNodeId.h" "TLV.h" "TLVBackingStore.h" "TLVCircularBuffer.cpp" "TLVCircularBuffer.h" "TLVCommon.h" "TLVData.h" "TLVDebug.cpp" "TLVDebug.h" "TLVReader.cpp" "TLVReader.h" "TLVTags.cpp" "TLVTags.h" "TLVTypes.h" "TLVUpdater.cpp" "TLVUpdater.h" "TLVUtilities.cpp" "TLVUtilities.h" "TLVWriter.cpp" "TLVWriter.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/core:error
function(managed_component_sources_285709afeff0 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/core/BUILD.gn:105
  set(_mc_value_1 "CHIPError.cpp" "CHIPError.h" "ErrorStr.cpp" "ErrorStr.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/dnssd:dnssd
function(managed_component_sources_8a431e55178e output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_mdns_minimal" "chip_mdns_platform")
  _managed_component_check_inputs("string" "chip_mdns")
  # //third_party/connectedhomeip/src/lib/dnssd/BUILD.gn:69
  set(_mc_value_1 "Advertiser.cpp" "Advertiser.h" "IPAddressSorter.cpp" "IPAddressSorter.h" "Resolver.cpp" "Resolver.h" "ResolverProxy.cpp" "ResolverProxy.h" "TxtFields.cpp" "TxtFields.h")
  set(_mc_value_2 true)
  if(NOT ("${MC_GN_chip_mdns}" STREQUAL "none"))
  _managed_component_compare_values("${MC_GN_chip_mdns}" "minimal" "==" _mc_value_3)
  set(_mc_value_2 "${_mc_value_3}")
  endif()
  set(_mc_value_4 true)
  if(NOT ("${_mc_value_2}" STREQUAL "true"))
  _managed_component_compare_values("${MC_GN_chip_mdns}" "platform" "==" _mc_value_5)
  set(_mc_value_4 "${_mc_value_5}")
  endif()
  if(NOT ("${_mc_value_4}" STREQUAL "true"))
  message(FATAL_ERROR "//third_party/connectedhomeip/src/lib/dnssd/BUILD.gn:82: upstream GN assertion failed")
  endif()
  if("${MC_GN_chip_mdns}" STREQUAL "none")
  # //third_party/connectedhomeip/src/lib/dnssd/BUILD.gn:87
  list(APPEND _mc_value_1 "Advertiser_ImplNone.cpp" "Resolver_ImplNone.cpp")
  endif()
  if("${MC_GN_chip_mdns_minimal}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/dnssd/BUILD.gn:94
  list(APPEND _mc_value_1 "ActiveResolveAttempts.cpp" "ActiveResolveAttempts.h" "Advertiser_ImplMinimalMdns.cpp" "Advertiser_ImplMinimalMdnsAllocator.h" "IncrementalResolve.cpp" "IncrementalResolve.h" "MinimalMdnsServer.cpp" "MinimalMdnsServer.h" "Resolver_ImplMinimalMdns.cpp")
  endif()
  if("${MC_GN_chip_mdns_platform}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/dnssd/BUILD.gn:113
  list(APPEND _mc_value_1 "Discovery_ImplPlatform.cpp" "Discovery_ImplPlatform.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/dnssd:naming
function(managed_component_sources_67f69f9d6fbc output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/dnssd/BUILD.gn:29
  set(_mc_value_1 "ServiceNaming.cpp" "ServiceNaming.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/support:memory
function(managed_component_sources_bfb2c0e8aacf output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/support/BUILD.gn:89
  set(_mc_value_1 "CHIPMem.cpp" "CHIPMem.h" "CHIPPlatformMemory.cpp" "CHIPPlatformMemory.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/support:support
function(managed_component_sources_74f72be40fd4 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_with_nlfaultinjection")
  # //third_party/connectedhomeip/src/lib/support/BUILD.gn:206
  set(_mc_value_1 "AutoRelease.h" "Base64.cpp" "Base64.h" "BitFlags.h" "BitMask.h" "BufferReader.cpp" "BufferReader.h" "BufferWriter.cpp" "BufferWriter.h" "BytesCircularBuffer.cpp" "BytesCircularBuffer.h" "BytesToHex.cpp" "BytesToHex.h" "CHIPArgParser.cpp" "CHIPArgParser.hpp" "CHIPCounter.h" "CHIPMemString.h" "CommonIterator.h" "CommonPersistentData.h" "DLLUtil.h" "DefaultStorageKeyAllocator.h" "Defer.h" "FibonacciUtils.cpp" "FibonacciUtils.h" "FileDescriptor.h" "FixedBufferAllocator.cpp" "FixedBufferAllocator.h" "Fold.h" "IniEscaping.cpp" "IniEscaping.h" "IntrusiveList.h" "Iterators.h" "LambdaBridge.h" "LifetimePersistedCounter.h" "LinkedList.h" "ObjectLifeCycle.h" "PersistedCounter.h" "PersistentData.h" "PersistentStorageAudit.cpp" "PersistentStorageAudit.h" "PersistentStorageMacros.h" "Pool.cpp" "Pool.h" "PoolWrapper.h" "PrivateHeap.cpp" "PrivateHeap.h" "ReadOnlyBuffer.cpp" "ReadOnlyBuffer.h" "ReferenceCountedHandle.h" "ReferenceCountedPtr.h" "SafePointerCast.h" "SafeString.h" "Scoped.h" "ScopedBuffer.h" "SetupDiscriminator.h" "SortUtils.h" "SpanSearchValue.h" "SplitLambda.h" "StateMachine.h" "StringBuilder.cpp" "StringBuilder.h" "StringSplitter.h" "TemporaryFileStream.h" "ThreadOperationalDataset.cpp" "ThreadOperationalDataset.h" "TimeUtils.cpp" "TimeUtils.h" "Variant.h" "ZclString.cpp" "ZclString.h" "logging/BinaryLogging.cpp" "logging/BinaryLogging.h" "logging/CHIPLogging.h" "utf8.cpp" "utf8.h" "verhoeff/Verhoeff.cpp" "verhoeff/Verhoeff.h" "verhoeff/Verhoeff10.cpp")
  if("${MC_GN_chip_with_nlfaultinjection}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/support/BUILD.gn:347
  list(APPEND _mc_value_1 "CHIPFaultInjection.cpp" "CHIPFaultInjection.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/support:text_only_logging
function(managed_component_sources_2efd27996af9 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/support/BUILD.gn:113
  set(_mc_value_1 "logging/TextOnlyLogging.cpp" "logging/TextOnlyLogging.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/messaging:messaging
function(managed_component_sources_0638cbccb2fc output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/messaging/BUILD.gn:51
  set(_mc_value_1 "ApplicationExchangeDispatch.cpp" "ApplicationExchangeDispatch.h" "EphemeralExchangeDispatch.h" "ErrorCategory.cpp" "ErrorCategory.h" "ExchangeContext.cpp" "ExchangeContext.h" "ExchangeDelegate.h" "ExchangeHolder.h" "ExchangeMessageDispatch.cpp" "ExchangeMessageDispatch.h" "ExchangeMgr.cpp" "ExchangeMgr.h" "Flags.h" "ReliableMessageAnalyticsDelegate.h" "ReliableMessageContext.cpp" "ReliableMessageContext.h" "ReliableMessageMgr.cpp" "ReliableMessageMgr.h" "ReliableMessageProtocolConfig.cpp")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/platform:platform
function(managed_component_sources_58d3a1a96fb7 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_enable_nfc_based_commissioning" "chip_enable_openthread"
  )
  # //third_party/connectedhomeip/src/platform/BUILD.gn:477
  set(_mc_value_1 "../include/platform/BuildTime.h" "../include/platform/CHIPDeviceError.h" "../include/platform/CHIPDeviceEvent.h" "../include/platform/CHIPDeviceLayer.h" "../include/platform/CommissionableDataProvider.h" "../include/platform/ConfigurationManager.h" "../include/platform/ConnectivityManager.h" "../include/platform/DeviceControlServer.h" "../include/platform/DeviceInstanceInfoProvider.h" "../include/platform/GeneralFaults.h" "../include/platform/GeneralUtils.h" "../include/platform/KeyValueStoreManager.h" "../include/platform/KvsPersistentStorageDelegate.h" "../include/platform/PersistedStorage.h" "../include/platform/PlatformManager.h" "../include/platform/RuntimeOptionsProvider.h" "../include/platform/TestOnlyCommissionableDataProvider.h" "../include/platform/ThreadStackManager.h" "../include/platform/internal/BLEManager.h" "../include/platform/internal/CHIPDeviceLayerInternal.h" "../include/platform/internal/DeviceNetworkInfo.h" "../include/platform/internal/EventLogging.h" "../include/platform/internal/GenericConfigurationManagerImpl.h" "../include/platform/internal/GenericConfigurationManagerImpl.ipp" "../include/platform/internal/GenericConnectivityManagerImpl.h" "../include/platform/internal/GenericConnectivityManagerImpl_BLE.h" "../include/platform/internal/GenericConnectivityManagerImpl_BLE.ipp" "../include/platform/internal/GenericConnectivityManagerImpl_NoBLE.h" "../include/platform/internal/GenericConnectivityManagerImpl_NoThread.h" "../include/platform/internal/GenericConnectivityManagerImpl_NoWiFi.h" "../include/platform/internal/GenericConnectivityManagerImpl_TCP.h" "../include/platform/internal/GenericConnectivityManagerImpl_TCP.ipp" "../include/platform/internal/GenericConnectivityManagerImpl_Thread.h" "../include/platform/internal/GenericConnectivityManagerImpl_Thread.ipp" "../include/platform/internal/GenericConnectivityManagerImpl_UDP.h" "../include/platform/internal/GenericConnectivityManagerImpl_UDP.ipp" "../include/platform/internal/GenericConnectivityManagerImpl_WiFi.h" "../include/platform/internal/GenericConnectivityManagerImpl_WiFi.ipp" "../include/platform/internal/GenericDeviceInstanceInfoProvider.h" "../include/platform/internal/GenericDeviceInstanceInfoProvider.ipp" "../include/platform/internal/GenericPlatformManagerImpl.h" "../include/platform/internal/GenericPlatformManagerImpl.ipp" "../include/platform/internal/GenericPlatformManagerImpl_CMSISOS.h" "../include/platform/internal/GenericPlatformManagerImpl_CMSISOS.ipp" "../include/platform/internal/GenericPlatformManagerImpl_FreeRTOS.h" "../include/platform/internal/GenericPlatformManagerImpl_FreeRTOS.ipp" "../include/platform/internal/GenericPlatformManagerImpl_POSIX.h" "../include/platform/internal/GenericPlatformManagerImpl_POSIX.ipp" "../include/platform/internal/GenericPlatformManagerImpl_Zephyr.h" "../include/platform/internal/testing/ConfigUnitTest.h" "CommissionableDataProvider.cpp" "DeviceControlServer.cpp" "DeviceInfoProvider.cpp" "DeviceInstanceInfoProvider.cpp" "DiagnosticDataProvider.cpp" "Entropy.cpp" "GeneralUtils.cpp" "Globals.cpp" "LockTracker.cpp" "PersistedStorage.cpp" "PlatformEventSupport.cpp" "RuntimeOptionsProvider.cpp")
  if("${MC_GN_chip_enable_nfc_based_commissioning}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/BUILD.gn:543
  list(APPEND _mc_value_1 "../include/platform/internal/NFCCommissioningManager.h")
  endif()
  set(_mc_value_2 false)
  if("${MC_GN_chip_enable_openthread}" STREQUAL "true")
  set(_mc_value_2 "true")
  endif()
  set(_mc_value_3 false)
  if("${_mc_value_2}" STREQUAL "true")
  set(_mc_value_3 "true")
  endif()
  set(_mc_value_4 false)
  if("${_mc_value_3}" STREQUAL "true")
  set(_mc_value_4 "true")
  endif()
  if("${_mc_value_4}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/BUILD.gn:557
  list(APPEND _mc_value_1 "OpenThread/GenericNetworkCommissioningThreadDriver.cpp" "OpenThread/GenericNetworkCommissioningThreadDriver.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/platform:syscalls_stub
function(managed_component_sources_02ec081422a3 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/platform/BUILD.gn:659
  set(_mc_value_1 "SyscallStubs.cpp")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/protocols:protocols
function(managed_component_sources_994f43d647ae output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/protocols/BUILD.gn:24
  set(_mc_value_1 "Protocols.cpp" "echo/Echo.h" "echo/EchoClient.cpp" "echo/EchoServer.cpp" "secure_channel/MessageCounterManager.cpp" "secure_channel/MessageCounterManager.h" "user_directed_commissioning/UDCClientState.h" "user_directed_commissioning/UDCClients.h" "user_directed_commissioning/UserDirectedCommissioning.h" "user_directed_commissioning/UserDirectedCommissioningClient.cpp" "user_directed_commissioning/UserDirectedCommissioningServer.cpp")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/protocols/bdx:bdx
function(managed_component_sources_7678ac5a1e33 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/protocols/bdx/BUILD.gn:20
  set(_mc_value_1 "AsyncTransferFacilitator.cpp" "AsyncTransferFacilitator.h" "BdxMessages.cpp" "BdxMessages.h" "BdxTransferDiagnosticLog.cpp" "BdxTransferDiagnosticLog.h" "BdxTransferDiagnosticLogPool.h" "BdxTransferProxy.h" "BdxTransferProxyDiagnosticLog.cpp" "BdxTransferProxyDiagnosticLog.h" "BdxTransferServer.cpp" "BdxTransferServer.h" "BdxTransferServerDelegate.h" "BdxTransferSession.cpp" "BdxTransferSession.h" "BdxUri.cpp" "BdxUri.h" "DiagnosticLogs.h" "StatusCode.cpp" "StatusCode.h" "TransferFacilitator.cpp" "TransferFacilitator.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/protocols/interaction_model:interaction_model
function(managed_component_sources_6f12eaa3a1ec output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/protocols/interaction_model/BUILD.gn:20
  set(_mc_value_1 "Constants.h" "StatusCode.cpp" "StatusCode.h" "StatusCodeList.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/protocols/secure_channel:check-in-counter
function(managed_component_sources_540f4bc73e6f output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/protocols/secure_channel/BUILD.gn:4
  set(_mc_value_1 "CheckInCounter.cpp" "CheckInCounter.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/protocols/secure_channel:check-in-message
function(managed_component_sources_c9e3f165915b output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/protocols/secure_channel/BUILD.gn:18
  set(_mc_value_1 "CheckinMessage.cpp" "CheckinMessage.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/protocols/secure_channel:secure_channel
function(managed_component_sources_abc38c92053e output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/protocols/secure_channel/BUILD.gn:56
  set(_mc_value_1 "CASEDestinationId.cpp" "CASEDestinationId.h" "CASEServer.cpp" "CASEServer.h" "CASESession.cpp" "CASESession.h" "DefaultSessionResumptionStorage.cpp" "DefaultSessionResumptionStorage.h" "PASESession.cpp" "PASESession.h" "PairingSession.cpp" "PairingSession.h" "RendezvousParameters.h" "SessionEstablishmentDelegate.h" "SessionEstablishmentExchangeDispatch.cpp" "SessionEstablishmentExchangeDispatch.h" "SessionResumptionStorage.h" "SimpleSessionResumptionStorage.cpp" "SimpleSessionResumptionStorage.h" "UnsolicitedStatusHandler.cpp" "UnsolicitedStatusHandler.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/protocols/secure_channel:type_definitions
function(managed_component_sources_baf2ec053111 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/protocols/secure_channel/BUILD.gn:36
  set(_mc_value_1 "Constants.h" "StatusReport.cpp" "StatusReport.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/setup_payload:additional_data_payload
function(managed_component_sources_30cc7cf48a37 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/setup_payload/BUILD.gn:33
  set(_mc_value_1 "AdditionalDataPayload.h" "AdditionalDataPayloadGenerator.cpp" "AdditionalDataPayloadGenerator.h" "AdditionalDataPayloadParser.cpp" "AdditionalDataPayloadParser.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/setup_payload:onboarding-codes-utils
function(managed_component_sources_c6701b9ac722 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/setup_payload/BUILD.gn:91
  set(_mc_value_1 "OnboardingCodesUtil.cpp" "OnboardingCodesUtil.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/setup_payload:setup_payload
function(managed_component_sources_fc91565a321d output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/setup_payload/BUILD.gn:53
  set(_mc_value_1 "Base38.h" "Base38Decode.cpp" "Base38Decode.h" "Base38Encode.cpp" "Base38Encode.h" "ManualSetupPayloadGenerator.cpp" "ManualSetupPayloadGenerator.h" "ManualSetupPayloadParser.cpp" "ManualSetupPayloadParser.h" "QRCodeSetupPayloadGenerator.cpp" "QRCodeSetupPayloadGenerator.h" "QRCodeSetupPayloadParser.cpp" "QRCodeSetupPayloadParser.h" "SetupPayload.cpp" "SetupPayload.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/setup_payload:setup_payload_helper
function(managed_component_sources_04d439767bb1 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/setup_payload/BUILD.gn:82
  set(_mc_value_1 "SetupPayloadHelper.cpp" "SetupPayloadHelper.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/system:system
function(managed_component_sources_ba04f88ed564 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_system_config_use_dispatch" "chip_system_config_use_sockets"
    "chip_with_nlfaultinjection"
  )
  _managed_component_check_inputs(
    "string" "chip_root" "chip_system_config_event_loop"
    "chip_system_layer_impl_config_file"
  )
  # //third_party/connectedhomeip/src/system/BUILD.gn:219
  set(_mc_value_1 "PlatformEventSupport.h" "RAIIMockClock.h" "SystemAlignSize.h" "SystemClock.cpp" "SystemClock.h" "SystemError.cpp" "SystemError.h" "SystemEvent.h" "SystemLayer.cpp" "SystemLayer.h" "SystemLayerImpl.h" "SystemMutex.cpp" "SystemMutex.h" "SystemPacketBuffer.cpp" "SystemPacketBuffer.h" "SystemPacketBufferInternal.h" "SystemStats.cpp" "SystemStats.h" "SystemTimer.cpp" "SystemTimer.h" "TLVPacketBufferBackingStore.cpp" "TLVPacketBufferBackingStore.h" "TimeSource.h" "WakeEvent.cpp" "WakeEvent.h")
  if("${MC_GN_chip_system_layer_impl_config_file}" STREQUAL "")
  # //third_party/connectedhomeip/src/system/BUILD.gn:261
  if("${MC_GN_chip_system_config_use_dispatch}" STREQUAL "true")
  # //third_party/connectedhomeip/src/system/BUILD.gn:262
  list(APPEND _mc_value_1 "${MC_GN_chip_root}/src/platform/Darwin/system/SystemLayerImpl${MC_GN_chip_system_config_event_loop}.h")
  else()
  # //third_party/connectedhomeip/src/system/BUILD.gn:264
  list(APPEND _mc_value_1 "SystemLayerImpl${MC_GN_chip_system_config_event_loop}.cpp" "SystemLayerImpl${MC_GN_chip_system_config_event_loop}.h")
  endif()
  endif()
  if("${MC_GN_chip_system_config_use_sockets}" STREQUAL "true")
  # //third_party/connectedhomeip/src/system/BUILD.gn:284
  list(APPEND _mc_value_1 "SocketEvents.h")
  endif()
  if("${MC_GN_chip_with_nlfaultinjection}" STREQUAL "true")
  # //third_party/connectedhomeip/src/system/BUILD.gn:292
  list(APPEND _mc_value_1 "SystemFaultInjection.cpp" "SystemFaultInjection.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/tracing:tracing
function(managed_component_sources_efa6427ee911 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/tracing/BUILD.gn:36
  set(_mc_value_1 "backend.h" "log_declares.h" "metric_event.h" "metric_keys.h" "metric_macros.h" "registry.cpp" "registry.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/transport:transport
function(managed_component_sources_d5fd3abda555 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_enable_transport_trace")
  # //third_party/connectedhomeip/src/transport/BUILD.gn:23
  set(_mc_value_1 "CryptoContext.cpp" "CryptoContext.h" "GroupPeerMessageCounter.cpp" "GroupPeerMessageCounter.h" "GroupSession.h" "MessageCounter.h" "MessageCounterManagerInterface.h" "PeerMessageCounter.h" "SecureMessageCodec.cpp" "SecureMessageCodec.h" "SecureSession.cpp" "SecureSession.h" "SecureSessionTable.cpp" "SecureSessionTable.h" "Session.cpp" "Session.h" "SessionConnectionDelegate.h" "SessionDelegate.h" "SessionHolder.cpp" "SessionHolder.h" "SessionManager.cpp" "SessionManager.h" "SessionMessageCounter.h" "SessionMessageDelegate.h" "SessionUpdateDelegate.h" "TracingStructs.h" "TransportMgr.h" "TransportMgrBase.cpp" "TransportMgrBase.h" "UnauthenticatedSessionTable.h")
  if("${MC_GN_chip_enable_transport_trace}" STREQUAL "true")
  # //third_party/connectedhomeip/src/transport/BUILD.gn:75
  list(APPEND _mc_value_1 "TraceMessage.cpp" "TraceMessage.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/transport/raw:raw
function(managed_component_sources_7a007300fff8 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_config_network_layer_ble" "chip_device_config_enable_wifipaf"
    "chip_enable_nfc_based_commissioning" "chip_inet_config_enable_tcp_endpoint"
  )
  # //third_party/connectedhomeip/src/transport/raw/BUILD.gn:27
  set(_mc_value_1 "Base.h" "MessageHeader.cpp" "MessageHeader.h" "PeerAddress.cpp" "PeerAddress.h" "Tuple.h" "UDP.cpp" "UDP.h")
  if("${MC_GN_chip_inet_config_enable_tcp_endpoint}" STREQUAL "true")
  # //third_party/connectedhomeip/src/transport/raw/BUILD.gn:39
  list(APPEND _mc_value_1 "ActiveTCPConnectionState.h" "TCP.cpp" "TCP.h" "TCPConfig.h")
  endif()
  if("${MC_GN_chip_config_network_layer_ble}" STREQUAL "true")
  # //third_party/connectedhomeip/src/transport/raw/BUILD.gn:48
  list(APPEND _mc_value_1 "BLE.cpp" "BLE.h")
  endif()
  if("${MC_GN_chip_device_config_enable_wifipaf}" STREQUAL "true")
  # //third_party/connectedhomeip/src/transport/raw/BUILD.gn:54
  list(APPEND _mc_value_1 "WiFiPAF.cpp" "WiFiPAF.h")
  endif()
  if("${MC_GN_chip_enable_nfc_based_commissioning}" STREQUAL "true")
  # //third_party/connectedhomeip/src/transport/raw/BUILD.gn:61
  list(APPEND _mc_value_1 "NFC.cpp" "NFC.h" "NfcApplicationDelegate.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/tracing/esp32_diagnostics:backend
function(managed_component_sources_a601ab7202b8 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/tracing/esp32_diagnostics/BUILD.gn:34
  set(_mc_value_1 "Counter.cpp" "Counter.h" "DiagnosticEntry.cpp" "DiagnosticEntry.h" "DiagnosticStorage.cpp" "DiagnosticStorage.h" "DiagnosticTracing.cpp" "DiagnosticTracing.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/platform/ESP32:ESP32
function(managed_component_sources_00fa3a93649b output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_bt_bluedroid_enabled" "chip_bt_nimble_enabled" "chip_enable_ble"
    "chip_enable_ble_controller" "chip_enable_ethernet" "chip_enable_openthread"
    "chip_enable_ota_requestor" "chip_enable_route_hook" "chip_enable_wifi"
    "chip_openthread_border_router" "chip_use_device_info_provider"
    "chip_use_esp32_ecdsa_peripheral" "chip_use_factory_data_provider"
    "chip_use_secure_cert_dac_provider"
  )
  _managed_component_check_inputs("string" "chip_mdns" "chip_memory_alloc_mode")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:45
  set(_mc_value_1 "../SingletonConfigurationManager.cpp" "CHIPDevicePlatformConfig.h" "CHIPDevicePlatformEvent.h" "ConfigurationManagerImpl.cpp" "ConfigurationManagerImpl.h" "ConnectivityManagerImpl.cpp" "ConnectivityManagerImpl.h" "DiagnosticDataProviderImpl.cpp" "DiagnosticDataProviderImpl.h" "ESP32Config.cpp" "ESP32Config.h" "ESP32Utils.cpp" "ESP32Utils.h" "KeyValueStoreManagerImpl.cpp" "KeyValueStoreManagerImpl.h" "PlatformManagerImpl.cpp" "PlatformManagerImpl.h" "SystemTimeSupport.cpp")
  if("${MC_GN_chip_memory_alloc_mode}" STREQUAL "internal")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:87
  list(APPEND _mc_value_1 "CHIPMem-PlatformInternal.cpp")
  else()
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:88
  if("${MC_GN_chip_memory_alloc_mode}" STREQUAL "external")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:89
  list(APPEND _mc_value_1 "CHIPMem-PlatformExternal.cpp")
  else()
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:91
  list(APPEND _mc_value_1 "CHIPMem-PlatformDefault.cpp")
  endif()
  endif()
  if("${MC_GN_chip_enable_ota_requestor}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:96
  list(APPEND _mc_value_1 "OTAImageProcessorImpl.cpp" "OTAImageProcessorImpl.h")
  endif()
  if("${MC_GN_chip_enable_ble}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:103
  list(APPEND _mc_value_1 "BLEManagerImpl.h")
  if("${MC_GN_chip_enable_ble_controller}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:105
  list(APPEND _mc_value_1 "ChipDeviceScanner.h")
  endif()
  if("${MC_GN_chip_bt_nimble_enabled}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:109
  list(APPEND _mc_value_1 "nimble/BLEManagerImpl.cpp")
  if("${MC_GN_chip_enable_ble_controller}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:111
  list(APPEND _mc_value_1 "nimble/ChipDeviceScanner.cpp" "nimble/blecent.h" "nimble/misc.c" "nimble/peer.c")
  endif()
  endif()
  if("${MC_GN_chip_bt_bluedroid_enabled}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:121
  list(APPEND _mc_value_1 "bluedroid/BLEManagerImpl.cpp")
  if("${MC_GN_chip_enable_ble_controller}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:123
  list(APPEND _mc_value_1 "bluedroid/ChipDeviceScanner.cpp")
  endif()
  endif()
  endif()
  if("${MC_GN_chip_enable_wifi}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:129
  list(APPEND _mc_value_1 "ConnectivityManagerImpl_WiFi.cpp" "NetworkCommissioningDriver.cpp" "NetworkCommissioningDriver.h")
  endif()
  if("${MC_GN_chip_mdns}" STREQUAL "platform")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:137
  list(APPEND _mc_value_1 "DnssdImpl.cpp")
  endif()
  if("${MC_GN_chip_enable_ethernet}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:141
  list(APPEND _mc_value_1 "ConnectivityManagerImpl_Ethernet.cpp" "NetworkCommissioningDriver_Ethernet.cpp")
  endif()
  set(_mc_value_2 true)
  if(NOT ("${MC_GN_chip_enable_ethernet}" STREQUAL "true"))
  set(_mc_value_2 "${MC_GN_chip_enable_wifi}")
  endif()
  if("${_mc_value_2}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:148
  if("${MC_GN_chip_mdns}" STREQUAL "platform")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:149
  list(APPEND _mc_value_1 "ESP32DnssdImpl.cpp" "ESP32DnssdImpl.h")
  endif()
  if("${MC_GN_chip_mdns}" STREQUAL "minimal")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:155
  list(APPEND _mc_value_1 "ESP32EndpointQueueFilter.h")
  endif()
  if("${MC_GN_chip_enable_route_hook}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:158
  list(APPEND _mc_value_1 "route_hook/ESP32RouteHook.c" "route_hook/ESP32RouteHook.h" "route_hook/ESP32RouteTable.c" "route_hook/ESP32RouteTable.h")
  endif()
  endif()
  if("${MC_GN_chip_enable_openthread}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:168
  list(APPEND _mc_value_1 "../OpenThread/GenericNetworkCommissioningThreadDriver.cpp" "../OpenThread/GenericNetworkCommissioningThreadDriver.h" "../OpenThread/OpenThreadUtils.cpp" "OpenthreadLauncher.cpp" "OpenthreadLauncher.h" "ThreadStackManagerImpl.cpp" "ThreadStackManagerImpl.h")
  if("${MC_GN_chip_mdns}" STREQUAL "platform")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:179
  list(APPEND _mc_value_1 "../OpenThread/OpenThreadDnssdImpl.cpp" "../OpenThread/OpenThreadDnssdImpl.h")
  endif()
  if("${MC_GN_chip_openthread_border_router}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:186
  list(APPEND _mc_value_1 "//third_party/connectedhomeip/src/platform/OpenThread/GenericThreadBorderRouterDelegate.cpp" "//third_party/connectedhomeip/src/platform/OpenThread/GenericThreadBorderRouterDelegate.h")
  endif()
  endif()
  if("${MC_GN_chip_use_factory_data_provider}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:195
  list(APPEND _mc_value_1 "ESP32FactoryDataProvider.cpp" "ESP32FactoryDataProvider.h")
  endif()
  if("${MC_GN_chip_use_device_info_provider}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:202
  list(APPEND _mc_value_1 "ESP32DeviceInfoProvider.cpp" "ESP32DeviceInfoProvider.h" "StaticESP32DeviceInfoProvider.cpp" "StaticESP32DeviceInfoProvider.h")
  endif()
  if("${MC_GN_chip_use_secure_cert_dac_provider}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:211
  list(APPEND _mc_value_1 "ESP32SecureCertDACProvider.cpp" "ESP32SecureCertDACProvider.h")
  endif()
  set(_mc_value_3 false)
  if("${MC_GN_chip_use_factory_data_provider}" STREQUAL "true")
  set(_mc_value_3 "${MC_GN_chip_use_secure_cert_dac_provider}")
  endif()
  if("${_mc_value_3}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:219
  list(APPEND _mc_value_1 "ESP32SecureCertDataProvider.cpp" "ESP32SecureCertDataProvider.h")
  endif()
  if("${MC_GN_chip_use_esp32_ecdsa_peripheral}" STREQUAL "true")
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:226
  list(APPEND _mc_value_1 "ESP32CHIPCryptoPAL.cpp" "ESP32CHIPCryptoPAL.h")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/platform/ESP32:logging
function(managed_component_sources_92d1a3c3010d output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/platform/ESP32/BUILD.gn:243
  set(_mc_value_1 "Logging.cpp")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/controller:controller
function(managed_component_sources_5eb8d5104282 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_build_controller_dynamic_server")
  set(_mc_includes "")
  if(("${MC_GN_chip_build_controller_dynamic_server}" STREQUAL "true"))
  list(APPEND _mc_includes "src/app/dynamic_server/mock_includes")
  endif()
  list(REMOVE_DUPLICATES _mc_includes)
  set(${output_prefix}_include_dirs "${_mc_includes}" PARENT_SCOPE)
  _managed_component_check_inputs(
    "bool" "chip_build_controller" "chip_enable_read_client"
    "chip_support_commissioning_in_controller"
  )
  # //third_party/connectedhomeip/src/controller/BUILD.gn:47
  set(_mc_value_1 "AbstractDnssdDiscoveryController.h" "AutoCommissioner.h" "CHIPCommissionableNodeController.h" "CHIPDeviceController.h" "CHIPDeviceControllerSystemState.h" "CommissioneeDeviceProxy.h" "CommissioningDelegate.h" "CommissioningWindowOpener.h" "CommissioningWindowParams.h" "CurrentFabricRemover.h" "DeviceDiscoveryDelegate.h" "DevicePairingDelegate.h" "ExampleOperationalCredentialsIssuer.h" "SetUpCodePairer.h")
  set(_mc_value_2 false)
  if("${MC_GN_chip_support_commissioning_in_controller}" STREQUAL "true")
  set(_mc_value_2 "${MC_GN_chip_build_controller}")
  endif()
  if("${_mc_value_2}" STREQUAL "true")
  # //third_party/connectedhomeip/src/controller/BUILD.gn:78
  list(APPEND _mc_value_1 "AbstractDnssdDiscoveryController.cpp" "AutoCommissioner.cpp" "CHIPCommissionableNodeController.cpp" "CHIPDeviceControllerFactory.cpp" "CHIPDeviceControllerFactory.h" "CommissioneeDeviceProxy.cpp" "CommissionerDiscoveryController.cpp" "CommissionerDiscoveryController.h" "CommissioningDelegate.cpp" "ExampleOperationalCredentialsIssuer.cpp" "SetUpCodePairer.cpp")
  if("${MC_GN_chip_enable_read_client}" STREQUAL "true")
  # //third_party/connectedhomeip/src/controller/BUILD.gn:96
  list(APPEND _mc_value_1 "CHIPDeviceController.cpp" "CommissioningWindowOpener.cpp" "CurrentFabricRemover.cpp")
  endif()
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/controller:nodatamodel
function(managed_component_sources_5c15ab5f8105 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_build_controller_dynamic_server")
  set(_mc_includes "")
  if(("${MC_GN_chip_build_controller_dynamic_server}" STREQUAL "true"))
  list(APPEND _mc_includes "src/app/dynamic_server/mock_includes")
  endif()
  list(REMOVE_DUPLICATES _mc_includes)
  set(${output_prefix}_include_dirs "${_mc_includes}" PARENT_SCOPE)
  # //third_party/connectedhomeip/src/controller/BUILD.gn:22
  set(_mc_value_1 "EmptyDataModelHandler.cpp")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns:address_policy
function(managed_component_sources_2e4f4e494422 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/BUILD.gn:73
  set(_mc_value_1 "AddressPolicy.cpp" "AddressPolicy.h" "ListenIterator.h" "ServerIPAddresses.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns:default_policy
function(managed_component_sources_f490845da822 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/BUILD.gn:87
  set(_mc_value_1 "AddressPolicy_DefaultImpl.cpp" "AddressPolicy_DefaultImpl.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns:minimal_mdns
function(managed_component_sources_88a605d0b81d output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_minmdns_high_verbosity")
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/BUILD.gn:126
  set(_mc_value_1 "Logging.h" "Parser.cpp" "Parser.h" "Query.h" "QueryBuilder.h" "QueryReplyFilter.h" "RecordData.cpp" "RecordData.h" "ResponseBuilder.h" "ResponseSender.cpp" "ResponseSender.h" "Server.cpp" "Server.h")
  if("${MC_GN_chip_minmdns_high_verbosity}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/BUILD.gn:143
  list(APPEND _mc_value_1 "Logging.cpp")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/core:core
function(managed_component_sources_5ee71767cce4 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/core/BUILD.gn:18
  set(_mc_value_1 "BytesRange.h" "Constants.h" "DnsHeader.h" "FlatAllocatedQName.h" "HeapQName.h" "QName.cpp" "QName.h" "QNameString.cpp" "QNameString.h" "RecordWriter.cpp" "RecordWriter.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/records:records
function(managed_component_sources_a43b1b11c0a8 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/records/BUILD.gn:18
  set(_mc_value_1 "IP.cpp" "IP.h" "Ptr.h" "ResourceRecord.cpp" "ResourceRecord.h" "Srv.h" "Txt.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/responders:responders
function(managed_component_sources_607e517d16ef output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/dnssd/minimal_mdns/responders/BUILD.gn:18
  set(_mc_value_1 "IP.cpp" "IP.h" "Ptr.h" "QueryResponder.cpp" "QueryResponder.h" "RecordResponder.h" "ReplyFilter.h" "Responder.h" "Srv.h" "Txt.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/shell:shell
function(managed_component_sources_cafa81c258d5 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "string" "chip_device_platform" "chip_shell_platform" "chip_target_style"
  )
  # //third_party/connectedhomeip/src/lib/shell/BUILD.gn:45
  set(_mc_value_1 "")
  if("${MC_GN_chip_target_style}" STREQUAL "unix")
  # //third_party/connectedhomeip/src/lib/shell/BUILD.gn:48
  list(APPEND _mc_value_1 "streamer_stdio.cpp")
  endif()
  set(_mc_value_2 true)
  if(NOT ("${MC_GN_chip_device_platform}" STREQUAL "esp32"))
  set(_mc_value_3 false)
  if("${MC_GN_chip_device_platform}" STREQUAL "external")
  _managed_component_compare_values("${MC_GN_chip_shell_platform}" "esp32" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_2 "${_mc_value_3}")
  endif()
  if("${_mc_value_2}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/shell/BUILD.gn:53
  list(APPEND _mc_value_1 "MainLoopESP32.cpp" "streamer_esp32.cpp")
  else()
  # //third_party/connectedhomeip/src/lib/shell/BUILD.gn:120
  list(APPEND _mc_value_1 "MainLoopDefault.cpp")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/shell:shell_core
function(managed_component_sources_221617a7181a output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/lib/shell/BUILD.gn:22
  set(_mc_value_1 "Command.h" "CommandSet.cpp" "CommandSet.h" "Commands.h" "Engine.cpp" "Engine.h" "SubShellCommand.h" "streamer.cpp" "streamer.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/shell/commands:commands
function(managed_component_sources_6ab960935056 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_enable_ble" "chip_enable_nfc_onboarding_payload"
    "chip_enable_ota_requestor" "chip_enable_wifi" "chip_system_config_provide_statistics"
  )
  # //third_party/connectedhomeip/src/lib/shell/commands/BUILD.gn:22
  set(_mc_value_1 "Help.cpp" "Help.h" "Meta.cpp")
  list(APPEND _mc_value_1 "Config.cpp" "Device.cpp" "OnboardingCodes.cpp")
  if("${MC_GN_chip_enable_wifi}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/shell/commands/BUILD.gn:39
  list(APPEND _mc_value_1 "WiFi.cpp" "WiFi.h")
  endif()
  set(_mc_value_2 false)
  if("${MC_GN_chip_enable_ble}" STREQUAL "true")
  set(_mc_value_2 "true")
  endif()
  if("${_mc_value_2}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/shell/commands/BUILD.gn:46
  list(APPEND _mc_value_1 "BLE.cpp")
  endif()
  set(_mc_value_3 false)
  if("${MC_GN_chip_enable_nfc_onboarding_payload}" STREQUAL "true")
  set(_mc_value_3 "true")
  endif()
  if("${_mc_value_3}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/shell/commands/BUILD.gn:50
  list(APPEND _mc_value_1 "NFC.cpp")
  endif()
  list(APPEND _mc_value_1 "Dns.cpp")
  set(_mc_value_4 false)
  if("${MC_GN_chip_enable_ota_requestor}" STREQUAL "true")
  set(_mc_value_4 "true")
  endif()
  set(_mc_value_5 false)
  if("${_mc_value_4}" STREQUAL "true")
  set(_mc_value_5 "true")
  endif()
  set(_mc_value_6 false)
  if("${_mc_value_5}" STREQUAL "true")
  set(_mc_value_6 "true")
  endif()
  if("${_mc_value_6}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/shell/commands/BUILD.gn:60
  list(APPEND _mc_value_1 "Ota.cpp")
  endif()
  if("${MC_GN_chip_system_config_provide_statistics}" STREQUAL "true")
  # //third_party/connectedhomeip/src/lib/shell/commands/BUILD.gn:64
  list(APPEND _mc_value_1 "Stat.cpp")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/icd/server:configuration-data
function(managed_component_sources_749b4bc9f487 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/icd/server/BUILD.gn:155
  set(_mc_value_1 "ICDConfigurationData.cpp" "ICDConfigurationData.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/icd/server:manager
function(managed_component_sources_9cf79d81c2c7 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/icd/server/BUILD.gn:95
  set(_mc_value_1 "ICDManager.cpp" "ICDManager.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/icd/server:monitoring-table
function(managed_component_sources_90a4e5ad1683 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/icd/server/BUILD.gn:143
  set(_mc_value_1 "ICDMonitoringTable.cpp" "ICDMonitoringTable.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/icd/server:notifier
function(managed_component_sources_60719b9c7563 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/icd/server/BUILD.gn:64
  set(_mc_value_1 "ICDNotifier.cpp" "ICDNotifier.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/icd/server:sender
function(managed_component_sources_1186184009d9 output_prefix)
  managed_component_assert_profile()
  # //third_party/connectedhomeip/src/app/icd/server/BUILD.gn:125
  set(_mc_value_1 "ICDCheckInSender.cpp" "ICDCheckInSender.h")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_sources "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/access:access_buildconfig
function(managed_component_850bca715339 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_enable_access_restrictions")
  # third_party/connectedhomeip/src/access/BUILD.gn:20
  set(_mc_value_1 "AccessBuildConfig.h")
  set(_mc_value_2 "access")
  set(_mc_value_3 "CHIP_CONFIG_USE_ACCESS_RESTRICTIONS=${MC_GN_chip_enable_access_restrictions}")
  set(_mc_value_4 ":access_config")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app/icd/server:icd-server-buildconfig
function(managed_component_8ea6fca45f6f output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_enable_icd_checkin" "chip_enable_icd_checkin_on_report_timeout"
    "chip_enable_icd_defer_activemode_thread_attach" "chip_enable_icd_dsls"
    "chip_enable_icd_lit" "chip_enable_icd_server"
    "chip_enable_icd_user_active_mode_trigger" "chip_icd_report_on_active_mode"
  )
  _managed_component_check_inputs("int" "icd_max_notification_subscribers")
  # third_party/connectedhomeip/src/app/icd/server/BUILD.gn:22
  set(_mc_value_1 "ICDServerBuildConfig.h")
  set(_mc_value_2 "app/icd/server")
  set(_mc_value_3 true)
  if(NOT ("${MC_GN_chip_enable_icd_lit}" STREQUAL "true"))
  set(_mc_value_3 "${MC_GN_chip_enable_icd_checkin}")
  endif()
  set(_mc_value_4 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  set(_mc_value_4 "${MC_GN_chip_enable_icd_user_active_mode_trigger}")
  endif()
  if("${_mc_value_4}" STREQUAL "true")
  # third_party/connectedhomeip/src/app/icd/server/BUILD.gn:27
  if(NOT ("${MC_GN_chip_enable_icd_server}" STREQUAL "true"))
  message(FATAL_ERROR "third_party/connectedhomeip/src/app/icd/server/BUILD.gn:27: upstream GN assertion failed")
  endif()
  endif()
  if("${MC_GN_chip_enable_icd_lit}" STREQUAL "true")
  # third_party/connectedhomeip/src/app/icd/server/BUILD.gn:31
  set(_mc_value_5 false)
  if("${MC_GN_chip_enable_icd_checkin}" STREQUAL "true")
  set(_mc_value_5 "${MC_GN_chip_enable_icd_user_active_mode_trigger}")
  endif()
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  message(FATAL_ERROR "third_party/connectedhomeip/src/app/icd/server/BUILD.gn:31: upstream GN assertion failed")
  endif()
  endif()
  if("${MC_GN_chip_enable_icd_dsls}" STREQUAL "true")
  # third_party/connectedhomeip/src/app/icd/server/BUILD.gn:35
  if(NOT ("${MC_GN_chip_enable_icd_lit}" STREQUAL "true"))
  message(FATAL_ERROR "third_party/connectedhomeip/src/app/icd/server/BUILD.gn:35: upstream GN assertion failed")
  endif()
  endif()
  set(_mc_value_6 "CHIP_CONFIG_ENABLE_ICD_SERVER=${MC_GN_chip_enable_icd_server}" "CHIP_CONFIG_ENABLE_ICD_LIT=${MC_GN_chip_enable_icd_lit}" "CHIP_CONFIG_ENABLE_ICD_CIP=${MC_GN_chip_enable_icd_checkin}" "CHIP_CONFIG_ENABLE_ICD_UAT=${MC_GN_chip_enable_icd_user_active_mode_trigger}" "CHIP_CONFIG_ENABLE_ICD_DSLS=${MC_GN_chip_enable_icd_dsls}" "ICD_REPORT_ON_ENTER_ACTIVE_MODE=${MC_GN_chip_icd_report_on_active_mode}" "ICD_MAX_NOTIFICATION_SUBSCRIBERS=${MC_GN_icd_max_notification_subscribers}" "CHIP_CONFIG_ENABLE_ICD_CHECK_IN_ON_REPORT_TIMEOUT=${MC_GN_chip_enable_icd_checkin_on_report_timeout}" "CHIP_CONFIG_ENABLE_ICD_DEFER_ACTIVEMODE_THREAD_ATTACH=${MC_GN_chip_enable_icd_defer_activemode_thread_attach}")
  set(_mc_value_7 ":icd-server-config")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_6}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/app:app_buildconfig
function(managed_component_3441a867be57 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_build_controller_dynamic_server" "chip_data_model_extra_logging"
    "chip_enable_busy_handling_for_operational_session_setup" "chip_enable_read_client"
    "chip_enable_session_resumption" "chip_im_force_fabric_quota_check"
    "chip_im_static_global_interaction_model_engine" "chip_persist_subscriptions"
    "chip_subscription_timeout_resumption" "chip_terms_and_conditions_required"
    "enable_im_pretty_print"
  )
  _managed_component_check_inputs(
    "int" "chip_access_control_policy_logging_verbosity"
    "non_spec_compliant_ota_action_delay_floor" "time_sync_enable_tsc_feature"
  )
  # third_party/connectedhomeip/src/app/BUILD.gn:66
  set(_mc_value_1 "AppBuildConfig.h")
  set(_mc_value_2 "app")
  set(_mc_value_3 "CHIP_CONFIG_IM_PRETTY_PRINT=${MC_GN_enable_im_pretty_print}" "CHIP_CONFIG_IM_FORCE_FABRIC_QUOTA_CHECK=${MC_GN_chip_im_force_fabric_quota_check}" "CHIP_CONFIG_ENABLE_SESSION_RESUMPTION=${MC_GN_chip_enable_session_resumption}" "CHIP_CONFIG_ACCESS_CONTROL_POLICY_LOGGING_VERBOSITY=${MC_GN_chip_access_control_policy_logging_verbosity}" "CHIP_CONFIG_PERSIST_SUBSCRIPTIONS=${MC_GN_chip_persist_subscriptions}" "CHIP_CONFIG_SUBSCRIPTION_TIMEOUT_RESUMPTION=${MC_GN_chip_subscription_timeout_resumption}" "CHIP_CONFIG_ENABLE_READ_CLIENT=${MC_GN_chip_enable_read_client}" "CHIP_CONFIG_STATIC_GLOBAL_INTERACTION_MODEL_ENGINE=${MC_GN_chip_im_static_global_interaction_model_engine}" "TIME_SYNC_ENABLE_TSC_FEATURE=${MC_GN_time_sync_enable_tsc_feature}" "NON_SPEC_COMPLIANT_OTA_ACTION_DELAY_FLOOR=${MC_GN_non_spec_compliant_ota_action_delay_floor}" "CHIP_DEVICE_CONFIG_DYNAMIC_SERVER=${MC_GN_chip_build_controller_dynamic_server}" "CHIP_CONFIG_ENABLE_BUSY_HANDLING_FOR_OPERATIONAL_SESSION_SETUP=${MC_GN_chip_enable_busy_handling_for_operational_session_setup}" "CHIP_CONFIG_DATA_MODEL_EXTRA_LOGGING=${MC_GN_chip_data_model_extra_logging}" "CHIP_CONFIG_TERMS_AND_CONDITIONS_REQUIRED=${MC_GN_chip_terms_and_conditions_required}")
  set(_mc_value_4 ":app_config")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/ble:ble_buildconfig
function(managed_component_64dac3cd67a0 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_config_network_layer_ble")
  _managed_component_check_inputs("string" "chip_ble_platform_config_include")
  # third_party/connectedhomeip/src/ble/BUILD.gn:29
  set(_mc_value_1 "BleBuildConfig.h")
  set(_mc_value_2 "ble")
  set(_mc_value_3 "CONFIG_NETWORK_LAYER_BLE=${MC_GN_chip_config_network_layer_ble}")
  if(NOT ("${MC_GN_chip_ble_platform_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/ble/BUILD.gn:39
  list(APPEND _mc_value_3 "BLE_PLATFORM_CONFIG_INCLUDE=${MC_GN_chip_ble_platform_config_include}")
  endif()
  set(_mc_value_4 ":ble_config_header")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/credentials:gen_build_time_header
function(managed_component_367c64b6ac35 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "update_last_known_good_time")
  _managed_component_check_inputs("string" "chip_root" "root_build_dir" "root_gen_dir")
  # third_party/connectedhomeip/src/credentials/BUILD.gn:28
  set(_mc_value_1 "${MC_GN_chip_root}/build/chip/write_build_time_header.py")
  set(_mc_value_2 "FirmwareBuildTime.h")
  set(_mc_value_3 "${MC_GN_root_gen_dir}/include")
  _managed_component_require_defined("_mc_value_3" "third_party/connectedhomeip/src/credentials/BUILD.gn: undefined conditional binding include_dir")
  _managed_component_require_defined("_mc_value_2" "third_party/connectedhomeip/src/credentials/BUILD.gn: undefined conditional binding header_file")
  set(_mc_value_4 "${_mc_value_3}/${_mc_value_2}")
  _managed_component_require_defined("_mc_value_3" "third_party/connectedhomeip/src/credentials/BUILD.gn: undefined conditional binding include_dir")
  file(RELATIVE_PATH _mc_value_5 "${MC_GN_root_build_dir}" "${_mc_value_3}")
  _managed_component_require_list_item("${_mc_value_5}" "third_party/connectedhomeip/src/credentials/BUILD.gn")
  set(_mc_value_6 "--output" "FirmwareBuildTime.h" "--gen-dir" "${_mc_value_5}")
  if("${MC_GN_update_last_known_good_time}" STREQUAL "true")
  # third_party/connectedhomeip/src/credentials/BUILD.gn:41
  list(APPEND _mc_value_6 "--use-current-time")
  endif()
  set(_mc_value_7 ":build_time_header")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_args "${_mc_value_6}" PARENT_SCOPE)
  set(${output_prefix}_outputs "${_mc_value_4}" PARENT_SCOPE)
  set(${output_prefix}_script "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/crypto:crypto_buildconfig
function(managed_component_74b5890c1dbb output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_crypto_psa_aead_single_part" "chip_crypto_psa_spake2p"
    "chip_with_trusty_os"
  )
  _managed_component_check_inputs(
    "string" "chip_crypto" "chip_crypto_keystore" "current_os"
  )
  # third_party/connectedhomeip/src/crypto/BUILD.gn:23
  unset(_mc_value_16)
  if("${MC_GN_chip_crypto}" STREQUAL "")
  # third_party/connectedhomeip/src/crypto/BUILD.gn:24
  set(_mc_value_1 true)
  if(NOT ("${MC_GN_current_os}" STREQUAL "android"))
  _managed_component_compare_values("${MC_GN_current_os}" "freertos" "==" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  set(_mc_value_3 true)
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  _managed_component_compare_values("${MC_GN_current_os}" "zephyr" "==" _mc_value_4)
  set(_mc_value_3 "${_mc_value_4}")
  endif()
  set(_mc_value_5 true)
  if(NOT ("${_mc_value_3}" STREQUAL "true"))
  _managed_component_compare_values("${MC_GN_current_os}" "webos" "==" _mc_value_6)
  set(_mc_value_5 "${_mc_value_6}")
  endif()
  set(_mc_value_7 true)
  if(NOT ("${_mc_value_5}" STREQUAL "true"))
  _managed_component_compare_values("${MC_GN_current_os}" "cmsis-rtos" "==" _mc_value_8)
  set(_mc_value_7 "${_mc_value_8}")
  endif()
  unset(_mc_value_15)
  if("${_mc_value_7}" STREQUAL "true")
  # third_party/connectedhomeip/src/crypto/BUILD.gn:27
  set(_mc_value_9 "mbedtls")
  set(_mc_value_15 "${_mc_value_9}")
  else()
  # third_party/connectedhomeip/src/crypto/BUILD.gn:28
  set(_mc_value_10 true)
  if(NOT ("${MC_GN_current_os}" STREQUAL "mac"))
  _managed_component_compare_values("${MC_GN_current_os}" "ios" "==" _mc_value_11)
  set(_mc_value_10 "${_mc_value_11}")
  endif()
  unset(_mc_value_14)
  if("${_mc_value_10}" STREQUAL "true")
  # third_party/connectedhomeip/src/crypto/BUILD.gn:29
  set(_mc_value_12 "boringssl")
  set(_mc_value_14 "${_mc_value_12}")
  else()
  # third_party/connectedhomeip/src/crypto/BUILD.gn:31
  set(_mc_value_13 "openssl")
  set(_mc_value_14 "${_mc_value_13}")
  endif()
  set(_mc_value_15 "${_mc_value_14}")
  endif()
  set(_mc_value_16 "${_mc_value_15}")
  else()
  set(_mc_value_16 "${MC_GN_chip_crypto}")
  endif()
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  set(_mc_value_17 true)
  if(NOT ("${_mc_value_16}" STREQUAL "mbedtls"))
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "psa" "==" _mc_value_18)
  set(_mc_value_17 "${_mc_value_18}")
  endif()
  set(_mc_value_19 true)
  if(NOT ("${_mc_value_17}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "openssl" "==" _mc_value_20)
  set(_mc_value_19 "${_mc_value_20}")
  endif()
  set(_mc_value_21 true)
  if(NOT ("${_mc_value_19}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "boringssl" "==" _mc_value_22)
  set(_mc_value_21 "${_mc_value_22}")
  endif()
  set(_mc_value_23 true)
  if(NOT ("${_mc_value_21}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "platform" "==" _mc_value_24)
  set(_mc_value_23 "${_mc_value_24}")
  endif()
  if(NOT ("${_mc_value_23}" STREQUAL "true"))
  message(FATAL_ERROR "third_party/connectedhomeip/src/crypto/BUILD.gn:35: upstream GN assertion failed")
  endif()
  unset(_mc_value_28)
  if("${MC_GN_chip_crypto_keystore}" STREQUAL "")
  # third_party/connectedhomeip/src/crypto/BUILD.gn:42
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  unset(_mc_value_27)
  if("${_mc_value_16}" STREQUAL "psa")
  # third_party/connectedhomeip/src/crypto/BUILD.gn:43
  set(_mc_value_25 "psa")
  set(_mc_value_27 "${_mc_value_25}")
  else()
  # third_party/connectedhomeip/src/crypto/BUILD.gn:45
  set(_mc_value_26 "raw")
  set(_mc_value_27 "${_mc_value_26}")
  endif()
  set(_mc_value_28 "${_mc_value_27}")
  else()
  set(_mc_value_28 "${MC_GN_chip_crypto_keystore}")
  endif()
  _managed_component_require_defined("_mc_value_28" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  set(_mc_value_29 true)
  if(NOT ("${_mc_value_28}" STREQUAL "psa"))
  _managed_component_require_defined("_mc_value_28" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  _managed_component_compare_values("${_mc_value_28}" "raw" "==" _mc_value_30)
  set(_mc_value_29 "${_mc_value_30}")
  endif()
  set(_mc_value_31 true)
  if(NOT ("${_mc_value_29}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_28" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  _managed_component_compare_values("${_mc_value_28}" "app" "==" _mc_value_32)
  set(_mc_value_31 "${_mc_value_32}")
  endif()
  if(NOT ("${_mc_value_31}" STREQUAL "true"))
  message(FATAL_ERROR "third_party/connectedhomeip/src/crypto/BUILD.gn:49: upstream GN assertion failed")
  endif()
  set(_mc_value_33 "CryptoBuildConfig.h")
  set(_mc_value_34 "crypto")
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "mbedtls" "==" _mc_value_35)
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "psa" "==" _mc_value_36)
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "openssl" "==" _mc_value_37)
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "boringssl" "==" _mc_value_38)
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto")
  _managed_component_compare_values("${_mc_value_16}" "platform" "==" _mc_value_39)
  _managed_component_require_defined("_mc_value_28" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  _managed_component_compare_values("${_mc_value_28}" "psa" "==" _mc_value_40)
  _managed_component_require_defined("_mc_value_28" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  _managed_component_compare_values("${_mc_value_28}" "raw" "==" _mc_value_41)
  _managed_component_require_defined("_mc_value_28" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore")
  _managed_component_compare_values("${_mc_value_28}" "app" "==" _mc_value_42)
  _managed_component_require_defined("_mc_value_35" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_mbedtls")
  _managed_component_require_defined("_mc_value_36" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_psa")
  _managed_component_require_defined("_mc_value_40" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore_psa")
  _managed_component_require_defined("_mc_value_41" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore_raw")
  _managed_component_require_defined("_mc_value_42" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_keystore_app")
  _managed_component_require_defined("_mc_value_37" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_openssl")
  _managed_component_require_defined("_mc_value_38" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_boringssl")
  _managed_component_require_defined("_mc_value_39" "third_party/connectedhomeip/src/crypto/BUILD.gn: undefined conditional binding chip_crypto_platform")
  set(_mc_value_43 "CHIP_CRYPTO_MBEDTLS=${_mc_value_35}" "CHIP_CRYPTO_PSA=${_mc_value_36}" "CHIP_CRYPTO_PSA_SPAKE2P=${MC_GN_chip_crypto_psa_spake2p}" "CHIP_CRYPTO_PSA_AEAD_SINGLE_PART=${MC_GN_chip_crypto_psa_aead_single_part}" "CHIP_CRYPTO_KEYSTORE_PSA=${_mc_value_40}" "CHIP_CRYPTO_KEYSTORE_RAW=${_mc_value_41}" "CHIP_CRYPTO_KEYSTORE_APP=${_mc_value_42}" "CHIP_CRYPTO_OPENSSL=${_mc_value_37}" "CHIP_CRYPTO_BORINGSSL=${_mc_value_38}" "CHIP_CRYPTO_PLATFORM=${_mc_value_39}" "CHIP_CRYPTO_TRUSTY_OS=${MC_GN_chip_with_trusty_os}")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_43}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_33}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_34}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/data-model-providers/codegen:processing-buildconfig
function(managed_component_e2fc45768fe1 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_enable_codegen_integration_lookup_errors")
  # third_party/connectedhomeip/src/data-model-providers/codegen/BUILD.gn:28
  set(_mc_value_1 "CodegenProcessingBuildConfig.h")
  set(_mc_value_2 "codegen")
  set(_mc_value_3 "CHIP_CODEGEN_CONFIG_ENABLE_CODEGEN_INTEGRATION_LOOKUP_ERRORS=${MC_GN_chip_enable_codegen_integration_lookup_errors}")
  set(_mc_value_4 ":processing-config")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/inet:inet_buildconfig
function(managed_component_c07bf06efb39 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_build_tests" "chip_inet_config_enable_ipv4"
    "chip_inet_config_enable_tcp_endpoint"
  )
  _managed_component_check_inputs(
    "string" "chip_inet_platform_config_include" "chip_inet_project_config_include"
    "chip_system_config_inet"
  )
  # third_party/connectedhomeip/src/inet/BUILD.gn:44
  set(_mc_value_1 "InetBuildConfig.h")
  set(_mc_value_2 "inet")
  set(_mc_value_3 "INET_CONFIG_TEST=${MC_GN_chip_build_tests}" "INET_CONFIG_ENABLE_IPV4=${MC_GN_chip_inet_config_enable_ipv4}" "INET_CONFIG_ENABLE_TCP_ENDPOINT=${MC_GN_chip_inet_config_enable_tcp_endpoint}" "INET_CONFIG_ENABLE_UDP_ENDPOINT=true" "HAVE_LWIP_RAW_BIND_NETIF=true")
  if(NOT ("${MC_GN_chip_inet_project_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/inet/BUILD.gn:56
  list(APPEND _mc_value_3 "INET_PROJECT_CONFIG_INCLUDE=${MC_GN_chip_inet_project_config_include}")
  endif()
  if(NOT ("${MC_GN_chip_inet_platform_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/inet/BUILD.gn:60
  list(APPEND _mc_value_3 "INET_PLATFORM_CONFIG_INCLUDE=${MC_GN_chip_inet_platform_config_include}")
  endif()
  list(APPEND _mc_value_3 "INET_TCP_END_POINT_IMPL_CONFIG_FILE=<inet/TCPEndPointImpl${MC_GN_chip_system_config_inet}.h>")
  list(APPEND _mc_value_3 "INET_UDP_END_POINT_IMPL_CONFIG_FILE=<inet/UDPEndPointImpl${MC_GN_chip_system_config_inet}.h>")
  set(_mc_value_4 ":inet_config_header")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/asn1:gen_asn1oid
function(managed_component_7c8064cae0bb output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "root_build_dir" "root_gen_dir")
  # third_party/connectedhomeip/src/lib/asn1/BUILD.gn:19
  set(_mc_value_1 "gen_asn1oid.py")
  set(_mc_value_2 "${MC_GN_root_gen_dir}/include/asn1/ASN1OID.h")
  _managed_component_require_defined("_mc_value_2" "third_party/connectedhomeip/src/lib/asn1/BUILD.gn: undefined conditional binding asn1oid_file")
  _managed_component_require_list_item("${_mc_value_2}" "third_party/connectedhomeip/src/lib/asn1/BUILD.gn")
  set(_mc_value_3 "${_mc_value_2}")
  _managed_component_require_defined("_mc_value_2" "third_party/connectedhomeip/src/lib/asn1/BUILD.gn: undefined conditional binding asn1oid_file")
  file(RELATIVE_PATH _mc_value_4 "${MC_GN_root_build_dir}" "${_mc_value_2}")
  set(_mc_value_5 "--output_file=")
  string(APPEND _mc_value_5 "${_mc_value_4}")
  _managed_component_require_list_item("${_mc_value_5}" "third_party/connectedhomeip/src/lib/asn1/BUILD.gn")
  set(_mc_value_6 "${_mc_value_5}")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_args "${_mc_value_6}" PARENT_SCOPE)
  set(${output_prefix}_outputs "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_script "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/core:chip_buildconfig
function(managed_component_7ef67049fb04 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_automation_logging" "chip_build_tests" "chip_build_tests_googletest"
    "chip_config_cancelable_has_info_string_field" "chip_config_enable_arg_parser"
    "chip_config_memory_debug_checks" "chip_config_memory_debug_dmalloc"
    "chip_config_minmdns_dynamic_operational_responder_list" "chip_config_short_error_str"
    "chip_detail_logging" "chip_enable_mrp_analytics" "chip_enable_sending_batch_commands"
    "chip_enable_transport_pw_trace" "chip_enable_transport_trace" "chip_error_logging"
    "chip_exchange_node_id_logging" "chip_progress_logging" "chip_pw_tokenizer_logging"
    "chip_target_is_big_endian" "chip_tlv_validate_char_string_on_read"
    "chip_tlv_validate_char_string_on_write"
  )
  _managed_component_check_inputs(
    "int" "chip_config_minmdns_max_parallel_resolves" "chip_log_message_max_size"
  )
  _managed_component_check_inputs("string" "chip_target_style")
  # third_party/connectedhomeip/src/lib/core/BUILD.gn:26
  set(_mc_value_1 "CHIPBuildConfig.h")
  set(_mc_value_2 "core")
  _managed_component_compare_values("${MC_GN_chip_target_style}" "unix" "==" _mc_value_3)
  _managed_component_compare_values("${MC_GN_chip_target_style}" "embedded" "==" _mc_value_4)
  set(_mc_value_5 "false")
  set(_mc_value_6 "true")
  set(_mc_value_7 true)
  if(NOT ("${MC_GN_chip_config_short_error_str}" STREQUAL "true"))
  _managed_component_require_defined("_mc_value_4" "third_party/connectedhomeip/src/lib/core/BUILD.gn: undefined conditional binding chip_target_style_embedded")
  set(_mc_value_7 "${_mc_value_4}")
  endif()
  _managed_component_require_defined("_mc_value_7" "third_party/connectedhomeip/src/lib/core/BUILD.gn: undefined conditional binding chip_config_short_error_str")
  _managed_component_require_defined("_mc_value_3" "third_party/connectedhomeip/src/lib/core/BUILD.gn: undefined conditional binding chip_target_style_unix")
  _managed_component_require_defined("_mc_value_4" "third_party/connectedhomeip/src/lib/core/BUILD.gn: undefined conditional binding chip_target_style_embedded")
  set(_mc_value_8 "CHIP_FUZZING_ENABLED=false" "CHIP_CONFIG_TEST=${MC_GN_chip_build_tests}" "CHIP_ERROR_LOGGING=${MC_GN_chip_error_logging}" "CHIP_PROGRESS_LOGGING=${MC_GN_chip_progress_logging}" "CHIP_DETAIL_LOGGING=${MC_GN_chip_detail_logging}" "CHIP_CONFIG_LOG_MESSAGE_MAX_SIZE=${MC_GN_chip_log_message_max_size}" "CHIP_AUTOMATION_LOGGING=${MC_GN_chip_automation_logging}" "CHIP_PW_TOKENIZER_LOGGING=${MC_GN_chip_pw_tokenizer_logging}" "CHIP_EXCHANGE_NODE_ID_LOGGING=${MC_GN_chip_exchange_node_id_logging}" "CHIP_CONFIG_SHORT_ERROR_STR=${_mc_value_7}" "CHIP_CONFIG_ENABLE_ARG_PARSER=${MC_GN_chip_config_enable_arg_parser}" "CHIP_TARGET_STYLE_UNIX=${_mc_value_3}" "CHIP_TARGET_STYLE_EMBEDDED=${_mc_value_4}" "CHIP_CONFIG_MEMORY_MGMT_MALLOC=false" "HAVE_MALLOC=false" "HAVE_FREE=false" "HAVE_NEW=false" "CHIP_CONFIG_MEMORY_MGMT_PLATFORM=true" "CHIP_CONFIG_MEMORY_DEBUG_CHECKS=${MC_GN_chip_config_memory_debug_checks}" "CHIP_CONFIG_MEMORY_DEBUG_DMALLOC=${MC_GN_chip_config_memory_debug_dmalloc}" "CHIP_CONFIG_PROVIDE_OBSOLESCENT_INTERFACES=false" "CHIP_CONFIG_TRANSPORT_TRACE_ENABLED=${MC_GN_chip_enable_transport_trace}" "CHIP_CONFIG_TRANSPORT_PW_TRACE_ENABLED=${MC_GN_chip_enable_transport_pw_trace}" "CHIP_CONFIG_MINMDNS_DYNAMIC_OPERATIONAL_RESPONDER_LIST=${MC_GN_chip_config_minmdns_dynamic_operational_responder_list}" "CHIP_CONFIG_MINMDNS_MAX_PARALLEL_RESOLVES=${MC_GN_chip_config_minmdns_max_parallel_resolves}" "CHIP_CONFIG_CANCELABLE_HAS_INFO_STRING_FIELD=${MC_GN_chip_config_cancelable_has_info_string_field}" "CHIP_CONFIG_BIG_ENDIAN_TARGET=${MC_GN_chip_target_is_big_endian}" "CHIP_CONFIG_TLV_VALIDATE_CHAR_STRING_ON_WRITE=${MC_GN_chip_tlv_validate_char_string_on_write}" "CHIP_CONFIG_TLV_VALIDATE_CHAR_STRING_ON_READ=${MC_GN_chip_tlv_validate_char_string_on_read}" "CHIP_CONFIG_COMMAND_SENDER_BUILTIN_SUPPORT_FOR_BATCHED_COMMANDS=${MC_GN_chip_enable_sending_batch_commands}" "CHIP_CONFIG_TEST_GOOGLETEST=${MC_GN_chip_build_tests_googletest}" "CHIP_CONFIG_MRP_ANALYTICS_ENABLED=${MC_GN_chip_enable_mrp_analytics}")
  set(_mc_value_9 ":chip_config_header")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_8}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lib/support:gen_chip_version
function(managed_component_975813516b68 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "int" "chip_version_major" "chip_version_minor" "chip_version_patch"
  )
  _managed_component_check_inputs(
    "string" "chip_root" "chip_version_extra" "root_build_dir" "root_gen_dir"
  )
  # third_party/connectedhomeip/src/lib/support/BUILD.gn:53
  set(_mc_value_1 "${MC_GN_chip_root}/scripts/gen_chip_version.py")
  set(_mc_value_2 "${MC_GN_root_gen_dir}/include/CHIPVersion.h")
  _managed_component_require_defined("_mc_value_2" "third_party/connectedhomeip/src/lib/support/BUILD.gn: undefined conditional binding version_file")
  _managed_component_require_list_item("${_mc_value_2}" "third_party/connectedhomeip/src/lib/support/BUILD.gn")
  set(_mc_value_3 "${_mc_value_2}")
  _managed_component_require_defined("_mc_value_2" "third_party/connectedhomeip/src/lib/support/BUILD.gn: undefined conditional binding version_file")
  file(RELATIVE_PATH _mc_value_4 "${MC_GN_root_build_dir}" "${_mc_value_2}")
  set(_mc_value_5 "--output_file=")
  string(APPEND _mc_value_5 "${_mc_value_4}")
  _managed_component_require_list_item("${_mc_value_5}" "third_party/connectedhomeip/src/lib/support/BUILD.gn")
  set(_mc_value_6 "${_mc_value_5}" "--chip_major=${MC_GN_chip_version_major}" "--chip_minor=${MC_GN_chip_version_minor}" "--chip_patch=${MC_GN_chip_version_patch}" "--chip_extra=${MC_GN_chip_version_extra}")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_args "${_mc_value_6}" PARENT_SCOPE)
  set(${output_prefix}_outputs "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_script "${_mc_value_1}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/lwip:lwip_buildconfig
function(managed_component_a4461c4739ee output_prefix)
  managed_component_assert_profile()
  # third_party/connectedhomeip/src/lwip/BUILD.gn:80
  set(_mc_value_1 "lwip_buildconfig.h")
  set(_mc_value_2 "lwip")
  set(_mc_value_3 "")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/platform:platform_buildconfig
function(managed_component_4368bda79f7f_variant_0 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "chip_device_platform")
  set(_mc_value_1 false)
  if("true" STREQUAL "true")
  _managed_component_compare_values("${MC_GN_chip_device_platform}" "external" "!=" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if(NOT ("${_mc_value_1}" STREQUAL "true"))
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  _managed_component_check_inputs(
    "bool" "chip_device_config_enable_dynamic_mrp_config"
    "chip_device_config_enable_joint_fabric" "chip_device_config_enable_wifipaf"
    "chip_device_config_run_as_root" "chip_device_config_thread_ftd"
    "chip_disable_platform_kvs" "chip_enable_additional_data_advertising"
    "chip_enable_ble" "chip_enable_nfc_based_commissioning"
    "chip_enable_nfc_onboarding_payload" "chip_enable_openthread"
    "chip_enable_ota_requestor" "chip_enable_wifi" "chip_openthread_border_router"
    "chip_use_transitional_commissionable_data_provider"
    "chip_use_transitional_device_instance_info_provider"
  )
  _managed_component_check_inputs(
    "int" "chip_device_config_thread_network_endpoint_id"
    "chip_max_discovered_ip_addresses"
  )
  _managed_component_check_inputs(
    "string" "chip_device_config_device_hardware_version_string"
    "chip_device_config_device_product_id" "chip_device_config_device_product_name"
    "chip_device_config_device_serial_number" "chip_device_config_device_software_version"
    "chip_device_config_device_software_version_string"
    "chip_device_config_device_vendor_id" "chip_device_config_device_vendor_name"
    "chip_device_config_firmware_build_date" "chip_device_config_firmware_build_time"
    "chip_device_platform_config_include" "chip_device_project_config_include" "chip_root"
    "chip_stack_lock_tracking"
  )
  # third_party/connectedhomeip/src/platform/BUILD.gn:116
  set(_mc_value_3 "CHIPDeviceBuildConfig.h")
  set(_mc_value_4 "platform")
  set(_mc_value_5 false)
  if("${MC_GN_chip_enable_wifi}" STREQUAL "true")
  set(_mc_value_5 "true")
  endif()
  _managed_component_compare_values("${MC_GN_chip_stack_lock_tracking}" "none" "!=" _mc_value_6)
  _managed_component_compare_values("${MC_GN_chip_stack_lock_tracking}" "fatal" "==" _mc_value_7)
  set(_mc_value_8 false)
  if("${MC_GN_chip_enable_openthread}" STREQUAL "true")
  set(_mc_value_8 "false")
  endif()
  _managed_component_require_defined("_mc_value_5" "third_party/connectedhomeip/src/platform/BUILD.gn: undefined conditional binding chip_device_config_enable_wpa")
  _managed_component_require_defined("_mc_value_8" "third_party/connectedhomeip/src/platform/BUILD.gn: undefined conditional binding chip_device_uses_otbr_posix_dbus")
  _managed_component_require_defined("_mc_value_6" "third_party/connectedhomeip/src/platform/BUILD.gn: undefined conditional binding chip_stack_lock_tracking_log")
  _managed_component_require_defined("_mc_value_7" "third_party/connectedhomeip/src/platform/BUILD.gn: undefined conditional binding chip_stack_lock_tracking_fatal")
  set(_mc_value_9 "CHIP_DEVICE_CONFIG_ENABLE_WPA=${_mc_value_5}" "CHIP_ENABLE_OPENTHREAD=${MC_GN_chip_enable_openthread}" "CHIP_DEVICE_CONFIG_THREAD_FTD=${MC_GN_chip_device_config_thread_ftd}" "CHIP_DEVICE_CONFIG_THREAD_BORDER_ROUTER=${MC_GN_chip_openthread_border_router}" "CHIP_DEVICE_CONFIG_USES_OTBR_POSIX_DBUS_STACK=${_mc_value_8}" "CHIP_STACK_LOCK_TRACKING_ENABLED=${_mc_value_6}" "CHIP_STACK_LOCK_TRACKING_ERROR_FATAL=${_mc_value_7}" "CHIP_ENABLE_ADDITIONAL_DATA_ADVERTISING=${MC_GN_chip_enable_additional_data_advertising}" "CHIP_DEVICE_CONFIG_RUN_AS_ROOT=${MC_GN_chip_device_config_run_as_root}" "CHIP_DISABLE_PLATFORM_KVS=${MC_GN_chip_disable_platform_kvs}" "CHIP_USE_TRANSITIONAL_COMMISSIONABLE_DATA_PROVIDER=${MC_GN_chip_use_transitional_commissionable_data_provider}" "CHIP_USE_TRANSITIONAL_DEVICE_INSTANCE_INFO_PROVIDER=${MC_GN_chip_use_transitional_device_instance_info_provider}" "CHIP_DEVICE_CONFIG_ENABLE_DYNAMIC_MRP_CONFIG=${MC_GN_chip_device_config_enable_dynamic_mrp_config}" "CHIP_DEVICE_CONFIG_ENABLE_WIFIPAF=${MC_GN_chip_device_config_enable_wifipaf}" "CHIP_DEVICE_CONFIG_ENABLE_JOINT_FABRIC=${MC_GN_chip_device_config_enable_joint_fabric}")
  set(_mc_value_10 "${MC_GN_chip_root}/src/app/icd/server:icd-server-config")
  set(_mc_value_11 true)
  if(NOT ("false" STREQUAL "true"))
  _managed_component_compare_values("${MC_GN_chip_device_platform}" "esp32" "==" _mc_value_12)
  set(_mc_value_11 "${_mc_value_12}")
  endif()
  if("${_mc_value_11}" STREQUAL "true")
  # third_party/connectedhomeip/src/platform/BUILD.gn:156
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_ENABLE_CHIPOBLE=${MC_GN_chip_enable_ble}")
  endif()
  if("${MC_GN_chip_enable_nfc_onboarding_payload}" STREQUAL "true")
  # third_party/connectedhomeip/src/platform/BUILD.gn:160
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_ENABLE_NFC_ONBOARDING_PAYLOAD=1" "CONFIG_CHIP_NFC_ONBOARDING_PAYLOAD=1")
  endif()
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_ENABLE_OTA_REQUESTOR=${MC_GN_chip_enable_ota_requestor}")
  if("${MC_GN_chip_enable_nfc_based_commissioning}" STREQUAL "true")
  # third_party/connectedhomeip/src/platform/BUILD.gn:171
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_ENABLE_NFC_BASED_COMMISSIONING=1")
  endif()
  if(NOT ("${MC_GN_chip_device_project_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:175
  list(APPEND _mc_value_9 "CHIP_DEVICE_PROJECT_CONFIG_INCLUDE=${MC_GN_chip_device_project_config_include}")
  endif()
  if(NOT ("${MC_GN_chip_device_platform_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:178
  list(APPEND _mc_value_9 "CHIP_DEVICE_PLATFORM_CONFIG_INCLUDE=${MC_GN_chip_device_platform_config_include}")
  endif()
  if(NOT ("${MC_GN_chip_device_config_firmware_build_date}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:182
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_FIRWMARE_BUILD_DATE=\"${MC_GN_chip_device_config_firmware_build_date}\"")
  endif()
  if(NOT ("${MC_GN_chip_device_config_firmware_build_time}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:185
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_FIRMWARE_BUILD_TIME=\"${MC_GN_chip_device_config_firmware_build_time}\"")
  endif()
  unset(_mc_value_15)
  if("${MC_GN_chip_device_platform}" STREQUAL "esp32")
  # third_party/connectedhomeip/src/platform/BUILD.gn:207
  set(_mc_value_13 "ESP32")
  list(APPEND _mc_value_9 "CHIP_DEVICE_LAYER_TARGET=ESP32")
  set(_mc_value_15 "${_mc_value_13}")
  else()
  # third_party/connectedhomeip/src/platform/BUILD.gn:325
  set(_mc_value_14 "")
  set(_mc_value_15 "${_mc_value_14}")
  endif()
  _managed_component_require_defined("_mc_value_15" "third_party/connectedhomeip/src/platform/BUILD.gn: undefined conditional binding device_layer_target_define")
  if(NOT (NOT ("${_mc_value_15}" STREQUAL "")))
  message(FATAL_ERROR "third_party/connectedhomeip/src/platform/BUILD.gn:328: upstream GN assertion failed")
  endif()
  set(_mc_value_16 "false")
  set(_mc_value_17 "CC13X4_26X4" "CC32XX" "DARWIN" "EFR32" "ESP32" "PSOC6" "LINUX" "TIZEN" "NRFCONNECT" "QPG" "NXP" "TELINK" "BL602" "BL616" "BL702" "BL702L" "FAKE" "ANDROID" "AMEBA" "REALTEK_BEE" "REALTEK_ZEPHYR" "CYW30739" "WEBOS" "MW320" "ZEPHYR" "BEKEN" "MT793X" "OPEN_IOT_SDK" "ASR" "STM32" "NUTTX")
  _managed_component_require_defined("_mc_value_17" "third_party/connectedhomeip/src/platform/BUILD.gn: undefined conditional binding possible_device_layer_target_defines")
  foreach(_mc_value_18 IN LISTS _mc_value_17)
  # third_party/connectedhomeip/src/platform/BUILD.gn:367
  _managed_component_require_defined("_mc_value_15" "third_party/connectedhomeip/src/platform/BUILD.gn: undefined conditional binding device_layer_target_define")
  if("${_mc_value_18}" STREQUAL "${_mc_value_15}")
  # third_party/connectedhomeip/src/platform/BUILD.gn:368
  set(_mc_value_16 "true")
  list(APPEND _mc_value_9 "CHIP_DEVICE_LAYER_TARGET_${_mc_value_18}=1")
  else()
  # third_party/connectedhomeip/src/platform/BUILD.gn:373
  list(APPEND _mc_value_9 "CHIP_DEVICE_LAYER_TARGET_${_mc_value_18}=0")
  endif()
  endforeach()
  _managed_component_require_defined("_mc_value_16" "third_party/connectedhomeip/src/platform/BUILD.gn: undefined conditional binding found_device_layer_target_define")
  if(NOT ("${_mc_value_16}" STREQUAL "true"))
  message(FATAL_ERROR "third_party/connectedhomeip/src/platform/BUILD.gn:378: upstream GN assertion failed")
  endif()
  if(NOT ("${MC_GN_chip_device_config_device_software_version}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:383
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_DEVICE_SOFTWARE_VERSION=${MC_GN_chip_device_config_device_software_version}")
  endif()
  if(NOT ("${MC_GN_chip_device_config_device_software_version_string}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:387
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_DEVICE_SOFTWARE_VERSION_STRING=\"${MC_GN_chip_device_config_device_software_version_string}\"")
  endif()
  if(NOT ("${MC_GN_chip_device_config_device_vendor_id}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:391
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_DEVICE_VENDOR_ID=${MC_GN_chip_device_config_device_vendor_id}")
  endif()
  if(NOT ("${MC_GN_chip_device_config_device_product_id}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:395
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_DEVICE_PRODUCT_ID=${MC_GN_chip_device_config_device_product_id}")
  endif()
  if(NOT ("${MC_GN_chip_device_config_device_vendor_name}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:399
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_DEVICE_VENDOR_NAME=\"${MC_GN_chip_device_config_device_vendor_name}\"")
  endif()
  if(NOT ("${MC_GN_chip_device_config_device_product_name}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:403
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_DEVICE_PRODUCT_NAME=\"${MC_GN_chip_device_config_device_product_name}\"")
  endif()
  if(NOT ("${MC_GN_chip_device_config_device_hardware_version_string}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:407
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_DEFAULT_DEVICE_HARDWARE_VERSION_STRING=\"${MC_GN_chip_device_config_device_hardware_version_string}\"")
  endif()
  if(NOT ("${MC_GN_chip_device_config_device_serial_number}" STREQUAL ""))
  # third_party/connectedhomeip/src/platform/BUILD.gn:411
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_TEST_SERIAL_NUMBER=\"${MC_GN_chip_device_config_device_serial_number}\"")
  endif()
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_MAX_DISCOVERED_IP_ADDRESSES=${MC_GN_chip_max_discovered_ip_addresses}")
  set(_mc_value_19 false)
  if("${MC_GN_chip_enable_openthread}" STREQUAL "true")
  set(_mc_value_19 "true")
  endif()
  set(_mc_value_20 false)
  if("${_mc_value_19}" STREQUAL "true")
  set(_mc_value_20 "true")
  endif()
  set(_mc_value_21 false)
  if("${_mc_value_20}" STREQUAL "true")
  set(_mc_value_21 "true")
  endif()
  if("${_mc_value_21}" STREQUAL "true")
  # third_party/connectedhomeip/src/platform/BUILD.gn:418
  list(APPEND _mc_value_9 "CHIP_DEVICE_CONFIG_THREAD_NETWORK_ENDPOINT_ID=${MC_GN_chip_device_config_thread_network_endpoint_id}")
  endif()
  set(_mc_value_22 ":platform_config_header" "${MC_GN_chip_root}/src/ble:ble_config_header" "${MC_GN_chip_root}/src/system:system_config_header")
  if("${MC_GN_chip_enable_nfc_based_commissioning}" STREQUAL "true")
  # third_party/connectedhomeip/src/platform/BUILD.gn:428
  list(APPEND _mc_value_22 "${MC_GN_chip_root}/src/nfc:nfc_config_header")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_9}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_4}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/platform:platform_buildconfig
function(managed_component_4368bda79f7f_variant_1 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("string" "chip_device_platform")
  set(_mc_value_1 false)
  if("true" STREQUAL "true")
  _managed_component_compare_values("${MC_GN_chip_device_platform}" "external" "!=" _mc_value_2)
  set(_mc_value_1 "${_mc_value_2}")
  endif()
  if("${_mc_value_1}" STREQUAL "true")
  set(${output_prefix}_enabled false PARENT_SCOPE)
  return()
  endif()
  _managed_component_check_inputs("string" "chip_platform_target")
  # third_party/connectedhomeip/src/platform/BUILD.gn:447
  set(_mc_value_3 "${MC_GN_chip_platform_target}:platform_buildconfig")
  set(${output_prefix}_enabled true PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/platform:platform_buildconfig
function(managed_component_4368bda79f7f output_prefix)
  set(_mc_matches 0)
  set(_mc_variant_defines "")
  set(_mc_variant_header "")
  set(_mc_variant_header_dir "")
  managed_component_4368bda79f7f_variant_0(_mc_variant)
  if(_mc_variant_enabled)
    math(EXPR _mc_matches "${_mc_matches} + 1")
    set(${output_prefix}_enabled true PARENT_SCOPE)
    set(${output_prefix}_defines "${_mc_variant_defines}" PARENT_SCOPE)
    set(${output_prefix}_header "${_mc_variant_header}" PARENT_SCOPE)
    set(${output_prefix}_header_dir "${_mc_variant_header_dir}" PARENT_SCOPE)
  endif()
  set(_mc_variant_defines "")
  set(_mc_variant_header "")
  set(_mc_variant_header_dir "")
  managed_component_4368bda79f7f_variant_1(_mc_variant)
  if(_mc_variant_enabled)
    math(EXPR _mc_matches "${_mc_matches} + 1")
    # A GN group delegates the output to its dependencies.
    set(${output_prefix}_enabled false PARENT_SCOPE)
  endif()
  if(_mc_matches GREATER 1)
    message(FATAL_ERROR "Multiple GN definitions are active: //third_party/connectedhomeip/src/platform:platform_buildconfig")
  elseif(_mc_matches EQUAL 0)
    set(${output_prefix}_enabled false PARENT_SCOPE)
  endif()
endfunction()

# //third_party/connectedhomeip/src/setup_payload:additional_data_payload_buildconfig
function(managed_component_967b982477e8 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "chip_enable_rotating_device_id")
  # third_party/connectedhomeip/src/setup_payload/BUILD.gn:25
  set(_mc_value_1 "CHIPAdditionalDataPayloadBuildConfig.h")
  set(_mc_value_2 "setup_payload")
  set(_mc_value_3 "CHIP_ENABLE_ROTATING_DEVICE_ID=${MC_GN_chip_enable_rotating_device_id}")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/system:system_buildconfig
function(managed_component_789e0b255091 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs(
    "bool" "chip_build_tests" "chip_enable_thread_safety_checks"
    "chip_system_config_provide_statistics" "chip_system_config_use_dispatch"
    "chip_system_config_use_libev" "chip_system_config_use_lwip"
    "chip_system_config_use_network_framework"
    "chip_system_config_use_openthread_inet_endpoints" "chip_system_config_use_sockets"
    "chip_with_nlfaultinjection"
  )
  _managed_component_check_inputs(
    "string" "chip_platform_config_include" "chip_project_config_include"
    "chip_system_config_clock" "chip_system_config_event_loop"
    "chip_system_config_locking" "chip_system_layer_impl_config_file"
    "chip_system_platform_config_include" "chip_system_project_config_include"
    "current_os"
  )
  # third_party/connectedhomeip/src/system/BUILD.gn:80
  set(_mc_value_1 "SystemBuildConfig.h")
  set(_mc_value_2 "system")
  set(_mc_value_3 "true")
  _managed_component_compare_values("${MC_GN_chip_system_config_locking}" "posix" "==" _mc_value_4)
  _managed_component_compare_values("${MC_GN_chip_system_config_locking}" "freertos" "==" _mc_value_5)
  _managed_component_compare_values("${MC_GN_chip_system_config_locking}" "cmsis-rtos" "==" _mc_value_6)
  _managed_component_compare_values("${MC_GN_chip_system_config_locking}" "zephyr" "==" _mc_value_7)
  _managed_component_compare_values("${MC_GN_chip_system_config_locking}" "none" "==" _mc_value_8)
  _managed_component_compare_values("${MC_GN_chip_system_config_clock}" "clock_gettime" "==" _mc_value_9)
  _managed_component_require_defined("_mc_value_9" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding have_clock_gettime")
  set(_mc_value_10 "${_mc_value_9}")
  _managed_component_compare_values("${MC_GN_chip_system_config_clock}" "gettimeofday" "==" _mc_value_11)
  _managed_component_require_defined("_mc_value_4" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding chip_system_config_posix_locking")
  _managed_component_require_defined("_mc_value_5" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding chip_system_config_freertos_locking")
  _managed_component_require_defined("_mc_value_6" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding chip_system_config_cmsis_rtos_locking")
  _managed_component_require_defined("_mc_value_7" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding chip_system_config_zephyr_locking")
  _managed_component_require_defined("_mc_value_8" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding chip_system_config_no_locking")
  _managed_component_require_defined("_mc_value_9" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding have_clock_gettime")
  _managed_component_require_defined("_mc_value_10" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding have_clock_settime")
  _managed_component_require_defined("_mc_value_11" "third_party/connectedhomeip/src/system/BUILD.gn: undefined conditional binding have_gettimeofday")
  set(_mc_value_12 "CONFIG_DEVICE_LAYER=true" "CHIP_SYSTEM_CONFIG_TEST=${MC_GN_chip_build_tests}" "CHIP_WITH_NLFAULTINJECTION=${MC_GN_chip_with_nlfaultinjection}" "CHIP_SYSTEM_CONFIG_USE_DISPATCH=${MC_GN_chip_system_config_use_dispatch}" "CHIP_SYSTEM_CONFIG_USE_LIBEV=${MC_GN_chip_system_config_use_libev}" "CHIP_SYSTEM_CONFIG_USE_LWIP=${MC_GN_chip_system_config_use_lwip}" "CHIP_SYSTEM_CONFIG_USE_OPENTHREAD_ENDPOINT=${MC_GN_chip_system_config_use_openthread_inet_endpoints}" "CHIP_SYSTEM_CONFIG_USE_SOCKETS=${MC_GN_chip_system_config_use_sockets}" "CHIP_SYSTEM_CONFIG_USE_NETWORK_FRAMEWORK=${MC_GN_chip_system_config_use_network_framework}" "CHIP_SYSTEM_CONFIG_POSIX_LOCKING=${_mc_value_4}" "CHIP_SYSTEM_CONFIG_FREERTOS_LOCKING=${_mc_value_5}" "CHIP_SYSTEM_CONFIG_CMSIS_RTOS_LOCKING=${_mc_value_6}" "CHIP_SYSTEM_CONFIG_ZEPHYR_LOCKING=${_mc_value_7}" "CHIP_SYSTEM_CONFIG_NO_LOCKING=${_mc_value_8}" "CHIP_SYSTEM_CONFIG_PROVIDE_STATISTICS=${MC_GN_chip_system_config_provide_statistics}" "HAVE_CLOCK_GETTIME=${_mc_value_9}" "HAVE_CLOCK_SETTIME=${_mc_value_10}" "HAVE_GETTIMEOFDAY=${_mc_value_11}" "HAVE_SYS_TIME_H=true" "HAVE_NETINET_ICMP6_H=true" "HAVE_ICMP6_FILTER=true" "CONFIG_HAVE_VCBPRINTF=false" "HAVE_SYS_SOCKET_H=${MC_GN_chip_system_config_use_sockets}")
  if(NOT ("${MC_GN_chip_project_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/system/BUILD.gn:121
  list(APPEND _mc_value_12 "CHIP_PROJECT_CONFIG_INCLUDE=${MC_GN_chip_project_config_include}")
  endif()
  if(NOT ("${MC_GN_chip_platform_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/system/BUILD.gn:124
  list(APPEND _mc_value_12 "CHIP_PLATFORM_CONFIG_INCLUDE=${MC_GN_chip_platform_config_include}")
  endif()
  if(NOT ("${MC_GN_chip_system_project_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/system/BUILD.gn:128
  list(APPEND _mc_value_12 "SYSTEM_PROJECT_CONFIG_INCLUDE=${MC_GN_chip_system_project_config_include}")
  endif()
  if(NOT ("${MC_GN_chip_system_platform_config_include}" STREQUAL ""))
  # third_party/connectedhomeip/src/system/BUILD.gn:133
  list(APPEND _mc_value_12 "SYSTEM_PLATFORM_CONFIG_INCLUDE=${MC_GN_chip_system_platform_config_include}")
  endif()
  if("${MC_GN_chip_enable_thread_safety_checks}" STREQUAL "true")
  # third_party/connectedhomeip/src/system/BUILD.gn:138
  list(APPEND _mc_value_12 "SYSTEM_ENABLE_CLANG_THREAD_SAFETY_ANALYSIS=1")
  endif()
  if(NOT ("${MC_GN_chip_system_layer_impl_config_file}" STREQUAL ""))
  # third_party/connectedhomeip/src/system/BUILD.gn:142
  list(APPEND _mc_value_12 "CHIP_SYSTEM_LAYER_IMPL_CONFIG_FILE=${MC_GN_chip_system_layer_impl_config_file}")
  else()
  # third_party/connectedhomeip/src/system/BUILD.gn:144
  list(APPEND _mc_value_12 "CHIP_SYSTEM_LAYER_IMPL_CONFIG_FILE=<system/SystemLayerImpl${MC_GN_chip_system_config_event_loop}.h>")
  endif()
  set(_mc_value_13 false)
  if("${MC_GN_chip_system_config_use_sockets}" STREQUAL "true")
  _managed_component_compare_values("${MC_GN_current_os}" "zephyr" "!=" _mc_value_14)
  set(_mc_value_13 "${_mc_value_14}")
  endif()
  set(_mc_value_15 true)
  if(NOT ("${_mc_value_13}" STREQUAL "true"))
  set(_mc_value_15 "${MC_GN_chip_system_config_use_network_framework}")
  endif()
  if("${_mc_value_15}" STREQUAL "true")
  # third_party/connectedhomeip/src/system/BUILD.gn:149
  list(APPEND _mc_value_12 "CHIP_SYSTEM_CONFIG_MULTICAST_HOMING=1")
  else()
  # third_party/connectedhomeip/src/system/BUILD.gn:151
  list(APPEND _mc_value_12 "CHIP_SYSTEM_CONFIG_MULTICAST_HOMING=0")
  endif()
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_12}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()
# //third_party/connectedhomeip/src/tracing:tracing_buildconfig
function(managed_component_b9d6c66d4578 output_prefix)
  managed_component_assert_profile()
  _managed_component_check_inputs("bool" "matter_enable_tracing_support")
  # third_party/connectedhomeip/src/tracing/BUILD.gn:22
  set(_mc_value_1 "build_config.h")
  set(_mc_value_2 "matter/tracing")
  set(_mc_value_3 "MATTER_TRACING_ENABLED=${MC_GN_matter_enable_tracing_support}")
  set(${output_prefix}_enabled true PARENT_SCOPE)
  set(${output_prefix}_defines "${_mc_value_3}" PARENT_SCOPE)
  set(${output_prefix}_header "${_mc_value_1}" PARENT_SCOPE)
  set(${output_prefix}_header_dir "${_mc_value_2}" PARENT_SCOPE)
endfunction()

# Reuse the upstream writer, including bool normalization and quoting rules.
function(managed_component_write_header prefix output_directory rulename python)
  set(_mc_header "${${prefix}_header_dir}/${${prefix}_header}")
  if(_mc_header MATCHES "(^/|(^|/)[.][.](/|$))")
    message(FATAL_ERROR "Unsafe generated header path: ${_mc_header}")
  endif()
  get_filename_component(_mc_directory "${output_directory}/${_mc_header}" DIRECTORY)
  file(MAKE_DIRECTORY "${_mc_directory}")
  set(_mc_response "--defines")
  foreach(_mc_definition IN LISTS ${prefix}_defines)
    string(REPLACE "'" "'\"'\"'" _mc_quoted "${_mc_definition}")
    string(APPEND _mc_response " '${_mc_quoted}'")
  endforeach()
  set(_mc_response_path "${output_directory}/${_mc_header}.rsp")
  file(WRITE "${_mc_response_path}" "${_mc_response}\n")
  set(_mc_staged_directory "${output_directory}/.managed-component-tmp")
  get_filename_component(_mc_staged_parent "${_mc_staged_directory}/${_mc_header}" DIRECTORY)
  file(MAKE_DIRECTORY "${_mc_staged_parent}")
  execute_process(COMMAND "${python}" "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/write_buildconfig_header.py"
    --output "${_mc_header}" --rulename "${rulename}" --gen-dir "${_mc_staged_directory}"
    --definitions "${_mc_response_path}" RESULT_VARIABLE _mc_result ERROR_VARIABLE _mc_error)
  if(NOT _mc_result STREQUAL "0")
    message(FATAL_ERROR "Upstream header writer failed: ${_mc_error}")
  endif()
  # COPYONLY preserves the destination timestamp when the bytes are unchanged.
  configure_file("${_mc_staged_directory}/${_mc_header}" "${output_directory}/${_mc_header}" COPYONLY)
  file(REMOVE "${_mc_staged_directory}/${_mc_header}")
endfunction()
