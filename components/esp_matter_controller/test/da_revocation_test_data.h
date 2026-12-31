/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#pragma once

#include <cstdint>

#include <lib/support/Span.h>

// The build embeds these files of connectedhomeip/credentials/test/revoked-attestation-certificates.
#define DA_REVOCATION_TEST_FILE(name)                                                                                  \
    extern const uint8_t name##_start[] asm("_binary_" #name "_start");                                                \
    extern const uint8_t name##_end[] asm("_binary_" #name "_end")

#define TEST_FILE_SPAN(name) chip::ByteSpan(name##_start, static_cast<size_t>(name##_end - name##_start))

// PAA, its CRL, and the PAI that the CRL revokes.
DA_REVOCATION_TEST_FILE(Chip_Test_PAA_FFF1_Cert_der);
DA_REVOCATION_TEST_FILE(Chip_Test_PAA_FFF1_CRL_der);
DA_REVOCATION_TEST_FILE(Chip_Test_PAI_FFF1_noPID_Revoked_Cert_der);
// CRL of that PAI, and the DAC that the CRL revokes on 26 Mar 2025.
DA_REVOCATION_TEST_FILE(Chip_Test_PAI_FFF1_noPID_Revoked_CRL_der);
DA_REVOCATION_TEST_FILE(Chip_Test_DAC_FFF1_8001_Revoked_Signed_By_Revoked_PAI_Cert_der);
// A DAC of that PAI that the CRL does not revoke.
DA_REVOCATION_TEST_FILE(Chip_Test_DAC_FFF1_8001_Signed_By_Revoked_PAI_Cert_der);
// Another PAI, and a DAC that it issued.
DA_REVOCATION_TEST_FILE(Matter_Development_PAI_FFF1_noPID_Cert_der);
DA_REVOCATION_TEST_FILE(Matter_Development_DAC_FFF1_8001_Revoked_01_Cert_der);
// Delegate of the PAA, and PAI 03 of the same PAA.
DA_REVOCATION_TEST_FILE(Chip_Test_PAA_Delegate_FFF1_Cert_der);
DA_REVOCATION_TEST_FILE(Chip_Test_PAI_FFF1_03_Cert_der);
// PAI 01 and a DAC that it issued.
DA_REVOCATION_TEST_FILE(Chip_Test_PAI_FFF1_01_Cert_der);
DA_REVOCATION_TEST_FILE(Chip_Test_DAC_FFF1_8001_Signed_By_Test_PAI_01_Cert_der);
// PEM text, with a terminating null.
DA_REVOCATION_TEST_FILE(Chip_Test_PAA_Delegate_FFF1_Cert_pem);
DA_REVOCATION_TEST_FILE(Chip_Test_PAI_FFF1_01_Cert_pem);

// Not a certificate. It has the size of the buffers that hold a CRL signer certificate.
static const uint8_t k_not_a_cert[600] = {0};
