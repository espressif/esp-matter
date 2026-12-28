// Copyright 2025 Espressif Systems (Shanghai) PTE LTD
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

/**
 * Since we will not use ember data model anymore, but the upstream code still uses ember APIs so we define
 * these stub functions to make upstream code access our esp_matter data model instead of ember data model.
 */

#include <esp_matter_attribute_utils.h>
#include <esp_matter_data_model.h>
#include <esp_matter_data_model_priv.h>

#include <app-common/zap-generated/attribute-type.h>
#include <app/AttributePathParams.h>
#include <app/reporting/reporting.h>
#include <app/util/MarkAttributeDirty.h>
#include <app/util/attribute-storage.h>
#include <app/util/attribute-table.h>
#include <app/util/endpoint-config-api.h>
#include <lib/core/DataModelTypes.h>
#include <protocols/interaction_model/StatusCode.h>

#include <cstdint>

#include "esp_matter_attr_val_ember_buffer.h"

using chip::Protocols::InteractionModel::Status;

namespace {

esp_matter::endpoint_t *get_endpoint_at_index(uint16_t index)
{
    esp_matter::endpoint_t *ep = esp_matter::endpoint::get_first(esp_matter::node::get());
    uint16_t idx = 0;
    while (idx < index && ep) {
        ep = esp_matter::endpoint::get_next(ep);
        idx++;
    }
    return ep;
}

Status get_raw_data_buffer_from_attr_val(const esp_matter_attr_val_t &val, uint8_t *dataPtr, uint16_t readLength)
{
    switch (val.get_storage_type()) {
    case ESP_MATTER_VAL_TYPE_BOOLEAN: {
        if (readLength < sizeof(bool) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<bool>;
        if (val.is_null()) {
            Traits::SetNull(*(uint8_t *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.b, *dataPtr);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_FLOAT: {
        if (readLength < sizeof(float) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<float>;
        if (val.is_null()) {
            Traits::SetNull(*(float *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.f, *(float *)dataPtr);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_OCTET_STRING:
    case ESP_MATTER_VAL_TYPE_CHAR_STRING: {
        if (readLength < val.val.a.t || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        uint8_t len = val.val.a.s;
        memcpy(dataPtr, &len, sizeof(len));
        // UINT8_MAX is reserved for null value
        if (len < UINT8_MAX) {
            memcpy(dataPtr + sizeof(len), val.val.a.b, len);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_LONG_OCTET_STRING:
    case ESP_MATTER_VAL_TYPE_LONG_CHAR_STRING: {
        if (readLength < val.val.a.t || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        memcpy(dataPtr, &val.val.a.s, sizeof(val.val.a.s));
        // UINT16_MAX is reserved for null value
        if (val.val.a.s < UINT16_MAX) {
            memcpy(dataPtr + sizeof(val.val.a.s), val.val.a.b, val.val.a.s);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_INT8: {
        if (readLength < sizeof(int8_t) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<int8_t>;
        if (val.is_null()) {
            Traits::SetNull(*(int8_t *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.i8, *(int8_t *)dataPtr);
        }
        break;
    }
    case ESP_MATTER_VAL_TYPE_UINT8: {
        if (readLength < sizeof(uint8_t) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<uint8_t>;
        if (val.is_null()) {
            Traits::SetNull(*dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.u8, *dataPtr);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_INT16: {
        if (readLength < sizeof(int16_t) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<int16_t>;
        if (val.is_null()) {
            Traits::SetNull(*(int16_t *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.i16, *(int16_t *)dataPtr);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_UINT16: {
        if (readLength < sizeof(uint16_t) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<uint16_t>;
        if (val.is_null()) {
            Traits::SetNull(*(uint16_t *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.u16, *(uint16_t *)dataPtr);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_INT32: {
        if (readLength < sizeof(int32_t) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<int32_t>;
        if (val.is_null()) {
            Traits::SetNull(*(int32_t *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.i32, *(int32_t *)dataPtr);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_UINT32: {
        if (readLength < sizeof(uint32_t) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<uint32_t>;
        if (val.is_null()) {
            Traits::SetNull(*(uint32_t *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.u32, *(uint32_t *)dataPtr);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_INT64: {
        if (readLength < sizeof(int64_t) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<int64_t>;
        if (val.is_null()) {
            Traits::SetNull(*(int64_t *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.i64, *(int64_t *)dataPtr);
        }
        break;
    }

    case ESP_MATTER_VAL_TYPE_UINT64: {
        if (readLength < sizeof(uint64_t) || !dataPtr) {
            return chip::Protocols::InteractionModel::Status::ResourceExhausted;
        }
        using Traits = chip::app::NumericAttributeTraits<uint64_t>;
        if (val.is_null()) {
            Traits::SetNull(*(uint64_t *)dataPtr);
        } else {
            Traits::WorkingToStorage(val.val.u64, *(uint64_t *)dataPtr);
        }
        break;
    }

    default:
        return chip::Protocols::InteractionModel::Status::InvalidDataType;
    }
    return chip::Protocols::InteractionModel::Status::Success;
}

Status get_attr_val_from_raw_data_buffer(uint8_t *value, EmberAfAttributeType dataType, esp_matter_attr_val_t &val,
                                         bool is_nullable)
{
    switch (dataType) {
    case ZCL_BOOLEAN_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<bool>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        val = esp_matter_attr_val((bool)attribute_value);
        break;
    }

    case ZCL_CHAR_STRING_ATTRIBUTE_TYPE: {
        uint8_t data_count = 0;
        memcpy(&data_count, &value[0], sizeof(uint8_t));
        if (is_nullable && data_count == UINT8_MAX) {
            val = esp_matter_attr_val((char *)nullptr, data_count);
        } else if (data_count < UINT8_MAX) {
            val = esp_matter_attr_val((char *)(value + sizeof(uint8_t)), data_count);
        }
        break;
    }

    case ZCL_LONG_CHAR_STRING_ATTRIBUTE_TYPE: {
        uint16_t data_count = 0;
        memcpy(&data_count, &value[0], sizeof(uint16_t));
        if (is_nullable && data_count == UINT16_MAX) {
            val = esp_matter_attr_val((char *)nullptr, data_count, true);
        } else if (data_count < UINT16_MAX) {
            val = esp_matter_attr_val((char *)(value + sizeof(uint16_t)), data_count, true);
        }
        break;
    }

    case ZCL_OCTET_STRING_ATTRIBUTE_TYPE:
    case ZCL_IPADR_ATTRIBUTE_TYPE:
    case ZCL_IPV4ADR_ATTRIBUTE_TYPE:
    case ZCL_IPV6ADR_ATTRIBUTE_TYPE:
    case ZCL_IPV6PRE_ATTRIBUTE_TYPE:
    case ZCL_HWADR_ATTRIBUTE_TYPE: {
        uint8_t data_count = 0;
        memcpy(&data_count, &value[0], sizeof(uint8_t));
        if (is_nullable && data_count == UINT8_MAX) {
            val = esp_matter_attr_val((uint8_t *)nullptr, data_count);
        } else if (data_count < UINT8_MAX) {
            val = esp_matter_attr_val((value + sizeof(uint8_t)), data_count);
        }
        break;
    }

    case ZCL_LONG_OCTET_STRING_ATTRIBUTE_TYPE: {
        uint16_t data_count = 0;
        memcpy(&data_count, &value[0], sizeof(uint16_t));
        if (is_nullable && data_count == UINT16_MAX) {
            val = esp_matter_attr_val((uint8_t *)nullptr, data_count, true);
        } else if (data_count < UINT16_MAX) {
            val = esp_matter_attr_val((value + sizeof(uint16_t)), data_count, true);
        }
        break;
    }

    case ZCL_INT8S_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<int8_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<int8_t>());
            } else {
                val = esp_matter_attr_val(nullable<int8_t>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    case ZCL_INT8U_ATTRIBUTE_TYPE:
    case ZCL_ACTION_ID_ATTRIBUTE_TYPE:
    case ZCL_TAG_ATTRIBUTE_TYPE:
    case ZCL_NAMESPACE_ATTRIBUTE_TYPE:
    case ZCL_FABRIC_IDX_ATTRIBUTE_TYPE:
    case ZCL_PERCENT_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint8_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint8_t>());
            } else {
                val = esp_matter_attr_val(nullable<uint8_t>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    case ZCL_INT16S_ATTRIBUTE_TYPE:
    case ZCL_TEMPERATURE_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<int16_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<int16_t>());
            } else {
                val = esp_matter_attr_val(nullable<int16_t>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    case ZCL_INT16U_ATTRIBUTE_TYPE:
    case ZCL_ENTRY_IDX_ATTRIBUTE_TYPE:
    case ZCL_GROUP_ID_ATTRIBUTE_TYPE:
    case ZCL_ENDPOINT_NO_ATTRIBUTE_TYPE:
    case ZCL_VENDOR_ID_ATTRIBUTE_TYPE:
    case ZCL_PERCENT100THS_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint16_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint16_t>());
            } else {
                val = esp_matter_attr_val(nullable<uint16_t>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    case ZCL_INT32S_ATTRIBUTE_TYPE:
    case ZCL_INT24S_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<int32_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<int32_t>());
            } else {
                val = esp_matter_attr_val(nullable<int32_t>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    case ZCL_INT32U_ATTRIBUTE_TYPE:
    case ZCL_TRANS_ID_ATTRIBUTE_TYPE:
    case ZCL_CLUSTER_ID_ATTRIBUTE_TYPE:
    case ZCL_ATTRIB_ID_ATTRIBUTE_TYPE:
    case ZCL_FIELD_ID_ATTRIBUTE_TYPE:
    case ZCL_EVENT_ID_ATTRIBUTE_TYPE:
    case ZCL_COMMAND_ID_ATTRIBUTE_TYPE:
    case ZCL_EPOCH_S_ATTRIBUTE_TYPE:
    case ZCL_ELAPSED_S_ATTRIBUTE_TYPE:
    case ZCL_DATA_VER_ATTRIBUTE_TYPE:
    case ZCL_DEVTYPE_ID_ATTRIBUTE_TYPE:
    case ZCL_INT24U_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint32_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint32_t>());
            } else {
                val = esp_matter_attr_val(nullable<uint32_t>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    case ZCL_INT64S_ATTRIBUTE_TYPE:
    case ZCL_ENERGY_MWH_ATTRIBUTE_TYPE:
    case ZCL_AMPERAGE_MA_ATTRIBUTE_TYPE:
    case ZCL_POWER_MW_ATTRIBUTE_TYPE:
    case ZCL_INT56S_ATTRIBUTE_TYPE:
    case ZCL_INT48S_ATTRIBUTE_TYPE:
    case ZCL_INT40S_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<int64_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<int64_t>());
            } else {
                val = esp_matter_attr_val(nullable<int64_t>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    case ZCL_INT64U_ATTRIBUTE_TYPE:
    case ZCL_FABRIC_ID_ATTRIBUTE_TYPE:
    case ZCL_NODE_ID_ATTRIBUTE_TYPE:
    case ZCL_POSIX_MS_ATTRIBUTE_TYPE:
    case ZCL_EPOCH_US_ATTRIBUTE_TYPE:
    case ZCL_SYSTIME_US_ATTRIBUTE_TYPE:
    case ZCL_SYSTIME_MS_ATTRIBUTE_TYPE:
    case ZCL_EVENT_NO_ATTRIBUTE_TYPE:
    case ZCL_INT56U_ATTRIBUTE_TYPE:
    case ZCL_INT48U_ATTRIBUTE_TYPE:
    case ZCL_INT40U_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint64_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint64_t>());
            } else {
                val = esp_matter_attr_val(nullable<uint64_t>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    case ZCL_ENUM8_ATTRIBUTE_TYPE:
    case ZCL_STATUS_ATTRIBUTE_TYPE:
    case ZCL_PRIORITY_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint8_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint8_t>(), esp_matter_attr_val::uint_sub_type::k_enum);
            } else {
                val = esp_matter_attr_val(nullable<uint8_t>(attribute_value), esp_matter_attr_val::uint_sub_type::k_enum);
            }
        } else {
            val = esp_matter_attr_val(attribute_value, esp_matter_attr_val::uint_sub_type::k_enum);
        }
        break;
    }

    case ZCL_ENUM16_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint16_t>;
        Traits::StorageType attribute_value;
        memcpy((uint16_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint16_t>(), esp_matter_attr_val::uint_sub_type::k_enum);
            } else {
                val = esp_matter_attr_val(nullable<uint16_t>(attribute_value), esp_matter_attr_val::uint_sub_type::k_enum);
            }
        } else {
            val = esp_matter_attr_val(attribute_value, esp_matter_attr_val::uint_sub_type::k_enum);
        }
        break;
    }

    case ZCL_BITMAP8_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint8_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint8_t>(), esp_matter_attr_val::uint_sub_type::k_bitmap);
            } else {
                val = esp_matter_attr_val(nullable<uint8_t>(attribute_value), esp_matter_attr_val::uint_sub_type::k_bitmap);
            }
        } else {
            val = esp_matter_attr_val(attribute_value, esp_matter_attr_val::uint_sub_type::k_bitmap);
        }
        break;
    }

    case ZCL_BITMAP16_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint16_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint16_t>(), esp_matter_attr_val::uint_sub_type::k_bitmap);
            } else {
                val = esp_matter_attr_val(nullable<uint16_t>(attribute_value), esp_matter_attr_val::uint_sub_type::k_bitmap);
            }
        } else {
            val = esp_matter_attr_val(attribute_value, esp_matter_attr_val::uint_sub_type::k_bitmap);
        }
        break;
    }

    case ZCL_BITMAP32_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<uint32_t>;
        Traits::StorageType attribute_value;
        memcpy((uint8_t *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<uint32_t>(), esp_matter_attr_val::uint_sub_type::k_bitmap);
            } else {
                val = esp_matter_attr_val(nullable<uint32_t>(attribute_value), esp_matter_attr_val::uint_sub_type::k_bitmap);
            }
        } else {
            val = esp_matter_attr_val(attribute_value, esp_matter_attr_val::uint_sub_type::k_bitmap);
        }
        break;
    }

    case ZCL_SINGLE_ATTRIBUTE_TYPE: {
        using Traits = chip::app::NumericAttributeTraits<float>;
        Traits::StorageType attribute_value;
        memcpy((float *)&attribute_value, value, sizeof(Traits::StorageType));
        if (is_nullable) {
            if (Traits::IsNullValue(attribute_value)) {
                val = esp_matter_attr_val(nullable<float>());
            } else {
                val = esp_matter_attr_val(nullable<float>(attribute_value));
            }
        } else {
            val = esp_matter_attr_val(attribute_value);
        }
        break;
    }

    default:
        val = esp_matter_attr_val();
        break;
    }
    if (val.type == ESP_MATTER_VAL_TYPE_INVALID) {
        return Status::InvalidDataType;
    }
    return Status::Success;
}

EmberAfDefaultAttributeValue get_default_attr_value_from_val(esp_matter_attr_val_t *val)
{
    switch (val->get_storage_type()) {
    case ESP_MATTER_VAL_TYPE_BOOLEAN:
        return EmberAfDefaultAttributeValue((uint16_t)val->val.b);
    case ESP_MATTER_VAL_TYPE_FLOAT:
        return EmberAfDefaultAttributeValue((uint8_t *)&val->val.f);
    case ESP_MATTER_VAL_TYPE_INT8:
        return EmberAfDefaultAttributeValue((uint16_t)val->val.i8);
    case ESP_MATTER_VAL_TYPE_UINT8:
        return EmberAfDefaultAttributeValue((uint16_t)val->val.u8);
    case ESP_MATTER_VAL_TYPE_INT16:
        return EmberAfDefaultAttributeValue((uint16_t)val->val.i16);
    case ESP_MATTER_VAL_TYPE_UINT16:
        return EmberAfDefaultAttributeValue((uint16_t)val->val.u16);
    case ESP_MATTER_VAL_TYPE_INT32:
        return EmberAfDefaultAttributeValue((uint8_t *)&val->val.i32);
    case ESP_MATTER_VAL_TYPE_UINT32:
        return EmberAfDefaultAttributeValue((uint8_t *)&val->val.u32);
    case ESP_MATTER_VAL_TYPE_INT64:
        return EmberAfDefaultAttributeValue((uint8_t *)&val->val.i64);
    case ESP_MATTER_VAL_TYPE_UINT64:
        return EmberAfDefaultAttributeValue((uint8_t *)&val->val.u64);
    default:
        break;
    }
    return EmberAfDefaultAttributeValue(nullptr);
}
} // namespace

namespace chip {
namespace app {
// TODO: Remove EnabledEndpointsWithServerCluster when door-lock and power-source-configuration server
// is decoupled from ember.
EnabledEndpointsWithServerCluster::EnabledEndpointsWithServerCluster(ClusterId clusterId)
    : mEndpointCount(esp_matter::endpoint::get_count(esp_matter::node::get()))
    , mClusterId(clusterId)
{
    EnsureMatchingEndpoint();
}

EndpointId EnabledEndpointsWithServerCluster::operator*() const
{
    return esp_matter::endpoint::get_id(get_endpoint_at_index(mEndpointIndex));
}

EnabledEndpointsWithServerCluster &EnabledEndpointsWithServerCluster::operator++()
{
    ++mEndpointIndex;
    EnsureMatchingEndpoint();
    return *this;
}

void EnabledEndpointsWithServerCluster::EnsureMatchingEndpoint()
{
    for (; mEndpointIndex < mEndpointCount; ++mEndpointIndex) {
        esp_matter::endpoint_t *ep = get_endpoint_at_index(mEndpointIndex);
        if (!esp_matter::endpoint::is_enabled(ep)) {
            continue;
        }
        if (esp_matter::cluster::get(ep, mClusterId)) {
            break;
        }
    }
}

} // namespace app
} // namespace chip

// Override Ember functions

// TODO: Remove the emberAfGetClusterServerEndpointIndex function when laundry-dryer-controls, keypad-input,
// door-lock, level-control, target-navigator, media-playback, content-launch, audio-output, power-source,
// application-basic, low-power, color-control, channel, wake-on-lan, window-covering, content-control,
// dishwasher-alarm, on-off, media-input, application-launcher, account-login, thermostat, and
// content-app-observer clusters are decoupled from ember.
uint16_t emberAfGetClusterServerEndpointIndex(chip::EndpointId endpoint, chip::ClusterId clusterId,
                                              uint16_t fixedClusterServerEndpointCount)
{
    esp_matter::endpoint_t *ep = esp_matter::endpoint::get(endpoint);
    if (ep) {
        esp_matter::cluster_t *cluster = esp_matter::cluster::get(ep, clusterId);
        if (!cluster) {
            return 0xFFFF;
        }
        ep = esp_matter::endpoint::get_first(esp_matter::node::get());
        uint16_t ret = 0;
        while (ep && esp_matter::endpoint::get_id(ep) != endpoint) {
            if (esp_matter::cluster::get(ep, clusterId)) {
                ret++;
            }
            ep = esp_matter::endpoint::get_next(ep);
        }
        return ret;
    }
    return 0xFFFF;
}

// TODO: Remove the emberAfIsKnownVolatileAttribute function when level-control, mode-select, and on-off
// clusters are decoupled from ember.
bool emberAfIsKnownVolatileAttribute(chip::EndpointId endpoint, chip::ClusterId clusterId,
                                     chip::AttributeId attributeId)
{
    esp_matter::attribute_t *attr = esp_matter::attribute::get(endpoint, clusterId, attributeId);
    if (!attr) {
        return false;
    }
    return !(esp_matter::attribute::get_flags(attr) & esp_matter::ATTRIBUTE_FLAG_NONVOLATILE);
}

// TODO: Remove the emberAfContainsServer function when on-off, mode-select, color-control,
// level-control, and service-area clusters are decoupled from ember.
bool emberAfContainsServer(chip::EndpointId endpoint, chip::ClusterId clusterId)
{
    esp_matter::cluster_t *cluster = esp_matter::cluster::get(endpoint, clusterId);
    if (cluster && (esp_matter::cluster::get_flags(cluster) & esp_matter::CLUSTER_FLAG_SERVER)) {
        return true;
    }
    return false;
}

// TODO: Remove the emberAfContainsAttribute function when level-control, mode-select, on-off, and
// pump-configuration-and-control clusters are decoupled from ember
bool emberAfContainsAttribute(chip::EndpointId endpoint, chip::ClusterId clusterId, chip::AttributeId attributeId)
{
    return esp_matter::attribute::get(endpoint, clusterId, attributeId);
}

// TODO: Remove the emberAfRead/Write functions when all the clusters are decoupled from ember.
chip::Protocols::InteractionModel::Status emberAfReadAttribute(chip::EndpointId endpointId, chip::ClusterId clusterId,
                                                               chip::AttributeId attributeId, uint8_t *dataPtr,
                                                               uint16_t readLength)
{
    esp_matter::endpoint_t *endpoint = esp_matter::endpoint::get(endpointId);
    if (!endpoint) {
        return chip::Protocols::InteractionModel::Status::UnsupportedEndpoint;
    }
    esp_matter::cluster_t *cluster = esp_matter::cluster::get(endpoint, clusterId);
    if (!cluster) {
        return chip::Protocols::InteractionModel::Status::UnsupportedCluster;
    }
    esp_matter::attribute_t *attribute = esp_matter::attribute::get(cluster, attributeId);
    if (!attribute) {
        return chip::Protocols::InteractionModel::Status::UnsupportedAttribute;
    }
    esp_matter_attr_val_t val;
    if (esp_matter::attribute::get_val_internal(attribute, &val) != ESP_OK) {
        return chip::Protocols::InteractionModel::Status::Failure;
    }
    return get_raw_data_buffer_from_attr_val(val, dataPtr, readLength);
}

// This function is used to call the per-cluster pre-attribute changed callback
Status emAfClusterPreAttributeChangedCallback(const chip::app::ConcreteAttributePath  &attributePath, esp_matter::cluster_t *cluster, EmberAfAttributeType attributeType,
                                              uint16_t size, uint8_t * value)
{
    Status status = Status::Success;
    esp_matter::cluster::function_pre_attribute_change_t f =
        (esp_matter::cluster::function_pre_attribute_change_t)esp_matter::cluster::get_function(
            cluster, esp_matter::CLUSTER_FLAG_PRE_ATTRIBUTE_CHANGED_FUNCTION);

    if (f != nullptr) {
        status = f(attributePath, attributeType, size, value);
    }
    return status;
}

Status emberAfWriteAttribute(chip::EndpointId endpointId, chip::ClusterId clusterId, chip::AttributeId attributeId,
                             uint8_t *value, EmberAfAttributeType dataType)
{
    return emberAfWriteAttribute(chip::app::ConcreteAttributePath(endpointId, clusterId, attributeId),
                                 EmberAfWriteDataInput(value, dataType));
}

Status emberAfWriteAttribute(const chip::app::ConcreteAttributePath &path, const EmberAfWriteDataInput &input)
{
    esp_matter::endpoint_t *endpoint = esp_matter::endpoint::get(path.mEndpointId);
    if (!endpoint) {
        return chip::Protocols::InteractionModel::Status::UnsupportedEndpoint;
    }
    esp_matter::cluster_t *cluster = esp_matter::cluster::get(endpoint, path.mClusterId);
    if (!cluster) {
        return chip::Protocols::InteractionModel::Status::UnsupportedCluster;
    }
    esp_matter::attribute_t *attribute = esp_matter::attribute::get(cluster, path.mAttributeId);
    if (!attribute) {
        return chip::Protocols::InteractionModel::Status::UnsupportedAttribute;
    }
    if (esp_matter::attribute::get_flags(attribute) & esp_matter::ATTRIBUTE_FLAG_MANAGED_INTERNALLY) {
        return chip::Protocols::InteractionModel::Status::Failure;
    }

    const chip::app::ConcreteAttributePath attributePath(path.mEndpointId, path.mClusterId, path.mAttributeId);
    const EmberAfAttributeMetadata *metadata = emberAfLocateAttributeMetadata(path.mEndpointId, path.mClusterId, path.mAttributeId);
    if (!metadata) {
        return chip::Protocols::InteractionModel::Status::UnsupportedAttribute;
    }
    // Pre write attribute callback for all attribute changes, regardless of cluster.
    Status status = emAfClusterPreAttributeChangedCallback(attributePath, cluster, input.dataType, emberAfAttributeSize(metadata), input.dataPtr);

    // Ignore the following write operation and return success
    if (status == Status::WriteIgnored) {
        return Status::Success;
    }

    if (status != Status::Success) {
        return status;
    }

    esp_matter_attr_val_t val;
    status = get_attr_val_from_raw_data_buffer(input.dataPtr, input.dataType, val,
                                               esp_matter::attribute::get_flags(attribute) &
                                               esp_matter::ATTRIBUTE_FLAG_NULLABLE);
    if (status != Status::Success) {
        return status;
    }

    esp_err_t err = esp_matter::attribute::set_val_internal(attribute, &val);
    if (err != ESP_OK && err != ESP_ERR_NOT_FINISHED) {
        status = Status::Failure;
    }
    if (status == Status::Success) {
        if (input.markDirty == chip::app::MarkAttributeDirty::kYes ||
                ((err == ESP_OK) && (input.markDirty != chip::app::MarkAttributeDirty::kNo))) {
            MatterReportingAttributeChangeCallback(path.mEndpointId, path.mClusterId, path.mAttributeId);
        }
    }

    return status;
}

// TODO: Remove this function when the thermostat and pump-configuration-and-control clusters are decoupled from
// ember APIs (it is also used internally by emberAfWriteAttribute above).
// Since the attribute Metadata should always be accessed in Matter context, we return a pointer of static value.
// But it might be dangerous when the user use this API out of Matter context.
const EmberAfAttributeMetadata *emberAfLocateAttributeMetadata(chip::EndpointId endpointId, chip::ClusterId clusterId,
                                                               chip::AttributeId attributeId)
{
    static esp_matter_attr_bounds_t sBounds;
    static EmberAfAttributeMinMaxValue sMinMaxValue{EmberAfDefaultAttributeValue(nullptr),
                                                    EmberAfDefaultAttributeValue(nullptr),
                                                    EmberAfDefaultAttributeValue(nullptr)};
    static EmberAfAttributeMetadata s_metadata{EmberAfDefaultOrMinMaxAttributeValue((uint32_t)0), 0, 0, 0, 0};

    esp_matter::attribute_t *attribute = esp_matter::attribute::get(endpointId, clusterId, attributeId);
    VerifyOrReturnValue(attribute, nullptr);

    const uint16_t flags = esp_matter::attribute::get_flags(attribute);
    const esp_matter_val_type_t val_type = esp_matter::attribute::get_val_type(attribute);

    s_metadata.attributeId = attributeId;
    s_metadata.attributeType = get_ember_attr_type_from_val_type(val_type);
    // Copy only first 7 shared flags (0x01..0x40) from esp_matter flags to Matter mask
    s_metadata.mask = static_cast<EmberAfAttributeMask>(flags & 0x7F);
    s_metadata.defaultValue = EmberAfDefaultOrMinMaxAttributeValue((uint32_t)0);

    if (flags & esp_matter::ATTRIBUTE_FLAG_MANAGED_INTERNALLY) {
        // Mirror ZAP metadata for external/AAI attributes: no esp_matter RAM value or bounds
        s_metadata.mask &= static_cast<EmberAfAttributeMask>(~MATTER_ATTRIBUTE_FLAG_MIN_MAX);
        s_metadata.mask |= MATTER_ATTRIBUTE_FLAG_EXTERNAL_STORAGE;
#ifdef MATTER_ATTRIBUTE_FLAG_NO_DEFAULT_VALUE
        s_metadata.mask |= MATTER_ATTRIBUTE_FLAG_NO_DEFAULT_VALUE;
#endif
        esp_matter_attr_val_t dummy_val = esp_matter_invalid(nullptr);
        dummy_val.type = val_type;
        // Scalar sizes depend only on val_type; strings/arrays lack stored length here -> 0 (same as ZAP for arrays)
        s_metadata.size = (val_type == ESP_MATTER_VAL_TYPE_CHAR_STRING ||
                           val_type == ESP_MATTER_VAL_TYPE_OCTET_STRING ||
                           val_type == ESP_MATTER_VAL_TYPE_LONG_CHAR_STRING ||
                           val_type == ESP_MATTER_VAL_TYPE_LONG_OCTET_STRING)
                          ? 0
                          : get_ember_attr_size_from_val(dummy_val);
        return &s_metadata;
    }

    esp_matter_attr_val_t val = esp_matter_invalid(nullptr);
    VerifyOrReturnValue(esp_matter::attribute::get_val_internal(attribute, &val) == ESP_OK, nullptr);

    s_metadata.size = get_ember_attr_size_from_val(val);
    if (s_metadata.HasMinMax() && esp_matter::attribute::get_bounds(attribute, &sBounds) == ESP_OK) {
        sMinMaxValue.defaultValue = get_default_attr_value_from_val(&val);
        sMinMaxValue.minValue = get_default_attr_value_from_val(&sBounds.min);
        sMinMaxValue.maxValue = get_default_attr_value_from_val(&sBounds.max);
        s_metadata.defaultValue.ptrToMinMaxValue = &sMinMaxValue;
    }
    return &s_metadata;
}

// te2 (upstream PR 73797) added Attributes::<X>::GetDefault() accessors that resolve an attribute's
// default value through this endpoint-level hook instead of the ZAP flash tables. esp_matter has no
// ember flash config, so back it with our own attribute store: at cluster init time (the only caller)
// the stored value is the creation-time default. Scalars are copied into outDefault's owned storage;
// strings are serialized into a static Pascal-prefixed buffer that rawData points at (same
// single-threaded-Matter-context static-pointer pattern as emberAfLocateAttributeMetadata above).
// TODO: Remove once code-driven clusters obtain their defaults without the ember accessor path.
namespace chip {
namespace app {
Status emberAfGetAttributeDefaultValue(chip::EndpointId endpoint, chip::ClusterId clusterId,
                                       chip::AttributeId attributeId, AttributeDefaultValue &outDefault)
{
    esp_matter::attribute_t *attribute = esp_matter::attribute::get(endpoint, clusterId, attributeId);
    VerifyOrReturnError(attribute != nullptr, Status::UnsupportedAttribute);

    esp_matter_attr_val_t val;
    VerifyOrReturnError(esp_matter::attribute::get_val_internal(attribute, &val) == ESP_OK, Status::Failure);

    const EmberAfAttributeType type = get_ember_attr_type_from_val_type(val.type);
    const uint16_t size = get_ember_attr_size_from_val(val);

    // Covers every ember scalar plus short (<=255 byte) strings; long strings are not used as
    // init-time defaults on this path. ponytail: bump if a long-string default ever needs it.
    static uint8_t sBuffer[UINT8_MAX + 1];
    VerifyOrReturnError(size <= sizeof(sBuffer), Status::ResourceExhausted);

    Status status = get_raw_data_buffer_from_attr_val(val, sBuffer, sizeof(sBuffer));
    VerifyOrReturnError(status == Status::Success, status);

    if (emberAfIsStringAttributeType(type) || emberAfIsLongStringAttributeType(type)) {
        // Strings are zero-copy views; SetOwnedValue rejects them, so point rawData at the buffer.
        outDefault.rawData = chip::ByteSpan(sBuffer, size);
        outDefault.type = type;
        return Status::Success;
    }

    VerifyOrReturnError(outDefault.SetOwnedValue(chip::ByteSpan(sBuffer, size), type), Status::ResourceExhausted);
    return Status::Success;
}
} // namespace app
} // namespace chip

// Thermostat migrated to a code-driven cluster upstream, so CHIP no longer emits its ember
// init / pre-attribute-changed callbacks. The legacy data model still wires them into the
// thermostat cluster function list, so provide no-op stubs. Generic attribute bounds are still
// enforced through esp_matter's own store (see emberAfLocateAttributeMetadata above).
// TODO: Remove these once the thermostat cluster is decoupled from ember APIs.
void emberAfThermostatClusterServerInitCallback(chip::EndpointId) {}

// Mode select migrated to a code-driven cluster upstream; its ember init now lives only in
// mode-select-server/CodegenIntegration.cpp, which esp_matter excludes from the build. The
// generated data model still wires it into the mode_select function list, so stub it here.
// TODO: Remove once the generated data model stops referencing the ember init callback.
void emberAfModeSelectClusterServerInitCallback(chip::EndpointId) {}

Status MatterThermostatClusterServerPreAttributeChangedCallback(const chip::app::ConcreteAttributePath &,
                                                                EmberAfAttributeType, uint16_t, uint8_t *)
{
    return Status::Success;
}
