/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#pragma once

#include <unity.h>
#include <esp_matter.h>

#include <app/server/Server.h>
#include <lib/core/DataModelTypes.h>
#include <lib/core/ScopedNodeId.h>
#include <messaging/ExchangeContext.h>
#include <messaging/ExchangeDelegate.h>
#include <messaging/ExchangeMgr.h>
#include <platform/PlatformManager.h>
#include <transport/SessionHolder.h>
#include <transport/SessionManager.h>

#include "cluster_lifecycle_common.h"

namespace esp_matter::ota_provider::test {

// Unity fails a test with a longjmp, which skips destructors: release this before any TEST_ASSERT.
class stack_lock {
public:
    stack_lock()
    {
        chip::DeviceLayer::PlatformMgr().LockChipStack();
    }
    ~stack_lock()
    {
        chip::DeviceLayer::PlatformMgr().UnlockChipStack();
    }
    stack_lock(const stack_lock &) = delete;
    stack_lock &operator=(const stack_lock &) = delete;
};

inline void start_matter()
{
    esp_matter::test::get_or_create_node();
    esp_matter::test::start_matter_if_needed();
}

// A CASE session (SDK test key) with one exchange; no commissioning or network needed.
class test_peer {
public:
    // Call with the Matter stack locked.
    CHIP_ERROR open(chip::FabricIndex fabric_index, chip::NodeId node_id)
    {
        static uint16_t s_next_session_id = 0x4f00;
        const uint16_t session_id = s_next_session_id++;
        const chip::Transport::PeerAddress address =
            chip::Transport::PeerAddress::UDP(chip::Inet::IPAddress::Loopback(chip::Inet::IPAddressType::kIPv6), 5540);
        chip::Server &server = chip::Server::GetInstance();
        ReturnErrorOnFailure(server.GetSecureSessionManager().InjectCaseSessionWithTestKey(
                                 m_session, session_id, static_cast<uint16_t>(session_id + 0x1000), k_local_node_id, node_id, fabric_index,
                                 address, chip::CryptoContext::SessionRole::kResponder));
        m_exchange = server.GetExchangeManager().NewContext(m_session.Get().Value(), &m_delegate);
        VerifyOrReturnError(m_exchange != nullptr, CHIP_ERROR_NO_MEMORY);
        m_id = chip::ScopedNodeId(node_id, fabric_index);
        return CHIP_NO_ERROR;
    }

    // Call with the Matter stack locked. Pass false when the code under test already closed the exchange.
    void close(bool close_exchange = true)
    {
        if (m_exchange && close_exchange) {
            m_exchange->Close();
        }
        m_exchange = nullptr;
        if (m_session) {
            m_session->AsSecureSession()->MarkForEviction();
        }
        m_session.Release();
    }

    chip::Messaging::ExchangeContext *exchange() const
    {
        return m_exchange;
    }

    const chip::ScopedNodeId &id() const
    {
        return m_id;
    }

private:
    class null_delegate : public chip::Messaging::ExchangeDelegate {
        CHIP_ERROR OnMessageReceived(chip::Messaging::ExchangeContext *, const chip::PayloadHeader &,
                                     chip::System::PacketBufferHandle &&) override
        {
            return CHIP_NO_ERROR;
        }
        void OnResponseTimeout(chip::Messaging::ExchangeContext *) override {}
    };

    static constexpr chip::NodeId k_local_node_id = 0x0000'0000'0000'0A01;

    null_delegate m_delegate;
    chip::SessionHolder m_session;
    chip::Messaging::ExchangeContext *m_exchange = nullptr;
    chip::ScopedNodeId m_id;
};

} // namespace esp_matter::ota_provider::test
