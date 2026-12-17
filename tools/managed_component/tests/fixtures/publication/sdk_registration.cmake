if(NOT DEFINED ENV{ESP_MATTER_PATH})
  message(FATAL_ERROR "Native SDK context is missing")
endif()
set(native_sources ".")
set(native_exclusions "")
if(CONFIG_FEATURE)
  list(APPEND native_exclusions "disabled.c")
endif()
if(CONFIG_EXPLICIT_FILES)
  set(native_files "component.c")
endif()
# Formatting and comment text must not change registration discovery: idf_component_register(
IDF_COMPONENT_REGISTER (
  SRC_DIRS ${native_sources} EXCLUDE_SRCS ${native_exclusions}
  INCLUDE_DIRS "." PRIV_INCLUDE_DIRS "." SRCS ${native_files} REQUIRES chip json sample
  LDFRAGMENTS "linker.lf")
target_compile_definitions(${COMPONENT_LIB} INTERFACE SDK_OPTIONS_APPLIED=1)
