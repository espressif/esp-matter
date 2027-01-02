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
#include <app/server-cluster/testing/MockCommandHandler.h>
#include <data_model_provider/clusters/thermostat/integration.h>
#include <data_model_provider/esp_matter_data_model_provider.h>
#include <lib/core/TLV.h>
#include <lib/support/ReadOnlyBuffer.h>
#include <system/RAIIMockClock.h>

#include <memory>
#include <optional>
#include <vector>

#include "common.h"

using namespace esp_matter;
using namespace chip::app::Clusters;

namespace {

constexpr uint8_t k_handle[] = { 0x01 };
constexpr uint8_t k_suggestion_id = 42;
constexpr uint8_t k_max_suggestions = 1;
constexpr uint64_t k_unix_time_s = 1700000000;

// One preset, which the suggestions refer to.
class PresetsDelegate : public Thermostat::ThermostatPresets::Delegate {
public:
    CHIP_ERROR GetPresetTypeAtIndex(size_t, Thermostat::Structs::PresetTypeStruct::Type &) override
    {
        return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
    }
    uint8_t GetNumberOfPresets() override
    {
        return 1;
    }
    CHIP_ERROR GetPresetAtIndex(size_t index, Thermostat::PresetStructWithOwnedMembers &preset) override
    {
        VerifyOrReturnError(index == 0, CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
        preset.SetPresetScenario(Thermostat::PresetScenarioEnum::kOccupied);
        return preset.SetPresetHandle(chip::app::DataModel::MakeNullable(chip::ByteSpan(k_handle)));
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

// Stores one suggestion, which is the current one until it is removed.
class SuggestionsDelegate : public Thermostat::ThermostatSuggestions::Delegate {
public:
    uint8_t GetMaxThermostatSuggestions() override
    {
        return k_max_suggestions;
    }
    uint8_t GetNumberOfThermostatSuggestions() override
    {
        return m_suggestion.has_value() ? 1 : 0;
    }
    CHIP_ERROR GetThermostatSuggestionAtIndex(
        size_t index, Thermostat::ThermostatSuggestionStructWithOwnedMembers &suggestion) override
    {
        VerifyOrReturnError(m_suggestion.has_value() && index == 0, CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
        suggestion = *m_suggestion;
        return CHIP_NO_ERROR;
    }
    void GetCurrentThermostatSuggestion(
        chip::app::DataModel::Nullable<Thermostat::ThermostatSuggestionStructWithOwnedMembers> &current) override
    {
        current.SetNull();
        if (m_suggestion.has_value()) {
            current.SetNonNull(*m_suggestion);
        }
    }
    chip::app::DataModel::Nullable<Thermostat::ThermostatSuggestionNotFollowingReasonBitmap>
    GetThermostatSuggestionNotFollowingReason() override
    {
        return chip::app::DataModel::NullNullable;
    }
    CHIP_ERROR GetUniqueID(uint8_t &unique_id) override
    {
        unique_id = k_suggestion_id;
        return CHIP_NO_ERROR;
    }
    CHIP_ERROR AppendToThermostatSuggestionsList(
        const Thermostat::Structs::ThermostatSuggestionStruct::Type &suggestion) override
    {
        VerifyOrReturnError(!m_suggestion.has_value(), CHIP_ERROR_NO_MEMORY);
        m_suggestion.emplace(suggestion);
        return CHIP_NO_ERROR;
    }
    CHIP_ERROR RemoveFromThermostatSuggestionsList(size_t index) override
    {
        VerifyOrReturnError(m_suggestion.has_value() && index == 0, CHIP_ERROR_NOT_FOUND);
        m_suggestion.reset();
        return CHIP_NO_ERROR;
    }
    CHIP_ERROR ReEvaluateCurrentSuggestion() override
    {
        return CHIP_NO_ERROR;
    }

private:
    std::optional<Thermostat::ThermostatSuggestionStructWithOwnedMembers> m_suggestion;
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

// Invokes the command on the registered server, with the clock set to `unix_time_s` (0: not synchronized).
// Returns no status when the cluster added a response to `handler`.
template <typename Command>
std::optional<chip::Protocols::InteractionModel::Status> invoke(uint16_t endpoint_id, const Command &command,
                                                                chip::Testing::MockCommandHandler &handler,
                                                                uint64_t unix_time_s = k_unix_time_s)
{
    uint8_t buffer[64];
    chip::TLV::TLVWriter writer;
    writer.Init(buffer);
    TEST_ASSERT_TRUE(chip::app::DataModel::Encode(writer, chip::TLV::AnonymousTag(), command) == CHIP_NO_ERROR);
    TEST_ASSERT_TRUE(writer.Finalize() == CHIP_NO_ERROR);
    chip::TLV::TLVReader reader;
    reader.Init(buffer, writer.GetLengthWritten());
    TEST_ASSERT_TRUE(reader.Next() == CHIP_NO_ERROR);

    const chip::Access::SubjectDescriptor subject;
    const chip::app::DataModel::InvokeRequest request(
        chip::app::ConcreteCommandPath(endpoint_id, Thermostat::Id, Command::GetCommandId()), subject);
    // The cluster reports the changed attributes, which requires the stack lock. The lock also keeps the
    // Matter task from using the mock clock.
    esp_matter::lock::ScopedChipStackLock lock(portMAX_DELAY);
    chip::System::Clock::Internal::RAIIMockClock clock;
    if (unix_time_s != 0) {
        TEST_ASSERT_TRUE(clock.SetClock_RealTime(chip::System::Clock::Seconds64(unix_time_s)) == CHIP_NO_ERROR);
    }
    auto status = Thermostat::FindClusterOnEndpoint(endpoint_id)->InvokeCommand(request, reader, &handler);
    if (!status.has_value()) {
        return std::nullopt;
    }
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

    // AddThermostatSuggestion needs a synchronized clock and an existing preset.
    chip::Testing::MockCommandHandler handler;
    Commands::AddThermostatSuggestion::Type add;
    add.presetHandle = chip::ByteSpan(k_handle);
    add.effectiveTime.SetNull();
    add.expirationInMinutes = 60;
    TEST_ASSERT_TRUE(invoke(with_delegate, add, handler, 0) == Status::InvalidInState);
    constexpr uint8_t k_unknown_handle[] = { 0x02 };
    add.presetHandle = chip::ByteSpan(k_unknown_handle);
    TEST_ASSERT_TRUE(invoke(with_delegate, add, handler) == Status::NotFound);
    check_suggestion_count(with_delegate, 0);
    TEST_ASSERT_FALSE(handler.HasResponse());

    // The suggestion is stored by the delegate, and the response has the id that the delegate chose.
    add.presetHandle = chip::ByteSpan(k_handle);
    TEST_ASSERT_FALSE(invoke(with_delegate, add, handler).has_value());
    TEST_ASSERT_EQUAL(1, handler.GetResponseCount());
    TEST_ASSERT_EQUAL(Commands::AddThermostatSuggestionResponse::Id, handler.GetResponseCommandId());
    Commands::AddThermostatSuggestionResponse::DecodableType response;
    TEST_ASSERT_TRUE(handler.DecodeResponse(response) == CHIP_NO_ERROR);
    TEST_ASSERT_EQUAL_UINT8(k_suggestion_id, response.uniqueID);

    // Reads reach the delegate.
    uint32_t now = 0;
    TEST_ASSERT_TRUE(chip::UnixEpochToChipEpochTime(static_cast<uint32_t>(k_unix_time_s), now));
    read_attribute<Attributes::MaxThermostatSuggestions::TypeInfo>(with_delegate, [](uint8_t max) {
        TEST_ASSERT_EQUAL_UINT8(k_max_suggestions, max);
    });
    read_attribute<Attributes::CurrentThermostatSuggestion::TypeInfo>(with_delegate, [now](const auto & current) {
        TEST_ASSERT_FALSE(current.IsNull());
        TEST_ASSERT_EQUAL_UINT8(k_suggestion_id, current.Value().uniqueID);
        TEST_ASSERT_TRUE(current.Value().presetHandle.data_equal(chip::ByteSpan(k_handle)));
        TEST_ASSERT_EQUAL_UINT32(now, current.Value().effectiveTime);
        TEST_ASSERT_EQUAL_UINT32(now + 60 * 60, current.Value().expirationTime);
    });
    read_attribute<Attributes::ThermostatSuggestionNotFollowingReason::TypeInfo>(with_delegate, [](const auto & reason) {
        TEST_ASSERT_TRUE(reason.IsNull());
    });
    check_suggestion_count(with_delegate, 1);

    // The list is full.
    TEST_ASSERT_TRUE(invoke(with_delegate, add, handler) == Status::ResourceExhausted);

    Commands::RemoveThermostatSuggestion::Type remove;
    remove.uniqueID = k_suggestion_id + 1;
    TEST_ASSERT_TRUE(invoke(with_delegate, remove, handler) == Status::NotFound);
    check_suggestion_count(with_delegate, 1);
    remove.uniqueID = k_suggestion_id;
    TEST_ASSERT_TRUE(invoke(with_delegate, remove, handler) == Status::Success);
    check_suggestion_count(with_delegate, 0);
}
