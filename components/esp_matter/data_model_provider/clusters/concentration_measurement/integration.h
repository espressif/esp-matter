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

#pragma once

#include <app/clusters/concentration-measurement-server/ConcentrationMeasurementCluster.h>

// A FindClusterOnEndpoint(endpoint) accessor per concentration-measurement variant, so applications
// select the cluster by type instead of passing a cluster id, e.g.
//     auto *c = SmokeConcentrationMeasurement::FindClusterOnEndpoint(endpoint);
//     if (c) { c->SetLevelValue(LevelValueEnum::kHigh); }
// Each returns the registered ConcentrationMeasurementCluster for that variant, or nullptr.
namespace chip::app::Clusters {

namespace CarbonMonoxideConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace CarbonMonoxideConcentrationMeasurement

namespace CarbonDioxideConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace CarbonDioxideConcentrationMeasurement

namespace NitrogenDioxideConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace NitrogenDioxideConcentrationMeasurement

namespace OzoneConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace OzoneConcentrationMeasurement

namespace Pm25ConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace Pm25ConcentrationMeasurement

namespace FormaldehydeConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace FormaldehydeConcentrationMeasurement

namespace Pm1ConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace Pm1ConcentrationMeasurement

namespace Pm10ConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace Pm10ConcentrationMeasurement

namespace TotalVolatileOrganicCompoundsConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace TotalVolatileOrganicCompoundsConcentrationMeasurement

namespace RadonConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace RadonConcentrationMeasurement

namespace SmokeConcentrationMeasurement {
ConcentrationMeasurement::ConcentrationMeasurementCluster * FindClusterOnEndpoint(EndpointId endpointId);
} // namespace SmokeConcentrationMeasurement

} // namespace chip::app::Clusters
