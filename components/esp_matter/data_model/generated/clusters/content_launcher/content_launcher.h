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
namespace content_launcher {

namespace feature {
namespace content_search {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* content_search */

namespace url_playback {
typedef struct config {
    uint8_t supported_streaming_protocols;
    config() : supported_streaming_protocols(0) {}
} config_t;
uint32_t get_id();
esp_err_t add(cluster_t *cluster, config_t *config);
} /* url_playback */

namespace advanced_seek {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* advanced_seek */

namespace text_tracks {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* text_tracks */

namespace audio_tracks {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* audio_tracks */

namespace content_replication {
typedef struct config {
    bool movable;
    config() : movable(false) {}
} config_t;
uint32_t get_id();
esp_err_t add(cluster_t *cluster, config_t *config);
} /* content_replication */

namespace content_queueing {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* content_queueing */

namespace presets {
uint32_t get_id();
esp_err_t add(cluster_t *cluster);
} /* presets */

} /* feature */

namespace attribute {
attribute_t *create_accept_header(cluster_t *cluster, uint8_t * value, uint16_t length, uint16_t count);
attribute_t *create_supported_streaming_protocols(cluster_t *cluster, uint8_t value);
attribute_t *create_movable(cluster_t *cluster, bool value);
attribute_t *create_presets(cluster_t *cluster, uint8_t * value, uint16_t length, uint16_t count);
} /* attribute */

namespace command {
command_t *create_launch_content(cluster_t *cluster);
command_t *create_launch_url(cluster_t *cluster);
command_t *create_launcher_response(cluster_t *cluster);
command_t *create_content_replication_request(cluster_t *cluster);
command_t *create_content_replication_response(cluster_t *cluster);
command_t *create_play_preset(cluster_t *cluster);
} /* command */

namespace event {
event_t *create_content_replication(cluster_t *cluster);
} /* event */

typedef struct config {
    config() {}
} config_t;

cluster_t *create(endpoint_t *endpoint, config_t *config, uint8_t flags);

} /* content_launcher */
} /* cluster */
} /* esp_matter */
