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

/* THIS IS A GENERATED FILE, DO NOT EDIT */

#pragma once
#include <esp_matter_data_model.h>

namespace esp_matter {
namespace cluster {
namespace energy_preference {

inline constexpr uint32_t Id = 0x009B;

namespace feature {
namespace EnergyBalance {
inline constexpr uint32_t Id = 0x1;
} /* EnergyBalance */
namespace LowPowerModeSensitivity {
inline constexpr uint32_t Id = 0x2;
} /* LowPowerModeSensitivity */
} /* feature */

namespace attribute {
namespace EnergyBalances {
inline constexpr uint32_t Id = 0x0000;
} /* EnergyBalances */
namespace CurrentEnergyBalance {
inline constexpr uint32_t Id = 0x0001;
inline constexpr uint8_t Min = 0;
inline constexpr uint8_t Max = 9;
} /* CurrentEnergyBalance */
namespace EnergyPriorities {
inline constexpr uint32_t Id = 0x0002;
} /* EnergyPriorities */
namespace LowPowerModeSensitivities {
inline constexpr uint32_t Id = 0x0003;
} /* LowPowerModeSensitivities */
namespace CurrentLowPowerModeSensitivity {
inline constexpr uint32_t Id = 0x0004;
inline constexpr uint8_t Min = 0;
inline constexpr uint8_t Max = 9;
} /* CurrentLowPowerModeSensitivity */
} /* attribute */

} /* energy_preference */
} /* cluster */
} /* esp_matter */
