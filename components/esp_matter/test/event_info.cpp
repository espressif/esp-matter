/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#include <unity.h>
#include <esp_matter.h>
#include <esp_matter_core.h>
#include <esp_matter_data_model_provider.h>
#include <nvs_flash.h>

#include <app/ConcreteEventPath.h>
#include <app/data-model-provider/MetadataTypes.h>
#include <lib/core/CHIPError.h>

#include "common.h"

using namespace esp_matter;

// provider::EventInfo must validate that the event path exists (like the sibling metadata
// accessors), so a non-existent (endpoint, cluster, event) is rejected instead of returning a
// privilege + success. A custom cluster is used so the path is esp_matter-managed (never served
// by the code-driven registry), which guarantees EventInfo takes the esp_matter path under test.

static node_t *test_node = nullptr;
static uint16_t test_endpoint_id = 0;

static constexpr uint32_t k_custom_cluster_id = 0xFFF1FC20;
static constexpr uint32_t k_custom_event_id = 0x00000001;

static void setup()
{
    static bool setup_done = false;
    if (setup_done) {
        return;
    }
    TEST_ASSERT_EQUAL(ESP_OK, nvs_flash_init());
    node::config_t node_config;
    test_node = node::create(&node_config, nullptr, nullptr);
    TEST_ASSERT_NOT_NULL(test_node);

    endpoint::extended_color_light::config_t light_config;
    endpoint_t *ep = endpoint::extended_color_light::create(test_node, &light_config, ENDPOINT_FLAG_NONE, nullptr);
    TEST_ASSERT_NOT_NULL(ep);
    test_endpoint_id = endpoint::get_id(ep);

    // Custom (vendor) cluster + event: not code-driven, so EventInfo takes the esp_matter path.
    cluster_t *custom_cluster = cluster::create(ep, k_custom_cluster_id, CLUSTER_FLAG_SERVER);
    TEST_ASSERT_NOT_NULL(custom_cluster);
    TEST_ASSERT_NOT_NULL(event::create(custom_cluster, k_custom_event_id));

    test::suppress_matter_logs();
    TEST_ASSERT_EQUAL(ESP_OK, esp_matter::start(nullptr));
    setup_done = true;
}

static CHIP_ERROR query_event_info(uint16_t endpoint_id, uint32_t cluster_id, uint32_t event_id)
{
    chip::app::ConcreteEventPath path(endpoint_id, cluster_id, event_id);
    chip::app::DataModel::EventEntry entry;
    return data_model::provider::get_instance().EventInfo(path, entry);
}

TEST_CASE("EventInfo accepts an existing event path", "[event_info]")
{
    setup();
    CHIP_ERROR err = query_event_info(test_endpoint_id, k_custom_cluster_id, k_custom_event_id);
    TEST_ASSERT_TRUE(err == CHIP_NO_ERROR);
}

TEST_CASE("EventInfo rejects a non-existent event", "[event_info]")
{
    setup();
    // Valid endpoint + cluster, but an event id that does not exist on it.
    CHIP_ERROR err = query_event_info(test_endpoint_id, k_custom_cluster_id, 0xFFFFFFFF);
    TEST_ASSERT_TRUE(err != CHIP_NO_ERROR);
}

TEST_CASE("EventInfo rejects a non-existent cluster", "[event_info]")
{
    setup();
    CHIP_ERROR err = query_event_info(test_endpoint_id, 0xFFFFFFFF, 0x00000000);
    TEST_ASSERT_TRUE(err != CHIP_NO_ERROR);
}
