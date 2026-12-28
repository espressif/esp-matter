/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#include <cstring>

#include <unity.h>
#include <esp_matter_ota_provider.h>

#include <app-common/zap-generated/cluster-objects.h>
#include <app/server-cluster/testing/FabricTestFixture.h>
#include <app/server-cluster/testing/MockCommandHandler.h>
#include <lib/support/TestPersistentStorageDelegate.h>
#include <platform/CHIPDeviceLayer.h>
#include <protocols/interaction_model/StatusCode.h>

#include "ota_provider_test_common.h"

using namespace chip::app::Clusters::OtaSoftwareUpdateProvider;
using chip::ByteSpan;
using chip::Protocols::InteractionModel::Status;
using esp_matter::ota_provider::EspOtaProvider;
using esp_matter::ota_provider::test::stack_lock;
using esp_matter::ota_provider::test::test_peer;

namespace {

constexpr chip::NodeId k_requestor_node_id = 0x0000'0000'0000'1001;
constexpr uint32_t k_new_version = 7;
constexpr char k_new_version_str[] = "v7.0";
constexpr char k_image_url[] = "https://example.com/firmware/image.ota";
constexpr size_t k_token_len = EspOtaProvider::kUpdateTokenLen;

const chip::app::ConcreteCommandPath k_query_path(0, Id, Commands::QueryImage::Id);
const chip::app::ConcreteCommandPath k_apply_path(0, Id, Commands::ApplyUpdateRequest::Id);
const chip::app::ConcreteCommandPath k_notify_path(0, Id, Commands::NotifyUpdateApplied::Id);

chip::FabricIndex s_fabric_index = chip::kUndefinedFabricIndex;

// Command handler of an Invoke on the peer's exchange.
class peer_command_handler : public chip::Testing::MockCommandHandler {
public:
    explicit peer_command_handler(const test_peer &peer) : m_exchange(peer.exchange())
    {
        chip::Access::SubjectDescriptor subject;
        subject.fabricIndex = peer.id().GetFabricIndex();
        subject.authMode = chip::Access::AuthMode::kCase;
        subject.subject = peer.id().GetNodeId();
        SetSubjectDescriptor(subject);
    }

    chip::Messaging::ExchangeContext *GetExchangeContext() const override
    {
        return m_exchange;
    }

private:
    chip::Messaging::ExchangeContext *m_exchange;
};

struct query_result {
    bool has_response = false;
    EspOtaProvider::OTAQueryStatus status = EspOtaProvider::OTAQueryStatus::kUnknownEnumValue;
    bool has_token = false;
    uint8_t token[k_token_len] = {0};
};

struct command_result {
    bool has_response = false;
    bool has_status = false;
    Status status = Status::Failure;
};

// Init() is skipped: it starts the DCL task, which needs the network.
EspOtaProvider &get_provider()
{
    esp_matter::ota_provider::test::start_matter();
    EspOtaProvider &provider = EspOtaProvider::GetInstance();
    if (s_fabric_index == chip::kUndefinedFabricIndex) {
        // The BDX image URI needs the provider's node id from the fabric table.
        static chip::TestPersistentStorageDelegate storage;
        static chip::Testing::FabricTestFixture fabric(&storage);
        chip::FabricIndex fabric_index = chip::kMinValidFabricIndex;
        CHIP_ERROR err = CHIP_NO_ERROR;
        {
            stack_lock lock;
            err = fabric.SetUpTestFabric(fabric_index);
            provider.mSystemLayer = &chip::DeviceLayer::SystemLayer();
            provider.mFabricTable = &fabric.GetFabricTable();
            provider.mDelayedQueryActionTimeSec = 0;
            provider.mUpdateAction = EspOtaProvider::OTAApplyUpdateAction::kProceed;
            provider.mDelayedApplyActionTimeSec = 0;
            provider.mPollInterval = 50;
            provider.mOtaAllowedDefault = false;
            provider.mOtaRequestorList = nullptr;
        }
        TEST_ASSERT_TRUE(err == CHIP_NO_ERROR);
        s_fabric_index = fabric_index;
    }
    return provider;
}

void open_peer(test_peer &peer, chip::NodeId node_id)
{
    CHIP_ERROR err = CHIP_NO_ERROR;
    {
        stack_lock lock;
        err = peer.open(s_fabric_index, node_id);
    }
    TEST_ASSERT_TRUE(err == CHIP_NO_ERROR);
}

void close_peer(test_peer &peer)
{
    stack_lock lock;
    peer.close();
}

EspOtaProvider::EspOtaRequestorEntry *new_requestor_entry(EspOtaProvider &provider, const test_peer &peer)
{
    EspOtaProvider::EspOtaRequestorEntry *entry = nullptr;
    {
        stack_lock lock;
        provider.RemoveOtaRequestorEntry(peer.id());
        if (provider.CreateOtaRequestorEntry(peer.id()) == ESP_OK) {
            entry = provider.FindOtaRequestorEntry(peer.id());
        }
    }
    TEST_ASSERT_NOT_NULL(entry);
    return entry;
}

query_result query_image(EspOtaProvider &provider, const test_peer &peer, EspOtaProvider::OTAQueryStatus dcl_status,
                         const char *image_url, const char *version_str)
{
    peer_command_handler handler(peer);
    {
        stack_lock lock;
        // State that HandleQueryImage keeps for the DCL lookup.
        provider.mSubjectDescriptor = handler.GetSubjectDescriptor();
        provider.mPeerNodeId = peer.id();
        provider.mPath = k_query_path;
        provider.mAsyncCommandHandle = chip::app::CommandHandler::Handle(&handler);
    }
    // Takes the stack lock itself.
    EspOtaProvider::FetchImageDoneCallback(dcl_status, image_url, 4096, k_new_version, version_str, &provider);
    {
        stack_lock lock;
        provider.mAsyncCommandHandle = nullptr;
        // Drop the pending BDX transfer, or the next query is Busy.
        provider.mOtaBdxSender.Reset();
    }

    query_result result;
    Commands::QueryImageResponse::DecodableType response;
    if (handler.HasResponse() && handler.DecodeResponse(response) == CHIP_NO_ERROR) {
        result.has_response = true;
        result.status = response.status;
        if (response.updateToken.HasValue() && response.updateToken.Value().size() == k_token_len) {
            result.has_token = true;
            memcpy(result.token, response.updateToken.Value().data(), k_token_len);
        }
    }
    return result;
}

query_result query_image_with_update(EspOtaProvider &provider, const test_peer &peer)
{
    return query_image(provider, peer, EspOtaProvider::OTAQueryStatus::kUpdateAvailable, k_image_url,
                       k_new_version_str);
}

command_result to_command_result(const peer_command_handler &handler)
{
    command_result result;
    result.has_response = handler.HasResponse();
    result.has_status = handler.HasStatus();
    if (result.has_status) {
        result.status = handler.GetLastStatus().status.GetStatus();
    }
    return result;
}

command_result apply_update(EspOtaProvider &provider, const test_peer &peer, ByteSpan token, uint32_t version)
{
    peer_command_handler handler(peer);
    Commands::ApplyUpdateRequest::DecodableType request;
    request.updateToken = token;
    request.newVersion = version;
    {
        stack_lock lock;
        provider.HandleApplyUpdateRequest(&handler, k_apply_path, request);
    }
    return to_command_result(handler);
}

command_result notify_update_applied(EspOtaProvider &provider, const test_peer &peer, ByteSpan token, uint32_t version)
{
    peer_command_handler handler(peer);
    Commands::NotifyUpdateApplied::DecodableType request;
    request.updateToken = token;
    request.softwareVersion = version;
    {
        stack_lock lock;
        provider.HandleNotifyUpdateApplied(&handler, k_notify_path, request);
    }
    return to_command_result(handler);
}

bool is_all_zero(const uint8_t *buf, size_t len)
{
    for (size_t i = 0; i < len; ++i) {
        if (buf[i] != 0) {
            return false;
        }
    }
    return true;
}

void assert_update_available(const query_result &result)
{
    TEST_ASSERT_TRUE(result.has_response);
    TEST_ASSERT_TRUE(result.status == EspOtaProvider::OTAQueryStatus::kUpdateAvailable);
    TEST_ASSERT_TRUE(result.has_token);
    TEST_ASSERT_FALSE(is_all_zero(result.token, k_token_len));
}

void assert_not_available(const query_result &result)
{
    TEST_ASSERT_TRUE(result.has_response);
    TEST_ASSERT_TRUE(result.status == EspOtaProvider::OTAQueryStatus::kNotAvailable);
    TEST_ASSERT_FALSE(result.has_token);
}

void assert_invalid_command(const command_result &result)
{
    TEST_ASSERT_FALSE(result.has_response);
    TEST_ASSERT_TRUE(result.has_status);
    TEST_ASSERT_TRUE(result.status == Status::InvalidCommand);
}

} // namespace

TEST_CASE("ota_provider: one-time permission is used up by the query it allows", "[ota_provider]")
{
    EspOtaProvider &provider = get_provider();
    test_peer peer;
    open_peer(peer, k_requestor_node_id);
    EspOtaProvider::EspOtaRequestorEntry *entry = new_requestor_entry(provider, peer);
    TEST_ASSERT_FALSE(entry->mOtaAllowed);
    TEST_ASSERT_FALSE(entry->mOtaAllowedOnce);

    esp_err_t err = ESP_FAIL;
    {
        stack_lock lock;
        err = provider.EnableOtaForNode(peer.id(), true);
    }
    TEST_ASSERT_EQUAL(ESP_OK, err);
    TEST_ASSERT_TRUE(entry->mOtaAllowedOnce);

    // No update available: the permission stays.
    assert_not_available(query_image(provider, peer, EspOtaProvider::OTAQueryStatus::kNotAvailable, nullptr, nullptr));
    TEST_ASSERT_TRUE(entry->mOtaAllowedOnce);

    assert_update_available(query_image_with_update(provider, peer));
    TEST_ASSERT_FALSE(entry->mOtaAllowedOnce);

    // Second query without a new permission.
    assert_not_available(query_image_with_update(provider, peer));
    TEST_ASSERT_TRUE(entry->mHasNewVersion);

    // A standing permission is not used up.
    entry = new_requestor_entry(provider, peer);
    {
        stack_lock lock;
        err = provider.EnableOtaForNode(peer.id(), false);
    }
    TEST_ASSERT_EQUAL(ESP_OK, err);
    TEST_ASSERT_TRUE(entry->mOtaAllowed);

    query_result first = query_image_with_update(provider, peer);
    assert_update_available(first);
    query_result second = query_image_with_update(provider, peer);
    assert_update_available(second);
    TEST_ASSERT_FALSE(memcmp(first.token, second.token, k_token_len) == 0);

    close_peer(peer);
}

TEST_CASE("ota_provider: ApplyUpdateRequest and NotifyUpdateApplied need an issued update token", "[ota_provider]")
{
    EspOtaProvider &provider = get_provider();
    test_peer peer;
    open_peer(peer, k_requestor_node_id);
    EspOtaProvider::EspOtaRequestorEntry *entry = new_requestor_entry(provider, peer);
    TEST_ASSERT_TRUE(is_all_zero(entry->mUpdateToken, k_token_len));
    entry->mOtaAllowedOnce = true;

    // No QueryImage accepted yet: stored token and version are zero.
    const uint8_t zero_token[k_token_len] = {0};
    assert_invalid_command(apply_update(provider, peer, ByteSpan(zero_token), 0));
    assert_invalid_command(notify_update_applied(provider, peer, ByteSpan(zero_token), 0));
    // A rejected command must not end the OTA.
    TEST_ASSERT_TRUE(entry->mOtaAllowedOnce);

    close_peer(peer);
}

TEST_CASE("ota_provider: update token is retired by NotifyUpdateApplied", "[ota_provider]")
{
    EspOtaProvider &provider = get_provider();
    test_peer peer;
    open_peer(peer, k_requestor_node_id);
    EspOtaProvider::EspOtaRequestorEntry *entry = new_requestor_entry(provider, peer);
    entry->mOtaAllowed = true;

    query_result query = query_image_with_update(provider, peer);
    assert_update_available(query);
    TEST_ASSERT_EQUAL_MEMORY(query.token, entry->mUpdateToken, k_token_len);

    uint8_t wrong_token[k_token_len];
    memcpy(wrong_token, query.token, k_token_len);
    wrong_token[0] ^= 0xff;
    assert_invalid_command(apply_update(provider, peer, ByteSpan(wrong_token), k_new_version));
    assert_invalid_command(apply_update(provider, peer, ByteSpan(query.token), k_new_version + 1));

    command_result applied = apply_update(provider, peer, ByteSpan(query.token), k_new_version);
    TEST_ASSERT_TRUE(applied.has_response);
    TEST_ASSERT_FALSE(applied.has_status);

    command_result notified = notify_update_applied(provider, peer, ByteSpan(query.token), k_new_version);
    TEST_ASSERT_TRUE(notified.has_status);
    TEST_ASSERT_TRUE(notified.status == Status::Success);
    TEST_ASSERT_TRUE(is_all_zero(entry->mUpdateToken, k_token_len));

    // Replay of the used token, then the all-zero token now stored.
    assert_invalid_command(notify_update_applied(provider, peer, ByteSpan(query.token), k_new_version));
    assert_invalid_command(apply_update(provider, peer, ByteSpan(query.token), k_new_version));
    const uint8_t zero_token[k_token_len] = {0};
    assert_invalid_command(apply_update(provider, peer, ByteSpan(zero_token), k_new_version));
    assert_invalid_command(notify_update_applied(provider, peer, ByteSpan(zero_token), k_new_version));

    close_peer(peer);
}

TEST_CASE("ota_provider: DCL result without image details issues no token", "[ota_provider]")
{
    EspOtaProvider &provider = get_provider();
    test_peer peer;
    open_peer(peer, k_requestor_node_id);
    EspOtaProvider::EspOtaRequestorEntry *entry = new_requestor_entry(provider, peer);
    entry->mOtaAllowed = true;

    query_result result =
        query_image(provider, peer, EspOtaProvider::OTAQueryStatus::kUpdateAvailable, nullptr, k_new_version_str);
    TEST_ASSERT_FALSE(result.has_token);
    result = query_image(provider, peer, EspOtaProvider::OTAQueryStatus::kUpdateAvailable, k_image_url, nullptr);
    TEST_ASSERT_FALSE(result.has_token);

    TEST_ASSERT_TRUE(is_all_zero(entry->mUpdateToken, k_token_len));
    TEST_ASSERT_EQUAL_STRING("", entry->mOtaImageUrl);
    TEST_ASSERT_EQUAL_STRING("", entry->mSoftwareVersionString);
    TEST_ASSERT_EQUAL_UINT32(0, entry->mSoftwareVersion);

    close_peer(peer);
}
