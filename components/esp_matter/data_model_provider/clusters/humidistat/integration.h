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

#include <app/clusters/humidistat-server/HumidistatCluster.h>
#include <lib/core/DataModelTypes.h>

namespace chip::app::Clusters::Humidistat {

/// Returns the cluster instance registered on the given endpoint, or nullptr if not found.
/// Use it to update state the application owns (SetSystemState(), SetUserSetpoint(), ...).
HumidistatCluster * FindClusterOnEndpoint(EndpointId endpointId);

/// Sets the delegate notified of mode and setpoint changes requested by controllers.
/// Can be called before or after the endpoint is enabled.
void SetDefaultDelegate(EndpointId endpointId, HumidistatDelegate * delegate);

} // namespace chip::app::Clusters::Humidistat
