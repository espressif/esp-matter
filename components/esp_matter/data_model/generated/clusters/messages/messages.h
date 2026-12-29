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
namespace messages {

namespace feature {
namespace received_confirmation {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* received_confirmation */

namespace confirmation_response {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* confirmation_response */

namespace confirmation_reply {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* confirmation_reply */

namespace protected_messages {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* protected_messages */

namespace spoken_messages {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* spoken_messages */

namespace audio_messages {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* audio_messages */

namespace multi_modal_messages {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* multi_modal_messages */

} /* feature */

namespace attribute {
attribute_t *create_messages(cluster_t *cluster, uint8_t * value, uint16_t length, uint16_t count);
attribute_t *create_active_message_i_ds(cluster_t *cluster, uint8_t * value, uint16_t length, uint16_t count);
attribute_t *create_supported_language_codes(cluster_t *cluster, uint8_t * value, uint16_t length, uint16_t count);
attribute_t *create_supported_mime_types(cluster_t *cluster, uint8_t * value, uint16_t length, uint16_t count);
} /* attribute */

namespace command {
command_t *create_present_messages_request(cluster_t *cluster);
command_t *create_cancel_messages_request(cluster_t *cluster);
} /* command */

namespace event {
event_t *create_message_queued(cluster_t *cluster);
event_t *create_message_presented(cluster_t *cluster);
event_t *create_message_complete(cluster_t *cluster);
event_t *create_message_not_presented(cluster_t *cluster);
} /* event */

typedef struct config {
    void *delegate;
    config() : delegate(nullptr) {}
} config_t;

cluster_t *create(endpoint_t *endpoint, config_t *config, uint8_t flags);

} /* messages */
} /* cluster */
} /* esp_matter */
