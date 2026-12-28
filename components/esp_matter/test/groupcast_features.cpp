/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#include <unity.h>
#include <esp_matter.h>
#include <esp_matter_core.h>
#include <esp_matter_data_model_priv.h>
#include <nvs_flash.h>

#include <app/data-model-provider/tests/ReadTesting.h>
#include <data_model_provider/esp_matter_data_model_provider.h>

#include <memory>

#include "common.h"

using namespace esp_matter;
using GroupcastFeature = chip::app::Clusters::Groupcast::Feature;

// Root node GroupcastSenderCond: the Groupcast cluster on the root node needs the Sender feature when any endpoint
// has a Binding server. esp_matter::start() runs once per boot, so each case is a group of its own.

// The feature map in the esp-matter data model.
static uint32_t data_model_features()
{
    cluster_t *cluster = cluster::get(chip::kRootEndpointId, chip::app::Clusters::Groupcast::Id);
    TEST_ASSERT_NOT_NULL(cluster);
    return cluster::get_feature_map_value(cluster);
}

static void start_node(bool with_binding_server)
{
    TEST_ASSERT_EQUAL(ESP_OK, nvs_flash_init());

    node::config_t node_config;
    node_t *node = node::create(&node_config, nullptr, nullptr);
    TEST_ASSERT_NOT_NULL(node);

    if (with_binding_server) {
        endpoint::on_off_light_switch::config_t switch_config;
        TEST_ASSERT_NOT_NULL(endpoint::on_off_light_switch::create(node, &switch_config, ENDPOINT_FLAG_NONE, nullptr));
    } else {
        endpoint::on_off_light::config_t light_config;
        TEST_ASSERT_NOT_NULL(endpoint::on_off_light::create(node, &light_config, ENDPOINT_FLAG_NONE, nullptr));
    }
    // The data model has the feature as soon as the Binding server is created, before start.
    TEST_ASSERT_EQUAL(with_binding_server, (data_model_features() & chip::to_underlying(GroupcastFeature::kSender)) != 0);

    test::suppress_matter_logs();
    TEST_ASSERT_EQUAL(ESP_OK, esp_matter::start(nullptr));
}

// The FeatureMap that the cluster server returns to a read.
static chip::BitFlags<GroupcastFeature> server_features()
{
    chip::app::ServerClusterInterface *server = data_model::provider::get_instance().registry().Get(
                                                    chip::app::ConcreteClusterPath(chip::kRootEndpointId, chip::app::Clusters::Groupcast::Id));
    TEST_ASSERT_NOT_NULL(server);

    // Heap: the operation holds a 1 KiB TLV buffer.
    auto read = std::make_unique<chip::Testing::ReadOperation>(
                    chip::kRootEndpointId, chip::app::Clusters::Groupcast::Id,
                    chip::app::Clusters::Globals::Attributes::FeatureMap::Id);
    std::unique_ptr<chip::app::AttributeValueEncoder> encoder = read->StartEncoding();
    TEST_ASSERT_TRUE(server->ReadAttribute(read->GetRequest(), *encoder).IsSuccess());
    TEST_ASSERT_TRUE(read->FinishEncoding() == CHIP_NO_ERROR);

    std::vector<chip::Testing::DecodedAttributeData> items;
    TEST_ASSERT_TRUE(read->GetEncodedIBs().Decode(items) == CHIP_NO_ERROR);
    TEST_ASSERT_EQUAL(1, items.size());
    uint32_t value = 0;
    TEST_ASSERT_TRUE(items[0].dataReader.Get(value) == CHIP_NO_ERROR);
    return chip::BitFlags<GroupcastFeature>(value);
}

TEST_CASE("groupcast has the Sender feature when an endpoint has a Binding server", "[groupcast_sender]")
{
    start_node(true);

    TEST_ASSERT_EQUAL_UINT32(1, node::get_server_cluster_endpoint_count(chip::app::Clusters::Binding::Id));
    chip::BitFlags<GroupcastFeature> features = server_features();
    TEST_ASSERT_TRUE(features.Has(GroupcastFeature::kListener));
    TEST_ASSERT_TRUE(features.Has(GroupcastFeature::kSender));
    TEST_ASSERT_EQUAL_UINT32(features.Raw(), data_model_features());
}

TEST_CASE("groupcast has no Sender feature without a Binding server", "[groupcast_listener]")
{
    start_node(false);

    TEST_ASSERT_EQUAL_UINT32(0, node::get_server_cluster_endpoint_count(chip::app::Clusters::Binding::Id));
    chip::BitFlags<GroupcastFeature> features = server_features();
    TEST_ASSERT_TRUE(features.Has(GroupcastFeature::kListener));
    TEST_ASSERT_FALSE(features.Has(GroupcastFeature::kSender));
    TEST_ASSERT_EQUAL_UINT32(features.Raw(), data_model_features());
}
