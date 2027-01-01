/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

// The Thermostat Sensors feature has no store-backed default: the cluster is registered only when the
// application provides a ThermostatSensors::Delegate through Thermostat::SetDelegates().

#include <unity.h>

#include <esp_matter.h>
#include <esp_matter_core.h>
#include <nvs_flash.h>

#include <app/data-model-provider/tests/ReadTesting.h>
#include <data_model_provider/clusters/thermostat/integration.h>
#include <data_model_provider/esp_matter_data_model_provider.h>
#include <lib/support/ReadOnlyBuffer.h>

#include <memory>
#include <vector>

#include "common.h"

using namespace esp_matter;
using namespace chip::app::Clusters;

namespace {

constexpr uint8_t k_handle[] = { 0x01 };
constexpr uint8_t k_number_of_transitions = 7;

// One sensor, available and enabled, and an empty schedule.
class SensorsDelegate : public Thermostat::ThermostatSensors::Delegate {
public:
    CHIP_ERROR GetSensorAtIndex(size_t index, Thermostat::ThermostatSensorStructWithOwnedMembers &sensor) override
    {
        VerifyOrReturnError(index == 0, CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
        ReturnErrorOnFailure(sensor.SetName(chip::CharSpan::fromCharString("Room")));
        ReturnErrorOnFailure(sensor.SetSensorHandle(chip::ByteSpan(k_handle)));
        sensor.SetCluster(TemperatureMeasurement::Id);
        return CHIP_NO_ERROR;
    }
    CHIP_ERROR GetAvailableSensorAtIndex(size_t index, chip::ByteSpan &handle) override
    {
        return get_handle(index, handle);
    }
    bool SetAvailableSensors(chip::Span<const chip::ByteSpan>) override
    {
        return false;
    }
    CHIP_ERROR GetEnabledSensorAtIndex(size_t index, chip::ByteSpan &handle) override
    {
        return get_handle(index, handle);
    }
    bool SetEnabledSensors(chip::Span<const chip::ByteSpan>) override
    {
        return false;
    }
    uint8_t GetNumberOfSensorScheduleTransitions() override
    {
        return k_number_of_transitions;
    }
    CHIP_ERROR GetSensorScheduleTransitionAtIndex(size_t,
                                                  Thermostat::SensorScheduleTransitionStructWithOwnedMembers &) override
    {
        return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
    }
    CHIP_ERROR GetPendingSensorScheduleTransitionAtIndex(
        size_t, Thermostat::SensorScheduleTransitionStructWithOwnedMembers &) override
    {
        return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
    }
    void InitializePendingSensorScheduleTransitions() override {}
    void ClearPendingSensorScheduleTransitions() override {}
    CHIP_ERROR AppendToPendingSensorScheduleTransitions(
        const Thermostat::SensorScheduleTransitionStructWithOwnedMembers &) override
    {
        return CHIP_ERROR_NOT_IMPLEMENTED;
    }
    CHIP_ERROR CommitPendingSensorScheduleTransitions() override
    {
        return CHIP_NO_ERROR;
    }

private:
    static CHIP_ERROR get_handle(size_t index, chip::ByteSpan &handle)
    {
        VerifyOrReturnError(index == 0, CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
        handle = chip::ByteSpan(k_handle);
        return CHIP_NO_ERROR;
    }
};

uint16_t create_thermostat_endpoint(node_t *node)
{
    endpoint::thermostat::config_t config;
    config.thermostat.feature_flags = cluster::thermostat::feature::heating::get_id() |
                                      cluster::thermostat::feature::thermostat_sensors::get_id();
    endpoint_t *endpoint = endpoint::thermostat::create(node, &config, ENDPOINT_FLAG_NONE, nullptr);
    TEST_ASSERT_NOT_NULL(endpoint);
    return endpoint::get_id(endpoint);
}

// Reads the attribute from the registered server and passes the decoded value to `check`, while the
// buffer that a decoded list refers to is still alive.
template <typename AttributeTypeInfo, typename Check>
void read_attribute(uint16_t endpoint_id, Check check)
{
    chip::app::ServerClusterInterface *server = data_model::provider::get_instance().registry().Get(
                                                    chip::app::ConcreteClusterPath(endpoint_id, Thermostat::Id));
    TEST_ASSERT_NOT_NULL(server);

    // Heap: the operation holds a 1 KiB TLV buffer.
    auto read = std::make_unique<chip::Testing::ReadOperation>(endpoint_id, Thermostat::Id,
                                                               AttributeTypeInfo::GetAttributeId());
    std::unique_ptr<chip::app::AttributeValueEncoder> encoder = read->StartEncoding();
    TEST_ASSERT_TRUE(server->ReadAttribute(read->GetRequest(), *encoder).IsSuccess());
    TEST_ASSERT_TRUE(read->FinishEncoding() == CHIP_NO_ERROR);

    std::vector<chip::Testing::DecodedAttributeData> items;
    TEST_ASSERT_TRUE(read->GetEncodedIBs().Decode(items) == CHIP_NO_ERROR);
    TEST_ASSERT_EQUAL(1, items.size());
    typename AttributeTypeInfo::DecodableType value;
    TEST_ASSERT_TRUE(chip::app::DataModel::Decode(items[0].dataReader, value) == CHIP_NO_ERROR);
    check(value);
}

template <typename AttributeTypeInfo>
void check_list_size(uint16_t endpoint_id, size_t expected)
{
    read_attribute<AttributeTypeInfo>(endpoint_id, [expected](const auto & list) {
        size_t size = 0;
        TEST_ASSERT_TRUE(list.ComputeSize(&size) == CHIP_NO_ERROR);
        TEST_ASSERT_EQUAL(expected, size);
    });
}

} // namespace

TEST_CASE("thermostat sensors feature is served by the application delegate", "[thermostat_sensors]")
{
    namespace Attributes = Thermostat::Attributes;
    constexpr uint32_t k_attributes[] = {
        Attributes::Sensors::Id, Attributes::AvailableSensorHandles::Id, Attributes::EnabledSensorHandles::Id,
        Attributes::NumberOfSensorScheduleTransitions::Id, Attributes::SensorSchedule::Id,
    };

    TEST_ASSERT_EQUAL(ESP_OK, nvs_flash_init());
    test::suppress_matter_logs();

    node::config_t node_config;
    node_t *node = node::create(&node_config, nullptr, nullptr);
    TEST_ASSERT_NOT_NULL(node);
    uint16_t with_delegate = create_thermostat_endpoint(node);
    uint16_t without_delegate = create_thermostat_endpoint(node);

    // The feature creates its attributes and the atomic write commands in the esp-matter data model.
    cluster_t *cluster = cluster::get(with_delegate, Thermostat::Id);
    TEST_ASSERT_NOT_NULL(cluster);
    for (uint32_t attribute_id : k_attributes) {
        TEST_ASSERT_NOT_NULL(attribute::get(cluster, attribute_id));
    }
    TEST_ASSERT_NOT_NULL(command::get(cluster, Thermostat::Commands::AtomicRequest::Id, COMMAND_FLAG_ACCEPTED));
    TEST_ASSERT_NOT_NULL(command::get(cluster, Thermostat::Commands::AtomicResponse::Id, COMMAND_FLAG_GENERATED));

    static SensorsDelegate sensors;
    Thermostat::EndpointDelegates delegates;
    delegates.sensors = &sensors;
    Thermostat::SetDelegates(with_delegate, delegates);

    TEST_ASSERT_EQUAL(ESP_OK, esp_matter::start(nullptr));

    TEST_ASSERT_NULL(Thermostat::FindClusterOnEndpoint(without_delegate));

    Thermostat::ThermostatClusterBase *server = Thermostat::FindClusterOnEndpoint(with_delegate);
    TEST_ASSERT_NOT_NULL(server);

    // The server lists the attributes, and reads reach the delegate.
    chip::ReadOnlyBufferBuilder<chip::app::DataModel::AttributeEntry> builder;
    TEST_ASSERT_TRUE(server->Attributes(chip::app::ConcreteClusterPath(with_delegate, Thermostat::Id), builder) ==
                     CHIP_NO_ERROR);
    auto entries = builder.TakeBuffer();
    for (uint32_t attribute_id : k_attributes) {
        bool listed = false;
        for (const auto &entry : entries) {
            listed = listed || entry.attributeId == attribute_id;
        }
        TEST_ASSERT_TRUE(listed);
    }
    check_list_size<Attributes::Sensors::TypeInfo>(with_delegate, 1);
    check_list_size<Attributes::AvailableSensorHandles::TypeInfo>(with_delegate, 1);
    check_list_size<Attributes::EnabledSensorHandles::TypeInfo>(with_delegate, 1);
    check_list_size<Attributes::SensorSchedule::TypeInfo>(with_delegate, 0);
    read_attribute<Attributes::NumberOfSensorScheduleTransitions::TypeInfo>(with_delegate, [](uint8_t transitions) {
        TEST_ASSERT_EQUAL_UINT8(k_number_of_transitions, transitions);
    });
}
