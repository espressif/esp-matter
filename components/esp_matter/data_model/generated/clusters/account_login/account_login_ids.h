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
namespace account_login {

inline constexpr uint32_t Id = 0x050E;

namespace feature {
namespace OAuth {
inline constexpr uint32_t Id = 0x1;
} /* OAuth */
} /* feature */

namespace attribute {
namespace OAuthLoggedIn {
inline constexpr uint32_t Id = 0x0000;
} /* OAuthLoggedIn */
} /* attribute */

namespace command {
namespace GetSetupPIN {
inline constexpr uint32_t Id = 0x00;
} /* GetSetupPIN */
namespace GetSetupPINResponse {
inline constexpr uint32_t Id = 0x01;
} /* GetSetupPINResponse */
namespace Login {
inline constexpr uint32_t Id = 0x02;
} /* Login */
namespace Logout {
inline constexpr uint32_t Id = 0x03;
} /* Logout */
namespace GetDeviceAuthURI {
inline constexpr uint32_t Id = 0x04;
} /* GetDeviceAuthURI */
namespace GetDeviceAuthURIResponse {
inline constexpr uint32_t Id = 0x05;
} /* GetDeviceAuthURIResponse */
} /* command */

namespace event {
namespace LoggedOut {
inline constexpr uint32_t Id = 0x00;
} /* LoggedOut */
} /* event */

} /* account_login */
} /* cluster */
} /* esp_matter */
