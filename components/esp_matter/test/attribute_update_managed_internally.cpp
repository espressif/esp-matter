/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

// Regression coverage for 9a1c0777d ("fail loud when setting code-driven cluster attributes",
// issue #1798). Once a code-driven cluster is registered in the ServerClusterInterface registry,
// esp_matter::attribute::update() on a non-writable attribute (e.g. Thermostat::LocalTemperature)
// must return ESP_ERR_NOT_SUPPORTED instead of silently writing the dead legacy store. The device
// sets such attributes through the cluster's own setter (ThermostatClusterBase::SetLocalTemperature).
// Internally managed attributes are rejected the same way. The registry is only populated by
// esp_matter::start(), so the test registers the clusters before calling update() — updating right
// after cluster creation would take the pre-registration store path and hide the real behavior.

#include <unity.h>

#include <esp_matter.h>
#include <esp_matter_core.h>
#include <nvs_flash.h>

#include <app-common/zap-generated/ids/Attributes.h>
#include <app-common/zap-generated/ids/Clusters.h>

#include "common.h"

using namespace esp_matter;
using namespace chip::app::Clusters;

namespace {

// A plain (non code-driven) cluster plus its attributes, to exercise the legacy store path that
// 9a1c0777d leaves unchanged.
constexpr uint32_t k_legacy_cluster_id = 0xFFF1FC01;
constexpr uint32_t k_writable_attribute_id = 0x00000001;
constexpr uint32_t k_internal_attribute_id = 0x00000002;

void reset_nvs()
{
    esp_err_t err = nvs_flash_init();
    if (err == ESP_ERR_NVS_NO_FREE_PAGES || err == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        TEST_ASSERT_EQUAL(ESP_OK, nvs_flash_erase());
        err = nvs_flash_init();
    }
    TEST_ASSERT_EQUAL(ESP_OK, err);
}

} // namespace

TEST_CASE("attribute::update honours code-driven and internally managed attributes", "[managed_internally]")
{
    reset_nvs();
    test::suppress_matter_logs();

    if (node::get() != nullptr) {
        node::destroy_raw();
    }
    node::config_t node_config;
    node_t *node = node::create(&node_config, nullptr, nullptr);
    TEST_ASSERT_NOT_NULL(node);

    endpoint::extended_color_light::config_t light_config;
    endpoint_t *endpoint = endpoint::extended_color_light::create(node, &light_config, ENDPOINT_FLAG_NONE, nullptr);
    TEST_ASSERT_NOT_NULL(endpoint);
    uint16_t endpoint_id = endpoint::get_id(endpoint);

    // A real code-driven cluster: after registration its attributes are owned by the SCI instance.
    cluster::thermostat::config_t thermostat_config;
    thermostat_config.feature_flags = cluster::thermostat::feature::heating::get_id();
    cluster_t *thermostat = cluster::thermostat::create(endpoint, &thermostat_config, CLUSTER_FLAG_SERVER);
    TEST_ASSERT_NOT_NULL(thermostat);

    // A plain esp-matter-managed cluster with a writable and an internally managed attribute.
    cluster_t *legacy_cluster = cluster::create(endpoint, k_legacy_cluster_id, CLUSTER_FLAG_SERVER);
    TEST_ASSERT_NOT_NULL(legacy_cluster);
    TEST_ASSERT_NOT_NULL(
        attribute::create(legacy_cluster, k_writable_attribute_id, ATTRIBUTE_FLAG_WRITABLE, esp_matter_int16(0)));
    TEST_ASSERT_NOT_NULL(
        attribute::create(legacy_cluster, k_internal_attribute_id, ATTRIBUTE_FLAG_MANAGED_INTERNALLY, esp_matter_int16(0)));

    // Register the clusters in the ServerClusterInterface registry, exactly as a real device does.
    TEST_ASSERT_EQUAL(ESP_OK, esp_matter::start(nullptr));

    // LocalTemperature is code-driven and read-only: update() must fail loud (ESP_ERR_NOT_SUPPORTED)
    // rather than write the dead legacy store. The device uses SetLocalTemperature() instead.
    esp_matter_attr_val_t local_temperature = esp_matter_nullable_int16(nullable<int16_t>(2550)); // 25.50 C
    TEST_ASSERT_EQUAL(ESP_ERR_NOT_SUPPORTED, attribute::update(endpoint_id, Thermostat::Id,
                                                               Thermostat::Attributes::LocalTemperature::Id,
                                                               &local_temperature));

    // An internally managed attribute is rejected the same way.
    esp_matter_attr_val_t internal_value = esp_matter_int16(5);
    TEST_ASSERT_EQUAL(ESP_ERR_NOT_SUPPORTED,
                      attribute::update(endpoint_id, k_legacy_cluster_id, k_internal_attribute_id, &internal_value));

    // A plain esp-matter-managed (non code-driven) writable attribute still works through the store.
    esp_matter_attr_val_t writable_value = esp_matter_int16(7);
    TEST_ASSERT_EQUAL(ESP_OK,
                      attribute::update(endpoint_id, k_legacy_cluster_id, k_writable_attribute_id, &writable_value));

    node::destroy_raw();
}
