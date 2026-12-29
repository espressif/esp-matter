// Copyright 2026 Espressif Systems (Shanghai) PTE LTD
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

#include "integration.h"

#include <app/ClusterCallbacks.h>
#include <lib/support/attribute-storage-null-handling.h>
#include <app/clusters/humidistat-server/HumidistatCluster.h>
#include <clusters/Humidistat/AttributeIds.h>
#include <clusters/Humidistat/ClusterId.h>
#include <clusters/Humidistat/Enums.h>
#include <data_model/esp_matter_attribute_helpers.h>
#include <data_model/esp_matter_data_model.h>
#include <data_model_provider/esp_matter_data_model_provider.h>
#include <esp_matter_data_model_priv.h>
#include <lib/support/CodeUtils.h>
#include <lib/support/logging/CHIPLogging.h>
#include <unordered_map>

using namespace chip;
using namespace chip::app;
using namespace chip::app::Clusters;
using namespace chip::app::Clusters::Humidistat;
using namespace esp_matter;

namespace {

std::unordered_map<EndpointId, LazyRegisteredServerCluster<HumidistatCluster>> gServers;
std::unordered_map<EndpointId, HumidistatDelegate *> gDelegates;

template <typename T>
T ReadOrDefault(EndpointId endpointId, AttributeId attributeId, T defaultValue)
{
    T value = defaultValue;
    return read_attribute_raw_value(endpointId, Humidistat::Id, attributeId, value) ? value : defaultValue;
}

// Same rules as HumidistatCluster's constructor, which aborts on an invalid configuration. Checking them here turns
// a misconfigured cluster into an error log instead of a crash at endpoint enable.
bool IsFeatureConfigurationValid(BitFlags<Feature> features)
{
    VerifyOrReturnValue(features.HasAny(Feature::kHumidifier, Feature::kDehumidifier), false);
    VerifyOrReturnValue(!features.Has(Feature::kAuto) ||
                        (features.Has(Feature::kHumidifier) && features.Has(Feature::kDehumidifier) &&
                         features.Has(Feature::kSensor)), false);
    VerifyOrReturnValue(!features.Has(Feature::kOptimal) || features.Has(Feature::kSensor), false);
    VerifyOrReturnValue(!features.HasAny(Feature::kWarmMist, Feature::kColdMist) || features.Has(Feature::kHumidifier),
                        false);
    return true;
}

// Setpoint constraints from the Humidistat cluster spec.
constexpr Percent kMinSetpointMax = 99;
constexpr Percent kMaxSetpointMax = 100;
constexpr Percent kStepMin        = 1;

bool IsSetpointConfigurationValid(const HumidistatCluster::StartupConfiguration &config)
{
    VerifyOrReturnValue(config.minSetpoint <= kMinSetpointMax, false);
    VerifyOrReturnValue(config.maxSetpoint > config.minSetpoint && config.maxSetpoint <= kMaxSetpointMax, false);
    VerifyOrReturnValue(config.step >= kStepMin && config.step <= static_cast<Percent>(config.maxSetpoint - config.minSetpoint),
                        false);
    VerifyOrReturnValue((config.maxSetpoint - config.minSetpoint) % config.step == 0, false);
    return true;
}

bool IsMistTypeSupportable(BitFlags<Feature> features, BitMask<MistTypeBitmap> mistType)
{
    VerifyOrReturnValue(mistType.HasOnly(MistTypeBitmap::kMistCold, MistTypeBitmap::kMistWarm), false);
    VerifyOrReturnValue(!mistType.Has(MistTypeBitmap::kMistWarm) || features.Has(Feature::kWarmMist), false);
    VerifyOrReturnValue(!mistType.Has(MistTypeBitmap::kMistCold) || features.Has(Feature::kColdMist), false);
    return true;
}

} // namespace

namespace chip::app::Clusters::Humidistat {

HumidistatCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    auto it = gServers.find(endpointId);
    if (it == gServers.end() || !it->second.IsConstructed()) {
        return nullptr;
    }
    return &it->second.Cluster();
}

void SetDefaultDelegate(EndpointId endpointId, HumidistatDelegate * delegate)
{
    gDelegates[endpointId] = delegate;
    if (HumidistatCluster * cluster = FindClusterOnEndpoint(endpointId)) {
        cluster->SetDelegate(delegate);
    }
}

} // namespace chip::app::Clusters::Humidistat

void ESPMatterHumidistatClusterServerInitCallback(EndpointId endpointId)
{
    cluster_t *cluster = cluster::get(endpointId, Humidistat::Id);
    VerifyOrReturn(cluster != nullptr,
                   ChipLogError(AppServer, "Humidistat: cluster missing in esp-matter data model for endpoint %u", endpointId));

    if (!gServers[endpointId].IsConstructed()) {
        const BitFlags<Feature> features(read_feature_map_u32(endpointId, Humidistat::Id));
        VerifyOrReturn(IsFeatureConfigurationValid(features),
                       ChipLogError(AppServer, "Humidistat: invalid feature map 0x%" PRIx32 " on endpoint %u",
                                    features.Raw(), endpointId));

        HumidistatCluster::OptionalAttributeSet optionalAttributes(0);
        if (is_attribute_enabled(cluster, Attributes::Sleep::Id)) {
            optionalAttributes.Set<Attributes::Sleep::Id>();
        }
        if (features.Has(Feature::kSensor) && is_attribute_enabled(cluster, Attributes::TargetSetpoint::Id)) {
            optionalAttributes.Set<Attributes::TargetSetpoint::Id>();
        }

        // Start from the values the application set in the cluster config. Attributes a feature does not create keep
        // the cluster's own defaults.
        HumidistatCluster::StartupConfiguration config;
        config.mode = static_cast<HumidistatModeEnum>(
                          ReadOrDefault<uint8_t>(endpointId, Attributes::HumidistatMode::Id, to_underlying(config.mode)));
        config.systemState = static_cast<HumidistatSystemStateEnum>(
                                 ReadOrDefault<uint8_t>(endpointId, Attributes::HumidistatSystemState::Id, to_underlying(config.systemState)));
        if (features.Has(Feature::kSensor)) {
            config.userSetpoint   = ReadOrDefault<uint8_t>(endpointId, Attributes::UserSetpoint::Id, config.userSetpoint);
            config.minSetpoint    = ReadOrDefault<uint8_t>(endpointId, Attributes::MinSetpoint::Id, config.minSetpoint);
            config.maxSetpoint    = ReadOrDefault<uint8_t>(endpointId, Attributes::MaxSetpoint::Id, config.maxSetpoint);
            config.step           = ReadOrDefault<uint8_t>(endpointId, Attributes::Step::Id, config.step);
            config.targetSetpoint = ReadOrDefault<uint8_t>(endpointId, Attributes::TargetSetpoint::Id, config.targetSetpoint);
        }
        if (features.Has(Feature::kHumidifier)) {
            esp_matter_attr_val_t val;
            if (get_stored_attr_val(cluster, Attributes::MistType::Id, val) == ESP_OK &&
                    (val.type == ESP_MATTER_VAL_TYPE_NULLABLE_BITMAP8 || val.type == ESP_MATTER_VAL_TYPE_BITMAP8) &&
                    !NumericAttributeTraits<uint8_t>::IsNullValue(val.val.u8)) {
                config.mistType = BitMask<MistTypeBitmap>(val.val.u8);
            }
        }
        if (features.Has(Feature::kContinuous)) {
            config.continuous = ReadOrDefault<bool>(endpointId, Attributes::Continuous::Id, config.continuous);
        }
        if (features.Has(Feature::kOptimal)) {
            config.optimal = ReadOrDefault<bool>(endpointId, Attributes::Optimal::Id, config.optimal);
        }
        if (optionalAttributes.IsSet(Attributes::Sleep::Id)) {
            config.sleep = ReadOrDefault<bool>(endpointId, Attributes::Sleep::Id, config.sleep);
        }
        VerifyOrReturn(IsSetpointConfigurationValid(config),
                       ChipLogError(AppServer,
                                    "Humidistat: invalid setpoints on endpoint %u (min %u, max %u, step %u); "
                                    "set the sensor feature config before enabling the endpoint",
                                    endpointId, config.minSetpoint, config.maxSetpoint, config.step));
        VerifyOrReturn(IsMistTypeSupportable(features, config.mistType),
                       ChipLogError(AppServer, "Humidistat: MistType 0x%02x not supported by feature map 0x%" PRIx32
                                    " on endpoint %u", config.mistType.Raw(), features.Raw(), endpointId));

        gServers[endpointId].Create(endpointId, features, optionalAttributes, config);
        HumidistatCluster &server = gServers[endpointId].Cluster();

        if (features.Has(Feature::kCondPump)) {
            // Not part of StartupConfiguration; the setters are safe before Startup().
            (void) server.SetCondPumpEnabled(ReadOrDefault<bool>(endpointId, Attributes::CondPumpEnabled::Id, false));
            (void) server.SetCondRunCount(ReadOrDefault<uint16_t>(endpointId, Attributes::CondRunCount::Id, 0));
        }
        auto it = gDelegates.find(endpointId);
        if (it != gDelegates.end()) {
            server.SetDelegate(it->second);
        }
    }

    CHIP_ERROR err =
        esp_matter::data_model::provider::get_instance().registry().Register(gServers[endpointId].Registration());
    if (err != CHIP_NO_ERROR) {
        ChipLogError(AppServer, "Humidistat register failed ep %u: %" CHIP_ERROR_FORMAT, endpointId, err.Format());
    }
}

void ESPMatterHumidistatClusterServerShutdownCallback(EndpointId endpointId, ClusterShutdownType shutdownType)
{
    auto it = gServers.find(endpointId);
    VerifyOrReturn(it != gServers.end());
    VerifyOrReturn(it->second.IsConstructed());
    CHIP_ERROR err = esp_matter::data_model::provider::get_instance().registry().Unregister(&it->second.Cluster(),
                                                                                            shutdownType);
    if (err != CHIP_NO_ERROR) {
        ChipLogError(AppServer, "Humidistat unregister failed ep %u: %" CHIP_ERROR_FORMAT, endpointId, err.Format());
    }
    if (shutdownType == ClusterShutdownType::kPermanentRemove) {
        it->second.Destroy();
        gServers.erase(it);
        gDelegates.erase(endpointId);
    }
}

// Stub callback for ZAP generated code
void MatterHumidistatPluginServerInitCallback() {}
