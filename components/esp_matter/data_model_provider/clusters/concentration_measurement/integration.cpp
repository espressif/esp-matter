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

#include <app/server-cluster/ServerClusterInterfaceRegistry.h>
#include <data_model/esp_matter_attribute_helpers.h>
#include <data_model_provider/esp_matter_data_model_provider.h>
#include <esp_matter_data_model.h>
#include <esp_matter_data_model_priv.h>
#include <lib/support/CodeUtils.h>
#include <lib/support/logging/CHIPLogging.h>
#include <unordered_map>

#include <clusters/CarbonDioxideConcentrationMeasurement/ClusterId.h>
#include <clusters/CarbonMonoxideConcentrationMeasurement/ClusterId.h>
#include <clusters/FormaldehydeConcentrationMeasurement/ClusterId.h>
#include <clusters/NitrogenDioxideConcentrationMeasurement/ClusterId.h>
#include <clusters/OzoneConcentrationMeasurement/ClusterId.h>
#include <clusters/Pm10ConcentrationMeasurement/ClusterId.h>
#include <clusters/Pm1ConcentrationMeasurement/ClusterId.h>
#include <clusters/Pm25ConcentrationMeasurement/ClusterId.h>
#include <clusters/RadonConcentrationMeasurement/ClusterId.h>
#include <clusters/SmokeConcentrationMeasurement/ClusterId.h>
#include <clusters/TotalVolatileOrganicCompoundsConcentrationMeasurement/ClusterId.h>

using namespace chip;
using namespace chip::app;
using namespace chip::app::Clusters;
using namespace chip::app::Clusters::ConcentrationMeasurement;
using namespace esp_matter;

namespace {

// All concentration-measurement variants (CO, CO2, NO2, Ozone, PM1/2.5/10, formaldehyde, radon, TVOC,
// smoke) share one ConcentrationMeasurementCluster, configured per endpoint+clusterId from the
// esp-matter attribute store. Keyed by (endpointId << 32) | clusterId since one endpoint can host
// several concentration clusters.
std::unordered_map<uint64_t, LazyRegisteredServerCluster<ConcentrationMeasurementCluster>> gServers;

uint64_t Index(EndpointId endpointId, ClusterId clusterId)
{
    return (static_cast<uint64_t>(endpointId) << 32) | clusterId;
}

esp_err_t GetClusterConfig(EndpointId endpointId, ClusterId clusterId, ConcentrationMeasurementCluster::Config &config)
{
    esp_matter::cluster_t *cluster = esp_matter::cluster::get(endpointId, clusterId);
    VerifyOrReturnError(cluster != nullptr, ESP_FAIL);

    config.clusterId = clusterId;
    config.features  = BitFlags<Feature>(cluster::get_feature_map_value(cluster));

    // MeasurementMedium and MeasurementUnit are fixed attributes. Seed the Config from the
    // esp-matter data model so an application that configures them is honoured; both fall back to
    // their defaults when the attribute is absent. The measured value, min/max range and
    // uncertainty stay managed by the cluster; applications push readings through
    // FindClusterOnEndpoint()->Set*().
    config.medium = MeasurementMediumEnum::kAir;
    esp_matter_attr_val_t val;
    if (get_stored_attr_val(cluster, Attributes::MeasurementMedium::Id, val) == ESP_OK &&
            val.type == ESP_MATTER_VAL_TYPE_ENUM8) {
        config.medium = static_cast<MeasurementMediumEnum>(val.val.u8);
    }
    config.unit = MeasurementUnitEnum::kUnknownEnumValue;
    if (get_stored_attr_val(cluster, Attributes::MeasurementUnit::Id, val) == ESP_OK &&
            val.type == ESP_MATTER_VAL_TYPE_ENUM8) {
        config.unit = static_cast<MeasurementUnitEnum>(val.val.u8);
    }
    return ESP_OK;
}

ConcentrationMeasurementCluster * FindRegisteredCluster(EndpointId endpointId, ClusterId clusterId)
{
    auto it = gServers.find(Index(endpointId, clusterId));
    if (it == gServers.end() || !it->second.IsConstructed()) {
        return nullptr;
    }
    return &it->second.Cluster();
}

} // namespace

void ESPMatterConcentrationMeasurementClusterInitCallback(EndpointId endpointId, ClusterId clusterId)
{
    uint64_t index = Index(endpointId, clusterId);
    if (!gServers[index].IsConstructed()) {
        ConcentrationMeasurementCluster::Config config;
        VerifyOrReturn(GetClusterConfig(endpointId, clusterId, config) == ESP_OK,
                       ChipLogError(AppServer,
                                    "ConcentrationMeasurement: cluster missing in esp-matter data model ep %u id 0x%08" PRIX32,
                                    endpointId, clusterId));
        gServers[index].Create(endpointId, config);
    }

    CHIP_ERROR err = esp_matter::data_model::provider::get_instance().registry().Register(gServers[index].Registration());
    if (err != CHIP_NO_ERROR) {
        ChipLogError(AppServer, "ConcentrationMeasurement register failed ep %u id 0x%08" PRIX32 ": %" CHIP_ERROR_FORMAT,
                     endpointId, clusterId, err.Format());
    }
}

void ESPMatterConcentrationMeasurementClusterShutdownCallback(EndpointId endpointId, ClusterId clusterId,
                                                              ClusterShutdownType shutdownType)
{
    auto it = gServers.find(Index(endpointId, clusterId));
    VerifyOrReturn(it != gServers.end());
    VerifyOrReturn(it->second.IsConstructed());

    CHIP_ERROR err =
        esp_matter::data_model::provider::get_instance().registry().Unregister(&it->second.Cluster(), shutdownType);
    if (err != CHIP_NO_ERROR) {
        ChipLogError(AppServer, "ConcentrationMeasurement unregister failed ep %u id 0x%08" PRIX32 ": %" CHIP_ERROR_FORMAT,
                     endpointId, clusterId, err.Format());
    }
    if (shutdownType == ClusterShutdownType::kPermanentRemove) {
        it->second.Destroy();
        gServers.erase(it);
    }
}

// The generated per-variant clusters call these by name (set_init_and_shutdown_callbacks). Each one
// forwards to the shared implementation with its own cluster id.
#define ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(Variant)                                                              \
    void ESPMatter##Variant##ClusterServerInitCallback(EndpointId endpointId)                                           \
    {                                                                                                                   \
        ESPMatterConcentrationMeasurementClusterInitCallback(endpointId, Variant::Id);                                 \
    }                                                                                                                   \
    void ESPMatter##Variant##ClusterServerShutdownCallback(EndpointId endpointId, ClusterShutdownType shutdownType)    \
    {                                                                                                                   \
        ESPMatterConcentrationMeasurementClusterShutdownCallback(endpointId, Variant::Id, shutdownType);              \
    }

ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(CarbonMonoxideConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(CarbonDioxideConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(NitrogenDioxideConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(OzoneConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(Pm25ConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(FormaldehydeConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(Pm1ConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(Pm10ConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(TotalVolatileOrganicCompoundsConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(RadonConcentrationMeasurement)
ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS(SmokeConcentrationMeasurement)

#undef ESP_MATTER_CONCENTRATION_CLUSTER_CALLBACKS

// A FindClusterOnEndpoint(endpoint) accessor per concentration-measurement variant, so applications
// select the cluster by type (e.g. SmokeConcentrationMeasurement::FindClusterOnEndpoint(ep)) instead
// of passing a cluster id. Each forwards to the shared registry lookup with its own cluster id.
namespace chip::app::Clusters {

namespace CarbonMonoxideConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace CarbonMonoxideConcentrationMeasurement

namespace CarbonDioxideConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace CarbonDioxideConcentrationMeasurement

namespace NitrogenDioxideConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace NitrogenDioxideConcentrationMeasurement

namespace OzoneConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace OzoneConcentrationMeasurement

namespace Pm25ConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace Pm25ConcentrationMeasurement

namespace FormaldehydeConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace FormaldehydeConcentrationMeasurement

namespace Pm1ConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace Pm1ConcentrationMeasurement

namespace Pm10ConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace Pm10ConcentrationMeasurement

namespace TotalVolatileOrganicCompoundsConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace TotalVolatileOrganicCompoundsConcentrationMeasurement

namespace RadonConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace RadonConcentrationMeasurement

namespace SmokeConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId)
{
    return FindRegisteredCluster(endpointId, Id);
}
} // namespace SmokeConcentrationMeasurement

} // namespace chip::app::Clusters
