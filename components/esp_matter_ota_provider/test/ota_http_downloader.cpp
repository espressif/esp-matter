/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#include <cstring>

#include <unity.h>
#include <esp_http_client.h>
#include <esp_http_server.h>
#include <esp_https_server.h>
#include <esp_matter_ota_http_downloader.h>

#include "ota_provider_test_common.h"

using esp_matter::ota_provider::http_downloader_abort;
using esp_matter::ota_provider::http_downloader_read;
using esp_matter::ota_provider::http_downloader_start;

namespace {

// Both servers run on the device, on the loopback interface.
constexpr uint16_t k_http_port = 8081;
constexpr uint16_t k_https_port = 8443;
constexpr char k_http_image_url[] = "http://127.0.0.1:8081/image.ota";
constexpr char k_https_image_url[] = "https://127.0.0.1:8443/image.ota";
constexpr char k_https_redirect_url[] = "https://127.0.0.1:8443/redirect.ota";
constexpr char k_https_auth_url[] = "https://127.0.0.1:8443/auth.ota";
constexpr char k_image_body[] = "esp-matter-ota-test-image";
constexpr int k_timeout_ms = 30000;

// Self-signed, used only by these tests.
constexpr char k_test_cert_pem[] =
    "-----BEGIN CERTIFICATE-----\n"
    "MIIBrjCCAVSgAwIBAgIUQeNnaq+Pg9/FebXruBF9MrXC2q0wCgYIKoZIzj0EAwIw\n"
    "IzEhMB8GA1UEAwwYZXNwLW1hdHRlci1vdGEtdW5pdC10ZXN0MCAXDTI2MTEzMDA1\n"
    "NDkwNVoYDzIxMjYxMTA2MDU0OTA1WjAjMSEwHwYDVQQDDBhlc3AtbWF0dGVyLW90\n"
    "YS11bml0LXRlc3QwWTATBgcqhkjOPQIBBggqhkjOPQMBBwNCAATpv2NW53ZqDYRY\n"
    "LKsGXzftw9n4qBpZBODZ0lZWylZ/dlDcB+t02LhBLJwCCk43iHz5Y5QS27GPwqDH\n"
    "CNunDdJRo2QwYjAdBgNVHQ4EFgQUDBKXYuVUhfA2SRaIHPVCU0aYHPwwHwYDVR0j\n"
    "BBgwFoAUDBKXYuVUhfA2SRaIHPVCU0aYHPwwDwYDVR0TAQH/BAUwAwEB/zAPBgNV\n"
    "HREECDAGhwR/AAABMAoGCCqGSM49BAMCA0gAMEUCIQDFq+d4WAD95TaKwk18iY6i\n"
    "FZZzTONj5Fy3ua3lX+VZwAIgCfIZP3xfhVhXLA4Mj2/kIaelsHdiGiDi6rRJ6UXL\n"
    "Iuo=\n"
    "-----END CERTIFICATE-----\n";

constexpr char k_test_key_pem[] =
    "-----BEGIN PRIVATE KEY-----\n"
    "MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgKDPEwrNQp56mo4hJ\n"
    "kv4vrOlig32Tf9dUX4Ur3SPUmnWhRANCAATpv2NW53ZqDYRYLKsGXzftw9n4qBpZ\n"
    "BODZ0lZWylZ/dlDcB+t02LhBLJwCCk43iHz5Y5QS27GPwqDHCNunDdJR\n"
    "-----END PRIVATE KEY-----\n";

httpd_handle_t s_http_server = nullptr;
httpd_handle_t s_https_server = nullptr;

// Counted on the server tasks.
volatile int s_http_image_requests = 0;
volatile int s_https_image_requests = 0;
volatile int s_https_redirect_requests = 0;
volatile int s_https_auth_requests = 0;
volatile int s_https_auth_requests_with_credentials = 0;

esp_err_t http_image_handler(httpd_req_t *req)
{
    s_http_image_requests = s_http_image_requests + 1;
    return httpd_resp_send(req, k_image_body, HTTPD_RESP_USE_STRLEN);
}

esp_err_t https_image_handler(httpd_req_t *req)
{
    s_https_image_requests = s_https_image_requests + 1;
    return httpd_resp_send(req, k_image_body, HTTPD_RESP_USE_STRLEN);
}

esp_err_t https_redirect_handler(httpd_req_t *req)
{
    s_https_redirect_requests = s_https_redirect_requests + 1;
    httpd_resp_set_status(req, "302 Found");
    httpd_resp_set_hdr(req, "Location", k_http_image_url);
    return httpd_resp_send(req, nullptr, 0);
}

esp_err_t https_auth_handler(httpd_req_t *req)
{
    s_https_auth_requests = s_https_auth_requests + 1;
    if (httpd_req_get_hdr_value_len(req, "Authorization") > 0) {
        s_https_auth_requests_with_credentials = s_https_auth_requests_with_credentials + 1;
        return httpd_resp_send(req, k_image_body, HTTPD_RESP_USE_STRLEN);
    }
    httpd_resp_set_status(req, "401 Unauthorized");
    httpd_resp_set_hdr(req, "WWW-Authenticate", "Basic realm=\"ota\"");
    return httpd_resp_send(req, nullptr, 0);
}

esp_err_t register_get_handler(httpd_handle_t server, const char *uri, esp_err_t (*handler)(httpd_req_t *))
{
    httpd_uri_t uri_handler = {};
    uri_handler.uri = uri;
    uri_handler.method = HTTP_GET;
    uri_handler.handler = handler;
    return httpd_register_uri_handler(server, &uri_handler);
}

void start_servers()
{
    // Brings up esp_netif and lwIP.
    esp_matter::ota_provider::test::start_matter();

    if (!s_http_server) {
        httpd_config_t config = HTTPD_DEFAULT_CONFIG();
        config.server_port = k_http_port;
        config.ctrl_port = 32770;
        TEST_ASSERT_EQUAL(ESP_OK, httpd_start(&s_http_server, &config));
        TEST_ASSERT_EQUAL(ESP_OK, register_get_handler(s_http_server, "/image.ota", http_image_handler));
    }
    if (!s_https_server) {
        httpd_ssl_config_t config = HTTPD_SSL_CONFIG_DEFAULT();
        config.port_secure = k_https_port;
        config.httpd.ctrl_port = 32771;
        config.servercert = reinterpret_cast<const uint8_t *>(k_test_cert_pem);
        config.servercert_len = sizeof(k_test_cert_pem);
        config.prvtkey_pem = reinterpret_cast<const uint8_t *>(k_test_key_pem);
        config.prvtkey_len = sizeof(k_test_key_pem);
        TEST_ASSERT_EQUAL(ESP_OK, httpd_ssl_start(&s_https_server, &config));
        TEST_ASSERT_EQUAL(ESP_OK, register_get_handler(s_https_server, "/image.ota", https_image_handler));
        TEST_ASSERT_EQUAL(ESP_OK, register_get_handler(s_https_server, "/redirect.ota", https_redirect_handler));
        TEST_ASSERT_EQUAL(ESP_OK, register_get_handler(s_https_server, "/auth.ota", https_auth_handler));
    }

    s_http_image_requests = 0;
    s_https_image_requests = 0;
    s_https_redirect_requests = 0;
    s_https_auth_requests = 0;
    s_https_auth_requests_with_credentials = 0;
}

esp_http_client_config_t client_config(const char *url)
{
    esp_http_client_config_t config = {};
    config.url = url;
    config.timeout_ms = k_timeout_ms;
    // Set by the BDX sender; the URL scheme still decides the transport.
    config.transport_type = HTTP_TRANSPORT_OVER_SSL;
    config.cert_pem = k_test_cert_pem;
    config.skip_cert_common_name_check = true;
    return config;
}

void assert_image_is_downloaded(esp_http_client_handle_t client)
{
    char body[sizeof(k_image_body) + 8] = {0};
    int read_len = http_downloader_read(client, body, sizeof(body) - 1);
    http_downloader_abort(client);
    TEST_ASSERT_EQUAL(strlen(k_image_body), read_len);
    TEST_ASSERT_EQUAL_STRING(k_image_body, body);
}

} // namespace

TEST_CASE("ota_http_downloader: OTA image is downloaded only over https", "[ota_provider]")
{
    start_servers();
    esp_http_client_config_t config = client_config(k_https_image_url);
    esp_http_client_handle_t client = nullptr;

    TEST_ASSERT_EQUAL(ESP_OK, http_downloader_start(&config, &client));
    TEST_ASSERT_NOT_NULL(client);
    assert_image_is_downloaded(client);
    TEST_ASSERT_EQUAL(1, s_https_image_requests);

    // The HTTP server is reachable, so 0 requests below means the downloader did not ask.
    esp_http_client_config_t probe_config = {};
    probe_config.url = k_http_image_url;
    probe_config.timeout_ms = k_timeout_ms;
    esp_http_client_handle_t probe = esp_http_client_init(&probe_config);
    TEST_ASSERT_NOT_NULL(probe);
    esp_err_t probe_err = esp_http_client_perform(probe);
    int probe_status = esp_http_client_get_status_code(probe);
    esp_http_client_cleanup(probe);
    TEST_ASSERT_EQUAL(ESP_OK, probe_err);
    TEST_ASSERT_EQUAL(200, probe_status);
    TEST_ASSERT_EQUAL(1, s_http_image_requests);
    s_http_image_requests = 0;

    config = client_config(k_http_image_url);
    client = nullptr;
    TEST_ASSERT_NOT_EQUAL(ESP_OK, http_downloader_start(&config, &client));
    TEST_ASSERT_NULL(client);
    TEST_ASSERT_EQUAL(0, s_http_image_requests);

    // A redirect from https to http is not followed.
    config = client_config(k_https_redirect_url);
    client = nullptr;
    TEST_ASSERT_NOT_EQUAL(ESP_OK, http_downloader_start(&config, &client));
    TEST_ASSERT_NULL(client);
    TEST_ASSERT_EQUAL(1, s_https_redirect_requests);
    TEST_ASSERT_EQUAL(0, s_http_image_requests);

    // Credentials are sent to an https server that asks for them.
    config = client_config(k_https_auth_url);
    config.username = "ota-user";
    config.password = "ota-password";
    config.auth_type = HTTP_AUTH_TYPE_BASIC;
    client = nullptr;
    TEST_ASSERT_EQUAL(ESP_OK, http_downloader_start(&config, &client));
    TEST_ASSERT_NOT_NULL(client);
    assert_image_is_downloaded(client);
    TEST_ASSERT_EQUAL(1, s_https_auth_requests_with_credentials);
}
