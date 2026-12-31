/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#include <sys/time.h>

#include <unity.h>
#include <mbedtls/x509_crl.h>

#include <esp_matter_da_revocation_check.h>

#include "da_revocation_test_data.h"

using chip::ByteSpan;
using esp_matter::controller::attestation_verification::check_crl_signer_cert;
using esp_matter::controller::attestation_verification::cross_validate_cert;
using esp_matter::controller::attestation_verification::is_da_cert_serial_number_revoked;

namespace {

constexpr time_t k_clock_not_set = 0;          // 1 Jan 1970
constexpr time_t k_15_jan_2025 = 1736899200;   // before the revocation date of the PAI CRL
constexpr time_t k_1_jan_2026 = 1767225600;    // after every revocation date of the test CRLs

const ByteSpan k_no_delegator;
const ByteSpan k_bad_cert(k_not_a_cert);

class scoped_clock {
public:
    explicit scoped_clock(time_t now)
    {
        gettimeofday(&m_saved, nullptr);
        struct timeval tv = {.tv_sec = now, .tv_usec = 0};
        settimeofday(&tv, nullptr);
    }
    ~scoped_clock()
    {
        settimeofday(&m_saved, nullptr);
    }

private:
    struct timeval m_saved;
};

class parsed_crl {
public:
    explicit parsed_crl(const ByteSpan &der)
    {
        mbedtls_x509_crl_init(&m_crl);
        TEST_ASSERT_EQUAL(0, mbedtls_x509_crl_parse(&m_crl, der.data(), der.size()));
    }
    ~parsed_crl()
    {
        mbedtls_x509_crl_free(&m_crl);
    }
    const mbedtls_x509_crl *get() const
    {
        return &m_crl;
    }

private:
    mbedtls_x509_crl m_crl;
};

} // namespace

TEST_CASE("da_revocation: DA cert is cross validated with the CRL signer or the delegator", "[da_revocation]")
{
    const ByteSpan paa = TEST_FILE_SPAN(Chip_Test_PAA_FFF1_Cert_der);
    const ByteSpan paa_delegate = TEST_FILE_SPAN(Chip_Test_PAA_Delegate_FFF1_Cert_der);
    const ByteSpan pai = TEST_FILE_SPAN(Matter_Development_PAI_FFF1_noPID_Cert_der);
    const ByteSpan dac = TEST_FILE_SPAN(Matter_Development_DAC_FFF1_8001_Revoked_01_Cert_der);

    // PAI: the CRL signer is its PAA, or a delegate of its PAA.
    TEST_ASSERT_TRUE(cross_validate_cert(true, TEST_FILE_SPAN(Chip_Test_PAI_FFF1_noPID_Revoked_Cert_der), paa,
                                         k_no_delegator));
    TEST_ASSERT_TRUE(cross_validate_cert(true, TEST_FILE_SPAN(Chip_Test_PAI_FFF1_03_Cert_der), paa_delegate,
                                         k_no_delegator));
    // DAC: the CRL signer is its PAI, or the delegator is its PAI.
    TEST_ASSERT_TRUE(cross_validate_cert(false, dac, pai, k_no_delegator));
    TEST_ASSERT_TRUE(cross_validate_cert(false, TEST_FILE_SPAN(Chip_Test_DAC_FFF1_8001_Signed_By_Test_PAI_01_Cert_der),
                                         paa_delegate, TEST_FILE_SPAN(Chip_Test_PAI_FFF1_01_Cert_der)));
    TEST_ASSERT_FALSE(cross_validate_cert(false, dac, paa, k_no_delegator));
}

TEST_CASE("da_revocation: cross validation fails when a cert cannot be read", "[da_revocation]")
{
    const ByteSpan paa = TEST_FILE_SPAN(Chip_Test_PAA_FFF1_Cert_der);
    const ByteSpan pai = TEST_FILE_SPAN(Matter_Development_PAI_FFF1_noPID_Cert_der);
    const ByteSpan dac = TEST_FILE_SPAN(Matter_Development_DAC_FFF1_8001_Revoked_01_Cert_der);

    // DA cert
    TEST_ASSERT_FALSE(cross_validate_cert(true, k_bad_cert, paa, k_no_delegator));
    TEST_ASSERT_FALSE(cross_validate_cert(false, k_bad_cert, pai, k_no_delegator));
    // CRL signer
    TEST_ASSERT_FALSE(cross_validate_cert(true, TEST_FILE_SPAN(Chip_Test_PAI_FFF1_noPID_Revoked_Cert_der), k_bad_cert,
                                          k_no_delegator));
    TEST_ASSERT_FALSE(cross_validate_cert(false, dac, k_bad_cert, k_no_delegator));
    // Delegator. The CRL signer is the PAI of the DAC, but the delegator has priority.
    TEST_ASSERT_FALSE(cross_validate_cert(false, dac, pai, k_bad_cert));
}

TEST_CASE("da_revocation: CRL signer cert must be the issuer of the CRL", "[da_revocation]")
{
    parsed_crl paa_crl(TEST_FILE_SPAN(Chip_Test_PAA_FFF1_CRL_der));
    parsed_crl pai_crl(TEST_FILE_SPAN(Chip_Test_PAI_FFF1_noPID_Revoked_CRL_der));

    TEST_ASSERT_TRUE(check_crl_signer_cert(paa_crl.get(), TEST_FILE_SPAN(Chip_Test_PAA_FFF1_Cert_der)));
    TEST_ASSERT_TRUE(check_crl_signer_cert(pai_crl.get(), TEST_FILE_SPAN(Chip_Test_PAI_FFF1_noPID_Revoked_Cert_der)));
    TEST_ASSERT_FALSE(check_crl_signer_cert(paa_crl.get(), TEST_FILE_SPAN(Matter_Development_PAI_FFF1_noPID_Cert_der)));
    TEST_ASSERT_FALSE(check_crl_signer_cert(paa_crl.get(), k_bad_cert));
}

TEST_CASE("da_revocation: cert in the CRL is revoked when the current time is not available", "[da_revocation]")
{
    // The CRL revokes this DAC on 26 Mar 2025. That is after 1 Jan 2025, the date that the code used when it had
    // no time.
    parsed_crl pai_crl(TEST_FILE_SPAN(Chip_Test_PAI_FFF1_noPID_Revoked_CRL_der));
    const ByteSpan revoked_dac = TEST_FILE_SPAN(Chip_Test_DAC_FFF1_8001_Revoked_Signed_By_Revoked_PAI_Cert_der);
    const ByteSpan other_dac = TEST_FILE_SPAN(Chip_Test_DAC_FFF1_8001_Signed_By_Revoked_PAI_Cert_der);
    {
        scoped_clock clock(k_clock_not_set);
        TEST_ASSERT_TRUE(is_da_cert_serial_number_revoked(revoked_dac, pai_crl.get()));
        TEST_ASSERT_FALSE(is_da_cert_serial_number_revoked(other_dac, pai_crl.get()));
    }
    {
        scoped_clock clock(k_1_jan_2026);
        TEST_ASSERT_TRUE(is_da_cert_serial_number_revoked(revoked_dac, pai_crl.get()));
        TEST_ASSERT_FALSE(is_da_cert_serial_number_revoked(other_dac, pai_crl.get()));
    }
    {
        // Before the revocation date.
        scoped_clock clock(k_15_jan_2025);
        TEST_ASSERT_FALSE(is_da_cert_serial_number_revoked(revoked_dac, pai_crl.get()));
    }
}
