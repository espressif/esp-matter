/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#include <cstring>

#include <unity.h>
#include <esp_matter_ota_bdx_sender.h>
#include <esp_matter_ota_http_downloader.h>

#include <lib/support/BufferWriter.h>
#include <platform/CHIPDeviceLayer.h>
#include <protocols/bdx/BdxMessages.h>
#include <system/SystemPacketBuffer.h>
#include <transport/raw/MessageHeader.h>

#include "ota_provider_test_common.h"

using chip::bdx::TransferControlFlags;
using esp_matter::ota_provider::k_ota_image_file_identifier;
using esp_matter::ota_provider::ota_image_header_prefix_t;
using esp_matter::ota_provider::OtaBdxSender;
using esp_matter::ota_provider::test::stack_lock;
using esp_matter::ota_provider::test::test_peer;

namespace {

constexpr chip::FabricIndex k_fabric_index = 1;
constexpr chip::FabricIndex k_other_fabric_index = 2;
constexpr chip::NodeId k_requestor_node_id = 0x0000'0000'0000'2001;
constexpr chip::NodeId k_other_node_id = 0x0000'0000'0000'2002;
constexpr uint16_t k_block_size = 1024;

// Refused before any connection is opened, so no network is needed.
constexpr char k_image_url[] = "http://127.0.0.1/image.ota";

struct transfer_state {
    CHIP_ERROR prepare_error = CHIP_NO_ERROR;
    CHIP_ERROR message_error = CHIP_NO_ERROR;
    bool initialized = false;
    bool holds_exchange = false;
};

OtaBdxSender &get_sender()
{
    static OtaBdxSender sender;
    return sender;
}

esp_err_t parse_header(uint32_t file_identifier, uint64_t total_size, uint32_t header_size, size_t buf_size,
                       uint64_t *image_size)
{
    ota_image_header_prefix_t prefix = {};
    prefix.file_identifier = file_identifier;
    prefix.total_size = total_size;
    prefix.header_size = header_size;

    OtaBdxSender &sender = get_sender();
    sender.mOtaImageSize = 0;
    esp_err_t err = sender.ParseOtaImageHeader(reinterpret_cast<const uint8_t *>(&prefix), buf_size);
    *image_size = sender.mOtaImageSize;
    sender.mOtaImageSize = 0;
    return err;
}

// The provider accepts a QueryImage of (fabric_index, node_id), then the peer sends a BDX ReceiveInit.
transfer_state receive_init_from(const test_peer &peer, chip::FabricIndex authorized_fabric_index,
                                 chip::NodeId authorized_node_id)
{
    static const char file_designator[] = "image.ota";
    transfer_state state;
    OtaBdxSender &sender = get_sender();
    stack_lock lock;

    if (sender.InitializeTransfer(authorized_fabric_index, authorized_node_id) != ESP_OK) {
        state.prepare_error = CHIP_ERROR_INCORRECT_STATE;
        return state;
    }
    sender.SetOtaImageUrl(k_image_url);
    state.prepare_error =
        sender.PrepareForTransfer(&chip::DeviceLayer::SystemLayer(), chip::bdx::TransferRole::kSender,
                                  chip::BitFlags<TransferControlFlags>(TransferControlFlags::kReceiverDrive), k_block_size,
                                  chip::System::Clock::Seconds16(300), chip::System::Clock::Milliseconds32(50));
    if (state.prepare_error != CHIP_NO_ERROR) {
        sender.Reset();
        return state;
    }

    chip::bdx::ReceiveInit init;
    init.TransferCtlOptions.Set(TransferControlFlags::kReceiverDrive);
    init.MaxBlockSize = k_block_size;
    init.FileDesignator = reinterpret_cast<const uint8_t *>(file_designator);
    init.FileDesLength = static_cast<uint16_t>(strlen(file_designator));
    chip::Encoding::LittleEndian::PacketBufferWriter writer(chip::MessagePacketBuffer::New(init.MessageSize()));
    init.WriteToBuffer(writer);
    chip::System::PacketBufferHandle message = writer.Finalize();
    chip::PayloadHeader header;
    header.SetMessageType(chip::bdx::MessageType::ReceiveInit);

    state.message_error = sender.OnMessageReceived(peer.exchange(), header, std::move(message));
    // Normally done by the poll timer.
    sender.PollForOutput();

    state.initialized = sender.mInitialized;
    state.holds_exchange = (sender.mExchangeCtx != nullptr);
    // Also closes the exchange, if still held.
    sender.Reset();
    return state;
}

transfer_state run_receive_init(chip::FabricIndex peer_fabric_index, chip::NodeId peer_node_id)
{
    esp_matter::ota_provider::test::start_matter();
    test_peer peer;
    CHIP_ERROR err = CHIP_NO_ERROR;
    {
        stack_lock lock;
        err = peer.open(peer_fabric_index, peer_node_id);
    }
    TEST_ASSERT_TRUE(err == CHIP_NO_ERROR);

    transfer_state state = receive_init_from(peer, k_fabric_index, k_requestor_node_id);
    {
        stack_lock lock;
        // The sender already closed the exchange.
        peer.close(false);
    }
    TEST_ASSERT_TRUE(state.prepare_error == CHIP_NO_ERROR);
    TEST_ASSERT_TRUE(state.message_error == CHIP_NO_ERROR);
    return state;
}

} // namespace

TEST_CASE("ota_bdx_sender: OTA image header size is checked without wrapping", "[ota_provider]")
{
    uint64_t image_size = 0;
    TEST_ASSERT_EQUAL(ESP_OK, parse_header(k_ota_image_file_identifier, 4096, 64, sizeof(ota_image_header_prefix_t),
                                           &image_size));
    TEST_ASSERT_EQUAL_UINT64(4096, image_size);

    // Total size above 4 GiB.
    TEST_ASSERT_EQUAL(ESP_OK, parse_header(k_ota_image_file_identifier, 0x100000400ULL, 64,
                                           sizeof(ota_image_header_prefix_t), &image_size));
    TEST_ASSERT_EQUAL_UINT64(0x100000400ULL, image_size);

    // No payload after the header.
    const uint32_t header_size = 64;
    const uint64_t no_payload_size = header_size + sizeof(ota_image_header_prefix_t);

    TEST_ASSERT_EQUAL(ESP_ERR_INVALID_ARG, parse_header(k_ota_image_file_identifier, no_payload_size, header_size,
                                                        sizeof(ota_image_header_prefix_t), &image_size));
    TEST_ASSERT_EQUAL_UINT64(0, image_size);
    TEST_ASSERT_EQUAL(ESP_OK, parse_header(k_ota_image_file_identifier, no_payload_size + 1, header_size,
                                           sizeof(ota_image_header_prefix_t), &image_size));

    TEST_ASSERT_EQUAL(ESP_ERR_INVALID_ARG, parse_header(k_ota_image_file_identifier + 1, 4096, header_size,
                                                        sizeof(ota_image_header_prefix_t), &image_size));
    TEST_ASSERT_EQUAL(ESP_ERR_INVALID_ARG, parse_header(k_ota_image_file_identifier, 4096, header_size,
                                                        sizeof(ota_image_header_prefix_t) - 1, &image_size));

    // header_size + sizeof(prefix) wraps in 32 bits.
    const uint32_t wrapping_header_sizes[] = {
        UINT32_MAX,
        UINT32_MAX - static_cast<uint32_t>(sizeof(ota_image_header_prefix_t)) + 1,
        UINT32_MAX - static_cast<uint32_t>(sizeof(ota_image_header_prefix_t)) + 9,
    };
    for (uint32_t wrapping_size : wrapping_header_sizes) {
        TEST_ASSERT_EQUAL(ESP_ERR_INVALID_ARG, parse_header(k_ota_image_file_identifier, 1024, wrapping_size,
                                                            sizeof(ota_image_header_prefix_t), &image_size));
        TEST_ASSERT_EQUAL_UINT64(0, image_size);
    }
}

TEST_CASE("ota_bdx_sender: ReceiveInit is accepted only from the authorized requestor", "[ota_provider]")
{
    transfer_state state = run_receive_init(k_fabric_index, k_requestor_node_id);
    TEST_ASSERT_TRUE(state.initialized);
    TEST_ASSERT_TRUE(state.holds_exchange);

    // Another node on the same fabric.
    state = run_receive_init(k_fabric_index, k_other_node_id);
    TEST_ASSERT_FALSE(state.initialized);
    TEST_ASSERT_FALSE(state.holds_exchange);

    // The same node id on another fabric.
    state = run_receive_init(k_other_fabric_index, k_requestor_node_id);
    TEST_ASSERT_FALSE(state.initialized);
    TEST_ASSERT_FALSE(state.holds_exchange);
}
