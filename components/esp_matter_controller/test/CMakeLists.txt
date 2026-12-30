set(MATTER_SDK_PATH $ENV{ESP_MATTER_PATH}/connectedhomeip/connectedhomeip)
set(CERT_DIR "${MATTER_SDK_PATH}/credentials/test/revoked-attestation-certificates")
set(SRC_DIR "../attestation_verification")

set(srcs_list "da_revocation_check.cpp"
              "da_revocation_delegate.cpp")

# The unit test app is a Matter server, so the controller component does not build the commissioner sources.
# Build the sources under test here. da_revocation_delegate.cpp includes esp_matter_da_revocation_delegate.cpp.
if (NOT CONFIG_ESP_MATTER_COMMISSIONER_ENABLE)
    list(APPEND srcs_list "${SRC_DIR}/esp_matter_da_revocation_check.cpp"
                          "${SRC_DIR}/utils/attestation_verification_utils.cpp"
                          "${SRC_DIR}/utils/http_client_get.cpp")
endif()

# Test certificates and CRLs of connectedhomeip.
set(der_files "${CERT_DIR}/Chip-Test-PAA-FFF1-Cert.der"
              "${CERT_DIR}/Chip-Test-PAA-FFF1-CRL.der"
              "${CERT_DIR}/Chip-Test-PAI-FFF1-noPID-Revoked-Cert.der"
              "${CERT_DIR}/Chip-Test-PAI-FFF1-noPID-Revoked-CRL.der"
              "${CERT_DIR}/Chip-Test-DAC-FFF1-8001-Revoked-Signed-By-Revoked-PAI-Cert.der"
              "${CERT_DIR}/Chip-Test-DAC-FFF1-8001-Signed-By-Revoked-PAI-Cert.der"
              "${CERT_DIR}/Matter-Development-PAI-FFF1-noPID-Cert.der"
              "${CERT_DIR}/Matter-Development-DAC-FFF1-8001-Revoked-01-Cert.der"
              "${CERT_DIR}/indirect/Chip-Test-PAA-Delegate-FFF1-Cert.der"
              "${CERT_DIR}/indirect/Chip-Test-PAI-FFF1-01-Cert.der"
              "${CERT_DIR}/indirect/Chip-Test-PAI-FFF1-03-Cert.der"
              "${CERT_DIR}/indirect/Chip-Test-DAC-FFF1-8001-Signed-By-Test-PAI-01-Cert.der")
set(pem_files "${CERT_DIR}/indirect/Chip-Test-PAA-Delegate-FFF1-Cert.pem"
              "${CERT_DIR}/indirect/Chip-Test-PAI-FFF1-01-Cert.pem")

idf_component_register(SRCS ${srcs_list}
                       PRIV_INCLUDE_DIRS "." "${SRC_DIR}" "${SRC_DIR}/utils"
                       REQUIRES unity chip esp_matter mbedtls esp_http_client spiffs
                       EMBED_FILES ${der_files}
                       EMBED_TXTFILES ${pem_files})
