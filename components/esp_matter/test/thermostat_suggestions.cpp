/*
 * SPDX-FileCopyrightText: 2027 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

// The Thermostat Suggestions feature has no store-backed default: the cluster is registered only when the
// application provides a ThermostatSuggestions::Delegate through Thermostat::SetDelegates().

#include <unity.h>

#include <esp_matter.h>
#include <esp_matter_core.h>
#include <nvs_flash.h>

#include <app/data-model-provider/tests/ReadTesting.h>
#include <data_model_provider/clusters/thermostat/integration.h>
#include <data_model_provider/esp_matter_data_model_provider.h>
#include <lib/core/TLV.h>
#include <lib/support/ReadOnlyBuffer.h>

#include <memory>
#include <vector>

#include "common.h"

using namespace esp_matter;
using namespace chip::app::Clusters;

namespace {

constexpr uint8_t k_handle[] = { 0x01 };
constexpr uint8_t k_suggestion_id = 42;
constexpr uint8_t k_max_suggestions = 3;

// No presets: only what the cluster needs to serve the suggestions.
class PresetsDelegate : public Thermostat::ThermostatPresets::Delegate {
public:
    CHIP_ERROR GetPresetTypeAtIndex(size_t, Thermostat::Structs::PresetTypeStruct::Type &) override
    {
        return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
    }
    uint8_t GetNumberOfPresets() override
    {
        return 0;
    }
    CHIP_ERROR GetPresetAtIndex(size_t, Thermostat::PresetStructWithOwnedMembers &) override
    {
        return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
    }
    CHIP_ERROR GetPendingPresetAtIndex(size_t, Thermostat::PresetStructWithOwnedMembers &) override
    {
        return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
    }
    CHIP_ERROR GetActivePresetHandle(chip::app::DataModel::Nullable<chip::MutableByteSpan> &handle) override
    {
        handle.SetNull();
        return CHIP_NO_ERROR;
    }
    CHIP_ERROR SetActivePresetHandle(const chip::app::DataModel::Nullable<chip::ByteSpan> &) override
    {
        return CHIP_ERROR_NOT_IMPLEMENTED;
    }
    void InitializePendingPresets() override {}
    void ClearPendingPresetList() override {}
    CHIP_ERROR AppendToPendingPresetList(const Thermostat::PresetStructWithOwnedMembers &) override
    {
        return CHIP_ERROR_NOT_IMPLEMENTED;
    }
    CHIP_ERROR CommitPendingPresets() override
    {
        return CHIP_NO_ERROR;
    }
};

// One suggestion, which is the current one until it is removed.
class SuggestionsDelegate : public Thermostat::ThermostatSuggestions::Delegate {
public:
    uint8_t GetMaxThermostatSuggestions() override
    {
        return k_max_suggestions;
    }
    uint8_t GetNumberOfThermostatSuggestions() override
    {
        return m_present ? 1 : 0;
    }
    CHIP_ERROR GetThermostatSuggestionAtIndex(
        size_t index, Thermostat::ThermostatSuggestionStructWithOwnedMembers &suggestion) override
    {
        VerifyOrReturnError(m_present && index == 0, CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
        suggestion.SetUniqueID(k_suggestion_id);
        return suggestion.SetPresetHandle(chip::ByteSpan(k_handle));
    }
    void GetCurrentThermostatSuggestion(
        chip::app::DataModel::Nullable<Thermostat::ThermostatSuggestionStructWithOwnedMembers> &current) override
    {
        current.SetNull();
        Thermostat::ThermostatSuggestionStructWithOwnedMembers suggestion;
        if (GetThermostatSuggestionAtIndex(0, suggestion) == CHIP_NO_ERROR) {
            current.SetNonNull(suggestion);
        }
    }
    chip::app::DataModel::Nullable<Thermostat::ThermostatSuggestionNotFollowingReasonBitmap>
    GetThermostatSuggestionNotFollowingReason() override
    {
        return chip::app::DataModel::NullNullable;
    }
    CHIP_ERROR GetUniqueID(uint8_t &) override
    {
        return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
    }
    CHIP_ERROR AppendToThermostatSuggestionsList(
        const Thermostat::Structs::ThermostatSuggestionStruct::Type &) override
    {
        return CHIP_ERROR_NOT_IMPLEMENTED;
    }
    CHIP_ERROR RemoveFromThermostatSuggestionsList(size_t index) override
    {
        VerifyOrReturnError(m_present && index == 0, CHIP_ERROR_NOT_FOUND);
        m_present = false;
        return CHIP_NO_ERROR;
    }
    CHIP_ERROR ReEvaluateCurrentSuggestion() override
    {
        return CHIP_NO_ERROR;
    }

private:
    bool m_present = true;
};

uint16_t create_thermostat_endpoint(node_t *node)
{
    endpoint::thermostat::config_t config;
    config.thermostat.feature_flags = cluster::thermostat::feature::heating::get_id() |
                                      cluster::thermostat::feature::presets::get_id() |
                                      cluster::thermostat::feature::thermostat_suggestions::get_id();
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

void check_suggestion_count(uint16_t endpoint_id, size_t expected)
{
    read_attribute<Thermostat::Attributes::ThermostatSuggestions::TypeInfo>(endpoint_id, [expected](const auto & list) {
        size_t size = 0;
        TEST_ASSERT_TRUE(list.ComputeSize(&size) == CHIP_NO_ERROR);
        TEST_ASSERT_EQUAL(expected, size);
    });
}

// Invokes RemoveThermostatSuggestion on the registered server. The command has no response payload, so the
// cluster does not use the command handler.
chip::Protocols::InteractionModel::Status remove_suggestion(uint16_t endpoint_id, uint8_t unique_id)
{
    namespace Command = Thermostat::Commands::RemoveThermostatSuggestion;
    uint8_t buffer[32];
    chip::TLV::TLVWriter writer;
    writer.Init(buffer);
    Command::Type command;
    command.uniqueID = unique_id;
    TEST_ASSERT_TRUE(chip::app::DataModel::Encode(writer, chip::TLV::AnonymousTag(), command) == CHIP_NO_ERROR);
    TEST_ASSERT_TRUE(writer.Finalize() == CHIP_NO_ERROR);
    chip::TLV::TLVReader reader;
    reader.Init(buffer, writer.GetLengthWritten());
    TEST_ASSERT_TRUE(reader.Next() == CHIP_NO_ERROR);

    const chip::Access::SubjectDescriptor subject;
    const chip::app::DataModel::InvokeRequest request(
        chip::app::ConcreteCommandPath(endpoint_id, Thermostat::Id, Command::Id), subject);
    // The cluster reports the changed attributes, which requires the stack lock.
    esp_matter::lock::ScopedChipStackLock lock(portMAX_DELAY);
    auto status = Thermostat::FindClusterOnEndpoint(endpoint_id)->InvokeCommand(request, reader, nullptr);
    TEST_ASSERT_TRUE(status.has_value());
    return status->GetStatusCode().GetStatus();
}

} // namespace

TEST_CASE("thermostat suggestions feature is served by the application delegate", "[thermostat_suggestions]")
{
    namespace Attributes = Thermostat::Attributes;
    namespace Commands = Thermostat::Commands;
    using chip::Protocols::InteractionModel::Status;
    constexpr uint32_t k_attributes[] = {
        Attributes::MaxThermostatSuggestions::Id, Attributes::ThermostatSuggestions::Id,
        Attributes::CurrentThermostatSuggestion::Id, Attributes::ThermostatSuggestionNotFollowingReason::Id,
    };

    TEST_ASSERT_EQUAL(ESP_OK, nvs_flash_init());
    test::suppress_matter_logs();

    node::config_t node_config;
    node_t *node = node::create(&node_config, nullptr, nullptr);
    TEST_ASSERT_NOT_NULL(node);
    uint16_t with_delegate = create_thermostat_endpoint(node);
    uint16_t without_delegate = create_thermostat_endpoint(node);

    // The feature creates its attributes and commands in the esp-matter data model.
    cluster_t *cluster = cluster::get(with_delegate, Thermostat::Id);
    TEST_ASSERT_NOT_NULL(cluster);
    for (uint32_t attribute_id : k_attributes) {
        TEST_ASSERT_NOT_NULL(attribute::get(cluster, attribute_id));
    }
    TEST_ASSERT_NOT_NULL(command::get(cluster, Commands::AddThermostatSuggestion::Id, COMMAND_FLAG_ACCEPTED));
    TEST_ASSERT_NOT_NULL(command::get(cluster, Commands::RemoveThermostatSuggestion::Id, COMMAND_FLAG_ACCEPTED));
    TEST_ASSERT_NOT_NULL(command::get(cluster, Commands::AddThermostatSuggestionResponse::Id, COMMAND_FLAG_GENERATED));

    static PresetsDelegate presets;
    static SuggestionsDelegate suggestions;
    Thermostat::EndpointDelegates delegates;
    delegates.presets = &presets;
    Thermostat::SetDelegates(without_delegate, delegates);
    delegates.suggestions = &suggestions;
    Thermostat::SetDelegates(with_delegate, delegates);

    TEST_ASSERT_EQUAL(ESP_OK, esp_matter::start(nullptr));

    TEST_ASSERT_NULL(Thermostat::FindClusterOnEndpoint(without_delegate));

    Thermostat::ThermostatClusterBase *server = Thermostat::FindClusterOnEndpoint(with_delegate);
    TEST_ASSERT_NOT_NULL(server);
    const chip::app::ConcreteClusterPath path(with_delegate, Thermostat::Id);

    // The server lists the attributes and commands.
    chip::ReadOnlyBufferBuilder<chip::app::DataModel::AttributeEntry> attributes_builder;
    TEST_ASSERT_TRUE(server->Attributes(path, attributes_builder) == CHIP_NO_ERROR);
    auto attributes = attributes_builder.TakeBuffer();
    for (uint32_t attribute_id : k_attributes) {
        bool listed = false;
        for (const auto &entry : attributes) {
            listed = listed || entry.attributeId == attribute_id;
        }
        TEST_ASSERT_TRUE(listed);
    }
    chip::ReadOnlyBufferBuilder<chip::app::DataModel::AcceptedCommandEntry> commands_builder;
    TEST_ASSERT_TRUE(server->AcceptedCommands(path, commands_builder) == CHIP_NO_ERROR);
    bool add_listed = false;
    bool remove_listed = false;
    auto commands = commands_builder.TakeBuffer();
    for (const auto &entry : commands) {
        add_listed = add_listed || entry.commandId == Commands::AddThermostatSuggestion::Id;
        remove_listed = remove_listed || entry.commandId == Commands::RemoveThermostatSuggestion::Id;
    }
    TEST_ASSERT_TRUE(add_listed);
    TEST_ASSERT_TRUE(remove_listed);

    // Reads reach the delegate.
    read_attribute<Attributes::MaxThermostatSuggestions::TypeInfo>(with_delegate, [](uint8_t max) {
        TEST_ASSERT_EQUAL_UINT8(k_max_suggestions, max);
    });
    read_attribute<Attributes::CurrentThermostatSuggestion::TypeInfo>(with_delegate, [](const auto & current) {
        TEST_ASSERT_FALSE(current.IsNull());
        TEST_ASSERT_EQUAL_UINT8(k_suggestion_id, current.Value().uniqueID);
    });
    read_attribute<Attributes::ThermostatSuggestionNotFollowingReason::TypeInfo>(with_delegate, [](const auto & reason) {
        TEST_ASSERT_TRUE(reason.IsNull());
    });
    check_suggestion_count(with_delegate, 1);

    // So do commands.
    TEST_ASSERT_TRUE(remove_suggestion(with_delegate, k_suggestion_id + 1) == Status::NotFound);
    check_suggestion_count(with_delegate, 1);
    TEST_ASSERT_TRUE(remove_suggestion(with_delegate, k_suggestion_id) == Status::Success);
    check_suggestion_count(with_delegate, 0);
}
