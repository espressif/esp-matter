/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

// The unit test app cannot select the DCL revocation check in Kconfig, because it is a Matter server.
#ifndef CONFIG_DCL_REVOCATION_POINTS_REVOKED_DAC_CHAIN_CHECK
#define CONFIG_DCL_REVOCATION_POINTS_REVOKED_DAC_CHAIN_CHECK 1
#endif

// The functions that parse the DCL response and the CRL download are static, so include the source.
#include "../attestation_verification/esp_matter_da_revocation_delegate.cpp"

#include <memory>

#include <unity.h>

#include "da_revocation_test_data.h"

using chip::ByteSpan;
using chip::MutableByteSpan;
using chip::MutableCharSpan;
using chip::Credentials::dcl_revocation_point_da_revocation_delegate;
using chip::Credentials::download_crl;
using chip::Credentials::download_crl_ctx_t;
using chip::Credentials::parse_revocation_points_ctx_t;
using chip::Credentials::parse_revocation_points_response;

namespace {

constexpr char k_crl_url[] = "https://example.com/crl.der";
const char *k_signer_pem = reinterpret_cast<const char *>(Chip_Test_PAA_Delegate_FFF1_Cert_pem_start);
const char *k_delegator_pem = reinterpret_cast<const char *>(Chip_Test_PAI_FFF1_01_Cert_pem_start);

constexpr size_t k_cert_max_len = chip::Crypto::kMax_x509_Certificate_Length;
constexpr size_t k_url_max_len = dcl_revocation_point_da_revocation_delegate::k_crl_url_max_len;

// The outputs of parse_revocation_points_response(), with the sizes that IsCertRevoked() uses. The buffers are on the
// heap, because one test case uses several revocation points.
struct revocation_point {
    std::unique_ptr<uint8_t[]> signer_buf{new uint8_t[k_cert_max_len]()};
    std::unique_ptr<uint8_t[]> delegator_buf{new uint8_t[k_cert_max_len]()};
    std::unique_ptr<char[]> url_buf{new char[k_url_max_len]()};
    MutableByteSpan signer{signer_buf.get(), k_cert_max_len};
    MutableByteSpan delegator{delegator_buf.get(), k_cert_max_len};
    MutableCharSpan url{url_buf.get(), k_url_max_len};
    parse_revocation_points_ctx_t ctx = {
        .out_crl_signer_cert = signer,
        .out_crl_signer_delegator = delegator,
        .out_crl_url = url,
    };

    void parse(const char *response)
    {
        http_resp_t resp = {
            .data = reinterpret_cast<uint8_t *>(const_cast<char *>(response)),
            .size = static_cast<int>(strlen(response)),
        };
        parse_revocation_points_response(&resp, &ctx);
    }
};

// A DCL response with one revocation point. A null argument leaves the field out.
char *make_response(const char *signer_pem, const char *url, const char *delegator_pem)
{
    cJSON *root = cJSON_CreateObject();
    cJSON *points = cJSON_AddArrayToObject(
                        cJSON_AddObjectToObject(root, "pkiRevocationDistributionPointsByIssuerSubjectKeyID"), "points");
    cJSON *point = cJSON_CreateObject();
    cJSON_AddItemToArray(points, point);
    if (signer_pem) {
        cJSON_AddStringToObject(point, "crlSignerCertificate", signer_pem);
    }
    if (url) {
        cJSON_AddStringToObject(point, "dataURL", url);
    }
    if (delegator_pem) {
        cJSON_AddStringToObject(point, "crlSignerDelegator", delegator_pem);
    }
    char *response = cJSON_PrintUnformatted(root);
    cJSON_Delete(root);
    TEST_ASSERT_NOT_NULL(response);
    return response;
}

void parse_and_free(revocation_point &point, char *response)
{
    point.parse(response);
    cJSON_free(response);
}

} // namespace

TEST_CASE("da_revocation: DCL response and CRL download fail until they are parsed", "[da_revocation]")
{
    revocation_point not_parsed;
    TEST_ASSERT_NOT_EQUAL(ESP_OK, not_parsed.ctx.err);

    const char *bad_responses[] = {
        "not json",
        "{}",
        "{\"pkiRevocationDistributionPointsByIssuerSubjectKeyID\":{\"points\":[]}}",
        "{\"pkiRevocationDistributionPointsByIssuerSubjectKeyID\":{\"points\":[{}]}}",
    };
    for (const char *response : bad_responses) {
        revocation_point point;
        point.parse(response);
        TEST_ASSERT_NOT_EQUAL_MESSAGE(ESP_OK, point.ctx.err, response);
    }

    // The response needs the CRL signer cert and the CRL URL.
    revocation_point no_signer;
    parse_and_free(no_signer, make_response(nullptr, k_crl_url, nullptr));
    TEST_ASSERT_NOT_EQUAL(ESP_OK, no_signer.ctx.err);
    revocation_point no_url;
    parse_and_free(no_url, make_response(k_signer_pem, nullptr, nullptr));
    TEST_ASSERT_NOT_EQUAL(ESP_OK, no_url.ctx.err);

    // CRL download: no data, a CRL larger than the buffer, a CRL that fits.
    const ByteSpan crl_der = TEST_FILE_SPAN(Chip_Test_PAA_FFF1_CRL_der);
    http_resp_t resp = {
        .data = const_cast<uint8_t *>(crl_der.data()),
        .size = static_cast<int>(crl_der.size()),
    };
    uint8_t small_buf[16];
    MutableByteSpan small_crl(small_buf);
    download_crl_ctx_t small_ctx = {.out_crl = small_crl};
    TEST_ASSERT_NOT_EQUAL(ESP_OK, small_ctx.err);
    download_crl(&resp, &small_ctx);
    TEST_ASSERT_NOT_EQUAL(ESP_OK, small_ctx.err);

    uint8_t crl_buf[dcl_revocation_point_da_revocation_delegate::k_crl_max_len];
    MutableByteSpan crl(crl_buf);
    download_crl_ctx_t ctx = {.out_crl = crl};
    download_crl(&resp, &ctx);
    TEST_ASSERT_EQUAL(ESP_OK, ctx.err);
    TEST_ASSERT_TRUE(crl.data_equal(crl_der));
}

TEST_CASE("da_revocation: CRL signer delegator of the DCL response is decoded or left empty", "[da_revocation]")
{
    const ByteSpan signer_der = TEST_FILE_SPAN(Chip_Test_PAA_Delegate_FFF1_Cert_der);
    const ByteSpan delegator_der = TEST_FILE_SPAN(Chip_Test_PAI_FFF1_01_Cert_der);

    // No delegator field.
    revocation_point no_delegator;
    parse_and_free(no_delegator, make_response(k_signer_pem, k_crl_url, nullptr));
    TEST_ASSERT_EQUAL(ESP_OK, no_delegator.ctx.err);
    TEST_ASSERT_TRUE(no_delegator.signer.data_equal(signer_der));
    TEST_ASSERT_EQUAL_STRING(k_crl_url, no_delegator.url.data());
    TEST_ASSERT_EQUAL(0, no_delegator.delegator.size());

    // Empty delegator string.
    revocation_point empty_delegator;
    parse_and_free(empty_delegator, make_response(k_signer_pem, k_crl_url, ""));
    TEST_ASSERT_EQUAL(ESP_OK, empty_delegator.ctx.err);
    TEST_ASSERT_EQUAL(0, empty_delegator.delegator.size());

    // A delegator that is longer than the CRL signer cert.
    TEST_ASSERT_GREATER_THAN(signer_der.size(), delegator_der.size());
    revocation_point with_delegator;
    parse_and_free(with_delegator, make_response(k_signer_pem, k_crl_url, k_delegator_pem));
    TEST_ASSERT_EQUAL(ESP_OK, with_delegator.ctx.err);
    TEST_ASSERT_TRUE(with_delegator.signer.data_equal(signer_der));
    TEST_ASSERT_TRUE(with_delegator.delegator.data_equal(delegator_der));

    // A delegator that cannot be decoded: the response fails, or the delegator is empty. It must not stay a
    // buffer of zeros.
    revocation_point bad_delegator;
    parse_and_free(bad_delegator, make_response(k_signer_pem, k_crl_url, "not a certificate"));
    TEST_ASSERT_TRUE(bad_delegator.ctx.err != ESP_OK || bad_delegator.delegator.size() == 0);
}

TEST_CASE("da_revocation: DA cert without a readable AKID is not reported as revoked", "[da_revocation]")
{
    // IsCertRevoked() returns before it sends a request to DCL.
    auto &delegate = dcl_revocation_point_da_revocation_delegate::get_instance();
    TEST_ASSERT_FALSE(delegate.IsCertRevoked(ByteSpan(k_not_a_cert), false));
    TEST_ASSERT_FALSE(delegate.IsCertRevoked(ByteSpan(k_not_a_cert), true));
}
