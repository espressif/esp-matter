/*
   This example code is in the Public Domain (or CC0 licensed, at your option.)

   Unless required by applicable law or agreed to in writing, this
   software is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR
   CONDITIONS OF ANY KIND, either express or implied.
*/

#include <string.h>
#include "esp_check.h"
#include "esp_log.h"
#include "esp_system.h"
#include "esp_matter.h"
#include "esp_console.h"
#include "esp_matter_data_model.h"
#include "app/data-model/List.h"
#include "clusters/SoilMeasurement/Attributes.h"
#include "clusters/shared/Enums.h"
#include "clusters/shared/Structs.h"
#include "linenoise/linenoise.h"
#include "esp_vfs_fat.h"
#if CONFIG_ESP_CONSOLE_UART_DEFAULT
#include "hal/uart_types.h"
#include "driver/uart.h"
#include "driver/uart_vfs.h"
#endif // CONFIG_ESP_CONSOLE_UART_DEFAULT
#if CONFIG_ESP_CONSOLE_USB_SERIAL_JTAG
#include "driver/usb_serial_jtag_vfs.h"
#include "driver/usb_serial_jtag.h"
#endif // CONFIG_ESP_CONSOLE_USB_SERIAL_JTAG
#include <app_priv.h>
#include <helpers.h>
#include <device_types.h>
#include <app/clusters/fan-control-server/fan-control-delegate.h>
#include <app/clusters/fan-control-server/fan-control-server.h>
#include <clusters/soil_measurement/integration.h>
#include "electrical_measurement/electrical_measurement.h"
#include "mock_delegates/mock_chime_delegate.h"
#include "mock_delegates/mock_thermostat_delegate.h"
#include "mock_delegates/mock_door_lock_delegate.h"
#include "mock_delegates/mock_window_covering_delegate.h"
#include "mock_delegates/mock_valve_configuration_and_control_delegate.h"
#include "mock_delegates/mock_water_heater_management_delegate.h"
#include "mock_delegates/mock_microwave_oven_control_delegate.h"
#include "mock_delegates/mock_operational_state_delegate.h"
#include "mock_delegates/mock_energy_evse_delegate.h"
#include "mock_delegates/mock_electrical_power_measurement_delegate.h"
#include "mock_delegates/mock_mode_base_delegate.h"
#include "mock_delegates/mock_fan_control_delegate.h"
#include "mock_delegates/mock_closure_control_delegate.h"
#include "mock_delegates/mock_closure_dimension_delegate.h"
#include "mock_delegates/mock_device_energy_management_delegate.h"
#include "mock_delegates/mock_commodity_price_delegate.h"
#include "mock_delegates/mock_commodity_tariff_delegate.h"
#include "mock_delegates/mock_camera_av_stream_management_delegate.h"
#include "mock_delegates/mock_webrtc_transport_provider_delegate.h"
#include <data_model_provider/clusters/camera_av_stream_management/integration.h>
#include <data_model_provider/clusters/webrtc_transport_provider/integration.h>

// External variables for electrical sensor initialization
bool g_electrical_sensor_created = false;

#ifdef CONFIG_OPENTHREAD_BORDER_ROUTER
#include <platform/KvsPersistentStorageDelegate.h>
#include <platform/OpenThread/GenericThreadBorderRouterDelegate.h>
using chip::app::Clusters::ThreadBorderRouterManagement::GenericOpenThreadBorderRouterDelegate;
#endif // CONFIG_OPENTHREAD_BORDER_ROUTER

using namespace esp_matter;

extern uint16_t app_endpoint_id;

static const char *TAG = "esp_matter_console_helpers";

extern SemaphoreHandle_t semaphoreHandle;

#define PROMPT_STR CONFIG_IDF_TARGET

#define SPEED_MAX_SET 100
#define ROCK_SET 0
#define ROCK_SUPPORT_SET 7
#define AIRFLOW_DIRECTION_SET 0
#define WIND_SET  0
#define WIND_SUPPORT_SET 7

#if CONFIG_STORE_HISTORY

#define MOUNT_PATH "/data"
#define HISTORY_PATH MOUNT_PATH "/history.txt"

static void initialize_filesystem(void)
{
    static wl_handle_t wl_handle;
    const esp_vfs_fat_mount_config_t mount_config = {
        .max_files = 4,
        .format_if_mount_failed = true
    };
    esp_err_t err = esp_vfs_fat_spiflash_mount_rw_wl(MOUNT_PATH, "storage", &mount_config, &wl_handle);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "Failed to mount FATFS (%s)", esp_err_to_name(err));
        return;
    }
}
#endif // CONFIG_STORE_HISTORY

static void initialize_console(void)
{
    /* Drain stdout before reconfiguring it */
    fflush(stdout);
    fsync(fileno(stdout));

    /* Disable buffering on stdin */
    setvbuf(stdin, NULL, _IONBF, 0);
#if CONFIG_ESP_CONSOLE_UART_DEFAULT
    /* Minicom, screen, idf_monitor send CR when ENTER key is pressed */
    uart_vfs_dev_port_set_rx_line_endings(CONFIG_ESP_CONSOLE_UART_NUM, ESP_LINE_ENDINGS_CR);
    /* Move the caret to the beginning of the next line on '\n' */
    uart_vfs_dev_port_set_tx_line_endings(CONFIG_ESP_CONSOLE_UART_NUM, ESP_LINE_ENDINGS_CRLF);

    /* Configure UART. Note that REF_TICK is used so that the baud rate remains
     * correct while APB frequency is changing in light sleep mode.
     */
    const uart_config_t uart_config = {
        .baud_rate = CONFIG_ESP_CONSOLE_UART_BAUDRATE,
        .data_bits = UART_DATA_8_BITS,
        .parity = UART_PARITY_DISABLE,
        .stop_bits = UART_STOP_BITS_1,
#if SOC_UART_SUPPORT_REF_TICK
        .source_clk = UART_SCLK_REF_TICK,
#elif SOC_UART_SUPPORT_XTAL_CLK
        .source_clk = UART_SCLK_XTAL,
#endif
    };
#if (CONFIG_ESP_CONSOLE_UART_NUM == 0)
    uart_port_t uart_port = UART_NUM_0;
#elif (CONFIG_ESP_CONSOLE_UART_NUM == 1)
    uart_port_t uart_port = UART_NUM_1;
#endif
    /* Install UART driver for interrupt-driven reads and writes */
    ESP_ERROR_CHECK(uart_driver_install(uart_port, 256, 0, 0, NULL, 0));
    ESP_ERROR_CHECK(uart_param_config(uart_port, &uart_config));

    /* Tell VFS to use UART driver */
    uart_vfs_dev_use_driver(CONFIG_ESP_CONSOLE_UART_NUM);
#endif // CONFIG_ESP_CONSOLE_UART_DEFAULT

#if CONFIG_ESP_CONSOLE_USB_SERIAL_JTAG
    fcntl(fileno(stdout), F_SETFL, O_NONBLOCK);
    fcntl(fileno(stdin), F_SETFL, O_NONBLOCK);

    usb_serial_jtag_driver_config_t usb_serial_jtag_config = {
        .tx_buffer_size = 256,
        .rx_buffer_size = 256,
    };
    usb_serial_jtag_driver_install(&usb_serial_jtag_config);
    usb_serial_jtag_vfs_set_rx_line_endings(ESP_LINE_ENDINGS_CR);
    usb_serial_jtag_vfs_set_tx_line_endings(ESP_LINE_ENDINGS_CRLF);
    usb_serial_jtag_vfs_use_driver();
#endif // CONFIG_ESP_CONSOLE_USB_SERIAL_JTAG

    /* Initialize the console */
    esp_console_config_t console_config = {
        .max_cmdline_length = 256,
        .max_cmdline_args = 8,
    };
    ESP_ERROR_CHECK(esp_console_init(&console_config));

    /* Configure linenoise line completion library */
    /* Enable multiline editing. If not set, long commands will scroll within
     * single line.
     */
    linenoiseSetMultiLine(1);

    /* Tell linenoise where to get command completions and hints */
    linenoiseSetCompletionCallback(&esp_console_get_completion);
    linenoiseSetHintsCallback((linenoiseHintsCallback*) &esp_console_get_hint);

    /* Set command history size */
    linenoiseHistorySetMaxLen(100);

    /* Set command maximum length */
    linenoiseSetMaxLineLen(console_config.max_cmdline_length);

    /* Don't return empty lines */
    linenoiseAllowEmpty(false);

#if CONFIG_STORE_HISTORY
    /* Load command history from filesystem */
    linenoiseHistoryLoad(HISTORY_PATH);
#endif
}

namespace esp_matter {

namespace data_model {

// A single Thermostat device type that can be instantiated with any feature-flag combination,
// so each heat/cool/auto variant is one `create <name>` away for conformance testing.
static esp_matter::endpoint_t *create_thermostat_with_features(esp_matter::node_t *node, uint32_t feature_flags)
{
    esp_matter::endpoint::thermostat::config_t thermostat_config;
    static chip::app::Clusters::Thermostat::MockThermostatDelegate thermostat_delegate;
    thermostat_config.thermostat.delegate = &thermostat_delegate;
    thermostat_config.thermostat.feature_flags = feature_flags;
    return esp_matter::endpoint::thermostat::create(node, &thermostat_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
}

int create(uint8_t device_type_index)
{
    esp_err_t err = ESP_OK;
    esp_matter::node_t *node = node::get();
    esp_matter::endpoint_t *endpoint = NULL;
    switch (device_type_index) {
    case ESP_MATTER_ON_OFF_LIGHT: {
        esp_matter::endpoint::on_off_light::config_t light_config;
        endpoint = esp_matter::endpoint::on_off_light::create(node, &light_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_DIMMABLE_LIGHT: {
        esp_matter::endpoint::dimmable_light::config_t dimmable_light_config;
        endpoint = esp_matter::endpoint::dimmable_light::create(node, &dimmable_light_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_COLOR_TEMP_LIGHT: {
        esp_matter::endpoint::color_temperature_light::config_t color_temperature_light_config;
        endpoint = esp_matter::endpoint::color_temperature_light::create(node, &color_temperature_light_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_EXTENDED_COLOR_LIGHT: {
        esp_matter::endpoint::extended_color_light::config_t extended_color_light_config;
        endpoint = esp_matter::endpoint::extended_color_light::create(node, &extended_color_light_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_ON_OFF_LIGHT_SWITCH: {
        esp_matter::endpoint::on_off_light_switch::config_t on_off_light_switch_config;
        endpoint = esp_matter::endpoint::on_off_light_switch::create(node, &on_off_light_switch_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_DIMMER_SWITCH: {
        esp_matter::endpoint::dimmer_switch::config_t dimmer_switch_config;
        endpoint = esp_matter::endpoint::dimmer_switch::create(node, &dimmer_switch_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_COLOR_DIMMER_SWITCH: {
        esp_matter::endpoint::color_dimmer_switch::config_t color_dimmer_switch_config;
        endpoint = esp_matter::endpoint::color_dimmer_switch::create(node, &color_dimmer_switch_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_GENERIC_SWITCH: {
        esp_matter::endpoint::generic_switch::config_t generic_switch_config;
        generic_switch_config.switch_cluster.feature_flags = cluster::switch_cluster::feature::latching_switch::get_id();
        endpoint = esp_matter::endpoint::generic_switch::create(node, &generic_switch_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_ON_OFF_PLUG_IN_UNIT: {
        esp_matter::endpoint::on_off_plug_in_unit::config_t on_off_plug_in_unit_config;
        endpoint = esp_matter::endpoint::on_off_plug_in_unit::create(node, &on_off_plug_in_unit_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_DIMMABLE_PLUG_IN_UNIT: {
        esp_matter::endpoint::dimmable_plug_in_unit::config_t dimmable_plug_in_unit_config;
        endpoint = esp_matter::endpoint::dimmable_plug_in_unit::create(node, &dimmable_plug_in_unit_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_FAN: {
        esp_matter::endpoint::fan::config_t fan_config;
#if CONFIG_IDF_TARGET_ESP32 || CONFIG_IDF_TARGET_ESP32S3
        static FanDelegateImpl fan_delegate;
        fan_config.fan_control.delegate = &fan_delegate;
#endif
        endpoint = esp_matter::endpoint::fan::create(node, &fan_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        cluster_t *cluster = cluster::get(endpoint, chip::app::Clusters::FanControl::Id);
        cluster::fan_control::feature::multi_speed::config_t multispeed_config;
        cluster::fan_control::feature::rocking::config_t rock_config;
        cluster::fan_control::feature::airflow_direction::config_t airflow_direction_config;
        cluster::fan_control::feature::wind::config_t wind_config;

        multispeed_config.speed_max = SPEED_MAX_SET;
        cluster::fan_control::feature::multi_speed::add(cluster, &multispeed_config);

        rock_config.rock_setting = ROCK_SET;
        rock_config.rock_support = ROCK_SUPPORT_SET;
        cluster::fan_control::feature::rocking::add(cluster, &rock_config);

        airflow_direction_config.airflow_direction = AIRFLOW_DIRECTION_SET;
        cluster::fan_control::feature::airflow_direction::add(cluster, &airflow_direction_config);

        wind_config.wind_setting = WIND_SET;
        wind_config.wind_support = WIND_SUPPORT_SET;
        cluster::fan_control::feature::wind::add(cluster, &wind_config);

        cluster::fan_control::feature::step::add(cluster);

        app_endpoint_id = endpoint::get_id(endpoint);
        break;
    }
    case ESP_MATTER_THERMOSTAT: {
        // AutoMode requires Heating & Cooling; thermostat::create force-adds them to the feature map.
        endpoint = create_thermostat_with_features(node, cluster::thermostat::feature::auto_mode::get_id());
        break;
    }
    case ESP_MATTER_THERMOSTAT_MODE_HEAT: {
        endpoint = create_thermostat_with_features(node, cluster::thermostat::feature::heating::get_id());
        break;
    }
    case ESP_MATTER_THERMOSTAT_MODE_COOL: {
        endpoint = create_thermostat_with_features(node, cluster::thermostat::feature::cooling::get_id());
        break;
    }
    case ESP_MATTER_THERMOSTAT_MODE_HEAT_COOL: {
        endpoint = create_thermostat_with_features(node, cluster::thermostat::feature::heating::get_id() |
                                                   cluster::thermostat::feature::cooling::get_id());
        break;
    }
    case ESP_MATTER_AGGREGATOR: {
        esp_matter::endpoint::aggregator::config_t aggregator_config;
        endpoint = esp_matter::endpoint::aggregator::create(node, &aggregator_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_BRIDGED_NODE: {
        esp_matter::endpoint::bridged_node::config_t bridged_node_config;
        endpoint = esp_matter::endpoint::bridged_node::create(node, &bridged_node_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_CONTROL_BRIDGE: {
        esp_matter::endpoint::control_bridge::config_t control_bridge_config;
        endpoint = esp_matter::endpoint::control_bridge::create(node, &control_bridge_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_DOOR_LOCK: {
        esp_matter::endpoint::door_lock::config_t door_lock_config;
        static chip::app::Clusters::DoorLock::MockDoorLockDelegate doorLockDelegate;
        door_lock_config.door_lock.delegate = &doorLockDelegate;
        endpoint = esp_matter::endpoint::door_lock::create(node, &door_lock_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_WINDOW_COVERING_DEVICE: {
        esp_matter::endpoint::window_covering::config_t window_covering_config;
        static chip::app::Clusters::WindowCovering::MockWindowCoveringDelegate windowCoveringDelegate;
        window_covering_config.window_covering.delegate = &windowCoveringDelegate;
        window_covering_config.window_covering.feature_flags = cluster::window_covering::feature::lift::get_id();
        endpoint = esp_matter::endpoint::window_covering::create(node, &window_covering_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        cluster_t *cluster = cluster::get(endpoint, chip::app::Clusters::WindowCovering::Id);
        cluster::window_covering::feature::position_aware_lift::config_t position_aware_lift;

        nullable<uint16_t> percentage_100ths = nullable<uint16_t>(0);
        position_aware_lift.target_position_lift_percent_100ths = percentage_100ths;
        position_aware_lift.current_position_lift_percent_100ths = percentage_100ths;

        cluster::window_covering::feature::position_aware_lift::add(cluster, &position_aware_lift);
        break;
    }
    case ESP_MATTER_TEMP_SENSOR: {
        esp_matter::endpoint::temperature_sensor::config_t temperature_sensor_config;
        endpoint = esp_matter::endpoint::temperature_sensor::create(node, &temperature_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_HUMIDITY_SENSOR: {
        esp_matter::endpoint::humidity_sensor::config_t humidity_sensor_config;
        endpoint = esp_matter::endpoint::humidity_sensor::create(node, &humidity_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_OCCUPANCY_SENSOR: {
        esp_matter::endpoint::occupancy_sensor::config_t occupancy_sensor_config;
        occupancy_sensor_config.occupancy_sensing.feature_flags = cluster::occupancy_sensing::feature::other::get_id();
        endpoint = esp_matter::endpoint::occupancy_sensor::create(node, &occupancy_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_CONTACT_SENSOR: {
        esp_matter::endpoint::contact_sensor::config_t contact_sensor_config;
        endpoint = esp_matter::endpoint::contact_sensor::create(node, &contact_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_LIGHT_SENSOR: {
        esp_matter::endpoint::light_sensor::config_t light_sensor_config;
        endpoint = esp_matter::endpoint::light_sensor::create(node, &light_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_PRESSURE_SENSOR: {
        esp_matter::endpoint::pressure_sensor::config_t pressure_sensor_config;
        endpoint = esp_matter::endpoint::pressure_sensor::create(node, &pressure_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_FLOW_SENSOR: {
        esp_matter::endpoint::flow_sensor::config_t flow_sensor_config;
        endpoint = esp_matter::endpoint::flow_sensor::create(node, &flow_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_PUMP: {
        esp_matter::endpoint::pump::config_t pump_config;
        pump_config.pump_configuration_and_control.feature_flags = cluster::pump_configuration_and_control::feature::constant_pressure::get_id();
        endpoint = esp_matter::endpoint::pump::create(node, &pump_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_MODE_SELECT_DEVICE: {
        esp_matter::endpoint::mode_select::config_t mode_select_config;
        static chip::app::Clusters::ModeBase::MockModeBaseDelegate modeSelectDelegate;
        mode_select_config.mode_select.delegate = &modeSelectDelegate;
        endpoint = esp_matter::endpoint::mode_select::create(node, &mode_select_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_RAC: {
        esp_matter::endpoint::room_air_conditioner::config_t room_air_conditioner_config;
        static chip::app::Clusters::Thermostat::MockThermostatDelegate racThermostatDelegate;
        room_air_conditioner_config.thermostat.delegate = &racThermostatDelegate;
        room_air_conditioner_config.thermostat.feature_flags = cluster::thermostat::feature::cooling::get_id();
        endpoint = esp_matter::endpoint::room_air_conditioner::create(node, &room_air_conditioner_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_TEMP_CTRL_CABINET: {
        esp_matter::endpoint::temperature_controlled_cabinet::config_t temperature_controlled_cabinet_config;
        temperature_controlled_cabinet_config.temperature_control.feature_flags = cluster::temperature_control::feature::temperature_number::get_id();
        endpoint = esp_matter::endpoint::temperature_controlled_cabinet::create(node, &temperature_controlled_cabinet_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_REFRIGERATOR: {
        esp_matter::endpoint::refrigerator::config_t refrigerator_config;
        endpoint = esp_matter::endpoint::refrigerator::create(node, &refrigerator_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        esp_matter::endpoint::temperature_controlled_cabinet::config_t temperature_controlled_cabinet_config;
        temperature_controlled_cabinet_config.temperature_control.feature_flags = cluster::temperature_control::feature::temperature_number::get_id();
        esp_matter::endpoint_t *tcc_endpoint = esp_matter::endpoint::temperature_controlled_cabinet::create(node, &temperature_controlled_cabinet_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        if (!tcc_endpoint) {
            ESP_LOGE(TAG, "Matter create endpoint failed");
            return 1;
        }
        esp_matter::endpoint::set_parent_endpoint(tcc_endpoint, endpoint);

        break;
    }
    case ESP_MATTER_OVEN: {
        esp_matter::endpoint::oven::config_t oven_config;
        endpoint = esp_matter::endpoint::oven::create(node, &oven_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        esp_matter::endpoint::temperature_controlled_cabinet::config_t temperature_controlled_cabinet_config;
        temperature_controlled_cabinet_config.temperature_control.feature_flags = cluster::temperature_control::feature::temperature_number::get_id();
        esp_matter::endpoint_t *tcc_endpoint = esp_matter::endpoint::temperature_controlled_cabinet::create(node, &temperature_controlled_cabinet_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        if (!tcc_endpoint) {
            ESP_LOGE(TAG, "Matter create endpoint failed");
            return 1;
        }
        esp_matter::endpoint::set_parent_endpoint(tcc_endpoint, endpoint);
        break;
    }
    case ESP_MATTER_AIR_PURIFIER: {
        esp_matter::endpoint::air_purifier::config_t air_purifier_config;
        static chip::app::Clusters::FanControl::MockFanControlDelegate airPurifierFanDelegate;
        air_purifier_config.fan_control.delegate = &airPurifierFanDelegate;
        endpoint = esp_matter::endpoint::air_purifier::create(node, &air_purifier_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_AIR_QUALITY_SENSOR: {
        esp_matter::endpoint::air_quality_sensor::config_t air_quality_sensor_config;
        endpoint = esp_matter::endpoint::air_quality_sensor::create(node, &air_quality_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_ROBOTIC_VACUUM_CLEANER: {
        esp_matter::endpoint::robotic_vacuum_cleaner::config_t robotic_vacuum_cleaner_config;
        static chip::app::Clusters::ModeBase::MockModeBaseDelegate rvcRunModeDelegate;
        robotic_vacuum_cleaner_config.rvc_run_mode.delegate = &rvcRunModeDelegate;
        endpoint = esp_matter::endpoint::robotic_vacuum_cleaner::create(node, &robotic_vacuum_cleaner_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_LAUNDRY_WASHER: {
        esp_matter::endpoint::laundry_washer::config_t laundry_washer_config;
        static chip::app::Clusters::OperationalState::MockOperationalStateDelegate laundryWasherOpStateDelegate;
        laundry_washer_config.operational_state.delegate = &laundryWasherOpStateDelegate;
        endpoint = esp_matter::endpoint::laundry_washer::create(node, &laundry_washer_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_DISH_WASHER: {
        esp_matter::endpoint::dish_washer::config_t dish_washer_config;
        static chip::app::Clusters::OperationalState::MockOperationalStateDelegate dishWasherOpStateDelegate;
        dish_washer_config.operational_state.delegate = &dishWasherOpStateDelegate;
        endpoint = esp_matter::endpoint::dish_washer::create(node, &dish_washer_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_SMOKE_CO_ALARM: {
        esp_matter::endpoint::smoke_co_alarm::config_t smoke_co_alarm_config;
        smoke_co_alarm_config.smoke_co_alarm.feature_flags = cluster::smoke_co_alarm::feature::smoke_alarm::get_id();
        endpoint = esp_matter::endpoint::smoke_co_alarm::create(node, &smoke_co_alarm_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        esp_matter::endpoint::power_source::config_t power_source_config;
        power_source_config.power_source.feature_flags = cluster::power_source::feature::wired::get_id();
        esp_matter::endpoint_t *ps_endpoint = esp_matter::endpoint::power_source::create(node, &power_source_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        if (!ps_endpoint) {
            ESP_LOGE(TAG, "Matter create endpoint failed");
            return 1;
        }
        esp_matter::endpoint::set_parent_endpoint(ps_endpoint, endpoint);
        break;
    }
    case ESP_MATTER_WATER_LEAK_DETECTOR: {
        esp_matter::endpoint::water_leak_detector::config_t water_leak_detector_config;
        endpoint = esp_matter::endpoint::water_leak_detector::create(node, &water_leak_detector_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_WATER_FREEZE_DETECTOR: {
        esp_matter::endpoint::water_freeze_detector::config_t water_freeze_detector_config;
        endpoint = esp_matter::endpoint::water_freeze_detector::create(node, &water_freeze_detector_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_POWER_SOURCE: {
        esp_matter::endpoint::power_source::config_t power_source_config;
        power_source_config.power_source.feature_flags = esp_matter::cluster::power_source::feature::wired::get_id();
        endpoint = esp_matter::endpoint::power_source::create(node, &power_source_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_RAIN_SENSOR: {
        esp_matter::endpoint::rain_sensor::config_t rain_sensor_config;
        endpoint = esp_matter::endpoint::rain_sensor::create(node, &rain_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_ELECTRICAL_SENSOR: {
        esp_matter::endpoint::electrical_sensor::config_t electrical_sensor_config;
        static chip::app::Clusters::PowerTopology::PowerTopologyDelegate powerTopologyDelegate;
        static chip::app::Clusters::ElectricalPowerMeasurement::MockElectricalPowerMeasurementDelegate electricalPowerMeasurementDelegate;
        electrical_sensor_config.power_topology.feature_flags = esp_matter::cluster::power_topology::feature::set_topology::get_id();
        electrical_sensor_config.power_topology.delegate = &powerTopologyDelegate;

        auto &epm_config = electrical_sensor_config.with_electrical_power_measurement();
        epm_config.feature_flags =
            esp_matter::cluster::electrical_power_measurement::feature::direct_current::get_id() |
            esp_matter::cluster::electrical_power_measurement::feature::alternating_current::get_id();
        epm_config.delegate = &electricalPowerMeasurementDelegate;

        auto &eem_config = electrical_sensor_config.with_electrical_energy_measurement();
        eem_config.feature_flags =
            esp_matter::cluster::electrical_energy_measurement::feature::imported_energy::get_id() |
            esp_matter::cluster::electrical_energy_measurement::feature::exported_energy::get_id() |
            esp_matter::cluster::electrical_energy_measurement::feature::cumulative_energy::get_id() |
            esp_matter::cluster::electrical_energy_measurement::feature::periodic_energy::get_id();

        endpoint = esp_matter::endpoint::electrical_sensor::create(node, &electrical_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        if (endpoint) {
            esp_matter::cluster_t *power_cluster = esp_matter::cluster::get(endpoint, chip::app::Clusters::ElectricalPowerMeasurement::Id);
            esp_matter::cluster_t *energy_cluster = esp_matter::cluster::get(endpoint, chip::app::Clusters::ElectricalEnergyMeasurement::Id);
            if (power_cluster) {
                esp_matter::cluster::electrical_power_measurement::attribute::create_voltage(power_cluster, nullable<int64_t>());
                esp_matter::cluster::electrical_power_measurement::attribute::create_active_current(power_cluster, nullable<int64_t>());
            }
            if (power_cluster && energy_cluster) {
                g_electrical_sensor_created = true;
                app_endpoint_id = endpoint::get_id(endpoint);
            }
        }
        break;
    }
    case ESP_MATTER_COOKTOP: {
        esp_matter::endpoint::cooktop::config_t cooktop_config;
        endpoint = esp_matter::endpoint::cooktop::create(node, &cooktop_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_ENERGY_EVSE: {
        esp_matter::endpoint::energy_evse::config_t energy_evse_config;
        static chip::app::Clusters::EnergyEvse::MockEnergyEVSEDelegate energyEvseDelegate;
        static chip::app::Clusters::ModeBase::MockModeBaseDelegate evseModeDelegate;
#ifndef CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        // Energy EVSE is composite device type with DeviceEnergyManagement.
        // Generated data model does not generate config for composite device types
        // TODO: Remove this once composite devices handled separately.
        static chip::app::Clusters::DeviceEnergyManagement::MockDeviceEnergyManagementDelegate evseDemDelegate;
        energy_evse_config.energy_evse.delegate = &energyEvseDelegate;
        energy_evse_config.energy_evse_mode.delegate = &evseModeDelegate;
        energy_evse_config.device_energy_management.delegate = &evseDemDelegate;
        energy_evse_config.device_energy_management.feature_flags = cluster::device_energy_management::feature::power_adjustment::get_id();
#endif // CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        endpoint = esp_matter::endpoint::energy_evse::create(node, &energy_evse_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        esp_matter::endpoint::power_source::config_t power_source_config;
        power_source_config.power_source.feature_flags = esp_matter::cluster::power_source::feature::wired::get_id();
        esp_matter::endpoint_t *ps_endpoint = esp_matter::endpoint::power_source::create(node, &power_source_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        esp_matter::endpoint::electrical_sensor::config_t electrical_sensor_config;
        static chip::app::Clusters::PowerTopology::PowerTopologyDelegate powerTopologyDelegate;
        electrical_sensor_config.power_topology.feature_flags = cluster::power_topology::feature::node_topology::get_id();
        electrical_sensor_config.power_topology.delegate = &powerTopologyDelegate;
        auto &epm_config = electrical_sensor_config.with_electrical_power_measurement();
        static chip::app::Clusters::ElectricalPowerMeasurement::MockElectricalPowerMeasurementDelegate evsePowerDelegate;
        epm_config.feature_flags = esp_matter::cluster::electrical_power_measurement::feature::direct_current::get_id();
        epm_config.delegate = &evsePowerDelegate;
        esp_matter::endpoint::electrical_sensor::add(ps_endpoint, &electrical_sensor_config);

        if (!ps_endpoint) {
            ESP_LOGE(TAG, "Matter create endpoint failed");
            return 1;
        }
        esp_matter::endpoint::set_parent_endpoint(ps_endpoint, endpoint);
        break;
    }
    case ESP_MATTER_MICROWAVE_OVEN: {
        esp_matter::endpoint::microwave_oven::config_t microwave_oven_config;
        static chip::app::Clusters::MicrowaveOvenControl::MockMicrowaveOvenControlDelegate microwaveOvenControlDelegate;
        static chip::app::Clusters::OperationalState::MockOperationalStateDelegate operationalStateDelegate;
        static chip::app::Clusters::ModeBase::MockModeBaseDelegate microwaveOvenModeDelegate;
        microwave_oven_config.microwave_oven_control.delegate = &microwaveOvenControlDelegate;
        microwave_oven_config.operational_state.delegate = &operationalStateDelegate;
        microwave_oven_config.microwave_oven_mode.delegate = &microwaveOvenModeDelegate;
        microwave_oven_config.microwave_oven_control.feature_flags = cluster::microwave_oven_control::feature::power_as_number::get_id();
        endpoint = esp_matter::endpoint::microwave_oven::create(node, &microwave_oven_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_EXTRACTOR_HOOD: {
        esp_matter::endpoint::extractor_hood::config_t extractor_hood_config;
        static chip::app::Clusters::FanControl::MockFanControlDelegate extractorHoodFanDelegate;
        extractor_hood_config.fan_control.delegate = &extractorHoodFanDelegate;
        endpoint = esp_matter::endpoint::extractor_hood::create(node, &extractor_hood_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_LAUNDRY_DRYER: {
        esp_matter::endpoint::laundry_dryer::config_t laundry_dryer_config;
        static chip::app::Clusters::OperationalState::MockOperationalStateDelegate laundryDryerOpStateDelegate;
        laundry_dryer_config.operational_state.delegate = &laundryDryerOpStateDelegate;
        endpoint = esp_matter::endpoint::laundry_dryer::create(node, &laundry_dryer_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_WATER_VALVE: {
        esp_matter::endpoint::water_valve::config_t water_valve_config;
        static chip::app::Clusters::ValveConfigurationAndControl::MockValveConfigurationAndControlDelegate valveDelegate;
        water_valve_config.valve_configuration_and_control.delegate = &valveDelegate;
        endpoint = esp_matter::endpoint::water_valve::create(node, &water_valve_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_DEVICE_ENERGY_MANAGEMENT: {
        esp_matter::endpoint::device_energy_management::config_t device_energy_management_config;
        static chip::app::Clusters::DeviceEnergyManagement::MockDeviceEnergyManagementDelegate demDelegate;
#ifndef CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        // Device energy management mode cluster is Optional with condition=ControllableESA
        // Generated data model does not consider such clusters as mandatory for device type.
        // TODO: Consider such clusters as optional in handwritten code as well.
        static chip::app::Clusters::ModeBase::MockModeBaseDelegate demModeDelegate;
        device_energy_management_config.device_energy_management_mode.delegate = &demModeDelegate;
#endif // CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        device_energy_management_config.device_energy_management.delegate = &demDelegate;
        device_energy_management_config.device_energy_management.feature_flags = cluster::device_energy_management::feature::power_adjustment::get_id();
        endpoint = esp_matter::endpoint::device_energy_management::create(node, &device_energy_management_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_PUMP_CONTROLLER: {
        esp_matter::endpoint::pump_controller::config_t pump_controller_config;
        endpoint = esp_matter::endpoint::pump_controller::create(node, &pump_controller_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
#ifdef CONFIG_OPENTHREAD_BORDER_ROUTER
    case ESP_MATTER_THREAD_BORDER_ROUTER: {
        static chip::KvsPersistentStorageDelegate tbr_storage_delegate;
        chip::DeviceLayer::PersistedStorage::KeyValueStoreManager  &kvsManager = chip::DeviceLayer::PersistedStorage::KeyValueStoreMgr();
        tbr_storage_delegate.Init(&kvsManager);
        GenericOpenThreadBorderRouterDelegate *delegate = chip::Platform::New<GenericOpenThreadBorderRouterDelegate>(&tbr_storage_delegate);
        if (!delegate) {
            ESP_LOGE(TAG, "Failed to create thread_border_router delegate");
            return 1;
        }
        char threadBRName[] = "Espressif-ThreadBR";
        delegate->SetThreadBorderRouterName(chip::CharSpan(threadBRName));
        esp_matter::endpoint::thread_border_router::config_t tbr_config;
        tbr_config.thread_border_router_management.delegate = delegate;
        endpoint = esp_matter::endpoint::thread_border_router::create(node, &tbr_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
#else
    case ESP_MATTER_THREAD_BORDER_ROUTER: {
        ESP_LOGE(TAG, "Device type not supported in this build: OpenThread border router should be enabled");
        return 1;
    }
#endif
    case ESP_MATTER_MOUNTED_ON_OFF_CONTROL: {
        esp_matter::endpoint::mounted_on_off_control::config_t mounted_on_off_control_config;
        endpoint = esp_matter::endpoint::mounted_on_off_control::create(node, &mounted_on_off_control_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_MOUNTED_DIMMABLE_LOAD_CONTROL: {
        esp_matter::endpoint::mounted_dimmable_load_control::config_t mounted_dimmable_load_control_config;
        endpoint = esp_matter::endpoint::mounted_dimmable_load_control::create(node, &mounted_dimmable_load_control_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_WATER_HEATER: {
        esp_matter::endpoint::water_heater::config_t water_heater_config;
        static chip::app::Clusters::WaterHeaterManagement::MockWaterHeaterManagementDelegate waterHeaterManagementDelegate;
        static chip::app::Clusters::Thermostat::MockThermostatDelegate waterHeaterThermostatDelegate;
        static chip::app::Clusters::ModeBase::MockModeBaseDelegate waterHeaterModeDelegate;
        water_heater_config.thermostat.feature_flags = cluster::thermostat::feature::heating::get_id();
        water_heater_config.thermostat.delegate = &waterHeaterThermostatDelegate;
        water_heater_config.water_heater_management.delegate = &waterHeaterManagementDelegate;
        water_heater_config.water_heater_mode.delegate = &waterHeaterModeDelegate;
        endpoint = esp_matter::endpoint::water_heater::create(node, &water_heater_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_SOLAR_POWER: {
        esp_matter::endpoint::solar_power::config_t solar_power_config;
        // Todo: Remove after adding support for the composite device types.
#ifndef CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        static chip::app::Clusters::ElectricalPowerMeasurement::MockElectricalPowerMeasurementDelegate solarPowerDelegate;
        solar_power_config.electrical_sensor.power_topology.feature_flags = cluster::power_topology::feature::node_topology::get_id();
        auto &epm = solar_power_config.electrical_sensor.with_electrical_power_measurement();
        epm.feature_flags = cluster::electrical_power_measurement::feature::direct_current::get_id();
        epm.delegate = &solarPowerDelegate;
        auto &eem = solar_power_config.electrical_sensor.with_electrical_energy_measurement();
        eem.feature_flags = cluster::electrical_energy_measurement::feature::exported_energy::get_id() |
                            cluster::electrical_energy_measurement::feature::cumulative_energy::get_id();
#endif // CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        endpoint = esp_matter::endpoint::solar_power::create(node, &solar_power_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_BATTERY_STORAGE: {
        esp_matter::endpoint::battery_storage::config_t battery_storage_config;
        // Todo: Remove after adding support for the composite device types.
#ifndef CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        static chip::app::Clusters::ElectricalPowerMeasurement::MockElectricalPowerMeasurementDelegate batteryStoragePowerDelegate;
        static chip::app::Clusters::DeviceEnergyManagement::MockDeviceEnergyManagementDelegate batteryStorageDemDelegate;
        static chip::app::Clusters::ModeBase::MockModeBaseDelegate batteryStorageDemModeDelegate;
        battery_storage_config.electrical_sensor.power_topology.feature_flags = cluster::power_topology::feature::node_topology::get_id();
        auto &epm = battery_storage_config.electrical_sensor.with_electrical_power_measurement();
        epm.feature_flags = cluster::electrical_power_measurement::feature::direct_current::get_id();
        epm.delegate = &batteryStoragePowerDelegate;
        auto &eem = battery_storage_config.electrical_sensor.with_electrical_energy_measurement();
        eem.feature_flags = cluster::electrical_energy_measurement::feature::imported_energy::get_id() |
                            cluster::electrical_energy_measurement::feature::exported_energy::get_id() |
                            cluster::electrical_energy_measurement::feature::cumulative_energy::get_id();
        battery_storage_config.device_energy_management.device_energy_management.delegate = &batteryStorageDemDelegate;
        battery_storage_config.device_energy_management.device_energy_management.feature_flags = cluster::device_energy_management::feature::power_forecast_reporting::get_id();
        battery_storage_config.device_energy_management.device_energy_management_mode.delegate = &batteryStorageDemModeDelegate;
#endif // CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        endpoint = esp_matter::endpoint::battery_storage::create(node, &battery_storage_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_HEAT_PUMP: {
        esp_matter::endpoint::heat_pump::config_t heat_pump_config;
        // Todo: Remove after adding support for the composite device types.
#ifndef CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        static chip::app::Clusters::ElectricalPowerMeasurement::MockElectricalPowerMeasurementDelegate heatPumpPowerDelegate;
        static chip::app::Clusters::DeviceEnergyManagement::MockDeviceEnergyManagementDelegate heatPumpDemDelegate;
        static chip::app::Clusters::ModeBase::MockModeBaseDelegate heatPumpDemModeDelegate;
        heat_pump_config.electrical_sensor.power_topology.feature_flags = cluster::power_topology::feature::node_topology::get_id();
        auto &epm = heat_pump_config.electrical_sensor.with_electrical_power_measurement();
        epm.feature_flags = cluster::electrical_power_measurement::feature::direct_current::get_id();
        epm.delegate = &heatPumpPowerDelegate;
        auto &eem = heat_pump_config.electrical_sensor.with_electrical_energy_measurement();
        eem.feature_flags = cluster::electrical_energy_measurement::feature::imported_energy::get_id() |
                            cluster::electrical_energy_measurement::feature::cumulative_energy::get_id();
        heat_pump_config.device_energy_management.device_energy_management.delegate = &heatPumpDemDelegate;
        heat_pump_config.device_energy_management.device_energy_management.feature_flags = cluster::device_energy_management::feature::power_forecast_reporting::get_id();
        heat_pump_config.device_energy_management.device_energy_management_mode.delegate = &heatPumpDemModeDelegate;
#endif // CONFIG_ESP_MATTER_ENABLE_GENERATED_DATA_MODEL
        endpoint = esp_matter::endpoint::heat_pump::create(node, &heat_pump_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_CHIME: {
        esp_matter::endpoint::chime::config_t chime_config;
        static chip::app::Clusters::Chime::MockChimeDelegate chimeDelegate;
        chime_config.chime.delegate = &chimeDelegate;
        endpoint = esp_matter::endpoint::chime::create(node, &chime_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_THERMOSTAT_CONTROLLER: {
        esp_matter::endpoint::thermostat_controller::config_t thermostat_controller_config;
        endpoint = esp_matter::endpoint::thermostat_controller::create(node, &thermostat_controller_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_CLOSURE_CONTROLLER: {
        esp_matter::endpoint::closure_controller::config_t closure_controller_config;
        endpoint = esp_matter::endpoint::closure_controller::create(node, &closure_controller_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_CLOSURE: {
        esp_matter::endpoint::closure::config_t closure_config;
        static chip::app::Clusters::ClosureControl::MockClosureControlDelegate closureControlDelegate;
        closure_config.closure_control.delegate = &closureControlDelegate;
        closure_config.closure_control.feature_flags = cluster::closure_control::feature::positioning::get_id();
        endpoint = esp_matter::endpoint::closure::create(node, &closure_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_CLOSURE_PANEL: {
        esp_matter::endpoint::closure_panel::config_t closure_panel_config;
        static chip::app::Clusters::ClosureDimension::MockClosureDimensionDelegate closureDimensionDelegate;
        closure_panel_config.closure_dimension.delegate = &closureDimensionDelegate;
        closure_panel_config.closure_dimension.feature_flags = cluster::closure_dimension::feature::positioning::get_id() | cluster::closure_dimension::feature::translation::get_id();
        endpoint = esp_matter::endpoint::closure_panel::create(node, &closure_panel_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_ELECTRICAL_ENERGY_TARIFF: {
        esp_matter::endpoint::electrical_energy_tariff::config_t electrical_energy_tariff_config;

        static chip::app::Clusters::CommodityPrice::MockCommodityPriceDelegate commodityPriceDelegate;
        static chip::app::Clusters::CommodityTariff::MockCommodityTariffDelegate commodityTariffDelegate;

        // Configure commodity_price cluster (O.a+)
        auto &cp_config = electrical_energy_tariff_config.with_commodity_price();
        cp_config.delegate = &commodityPriceDelegate;

        // Configure commodity_tariff cluster (O.a+)
        auto &ct_config = electrical_energy_tariff_config.with_commodity_tariff();
        ct_config.delegate = &commodityTariffDelegate;
        ct_config.feature_flags = cluster::commodity_tariff::feature::pricing::get_id();

        endpoint = esp_matter::endpoint::electrical_energy_tariff::create(node, &electrical_energy_tariff_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_ELECTRICAL_METER: {
        esp_matter::endpoint::electrical_meter::config_t electrical_meter_config;
        static chip::app::Clusters::ElectricalPowerMeasurement::MockElectricalPowerMeasurementDelegate electricalMeterPowerDelegate;

        electrical_meter_config.electrical_power_measurement.delegate = &electricalMeterPowerDelegate;
        electrical_meter_config.electrical_power_measurement.feature_flags = cluster::electrical_power_measurement::feature::direct_current::get_id();
        electrical_meter_config.electrical_energy_measurement.feature_flags = cluster::electrical_energy_measurement::feature::imported_energy::get_id() |
                                                                              cluster::electrical_energy_measurement::feature::exported_energy::get_id() |
                                                                              cluster::electrical_energy_measurement::feature::cumulative_energy::get_id() |
                                                                              cluster::electrical_energy_measurement::feature::periodic_energy::get_id();
        endpoint = esp_matter::endpoint::electrical_meter::create(node, &electrical_meter_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_ELECTRICAL_UTILITY_METER: {
        esp_matter::endpoint::electrical_utility_meter::config_t electrical_utility_meter_config;
        endpoint = esp_matter::endpoint::electrical_utility_meter::create(node, &electrical_utility_meter_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_SOIL_SENSOR: {
        esp_matter::endpoint::soil_sensor::config_t soil_sensor_config;
        endpoint = esp_matter::endpoint::soil_sensor::create(node, &soil_sensor_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        static const Globals::Structs::MeasurementAccuracyRangeStruct::Type accuracyRange = {
            .rangeMin = 0,
            .rangeMax = 100,
            .percentMax = MakeOptional<chip::Percent100ths>(10),
            .percentMin = NullOptional,
            .percentTypical = NullOptional,
            .fixedMax = NullOptional,
            .fixedMin = NullOptional,
            .fixedTypical = NullOptional,
        };
        const Span<const Globals::Structs::MeasurementAccuracyRangeStruct::Type> accuracyRanges(&accuracyRange, 1);
        chip::app::Clusters::SoilMeasurement::Attributes::SoilMoistureMeasurementLimits::TypeInfo::Type limits;
        limits.measurementType = Globals::MeasurementTypeEnum::kSoilMoisture;
        limits.measured = true,
        limits.minMeasuredValue = 0;
        limits.maxMeasuredValue = 100;
        limits.accuracyRanges = app::DataModel::List<const Globals::Structs::MeasurementAccuracyRangeStruct::Type>(accuracyRanges);
        chip::app::Clusters::SoilMeasurement::SetSoilMoistureLimits(esp_matter::endpoint::get_id(endpoint), limits);
        break;
    }
    case ESP_MATTER_IRRIGATION_SYSTEM: {
        esp_matter::endpoint::irrigation_system::config_t irrigation_system_config;
        endpoint = esp_matter::endpoint::irrigation_system::create(node, &irrigation_system_config, ENDPOINT_FLAG_DESTROYABLE, NULL);

        esp_matter::endpoint::water_valve::config_t water_valve_config;
        esp_err_t err = esp_matter::endpoint::water_valve::add(endpoint, &water_valve_config);
        VerifyOrReturnValue(err == ESP_OK, 1, ESP_LOGE(TAG, "Failed to add water valve endpoint"));
        break;
    }
    case ESP_MATTER_WIFI_THREAD_LIGHT:
    case ESP_MATTER_THREAD_WIFI_LIGHT: {
#if CONFIG_THREAD_NETWORK_COMMISSIONING_DRIVER && CONFIG_WIFI_NETWORK_COMMISSIONING_DRIVER
        esp_matter::endpoint::on_off_light::config_t light_config;
        endpoint = esp_matter::endpoint::on_off_light::create(node, &light_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        // Enable secondary network interface
        esp_matter::endpoint::secondary_network_interface::config_t config;
        config.network_commissioning.feature_map = device_type_index == ESP_MATTER_WIFI_THREAD_LIGHT
                                                   ? chip::to_underlying(NetworkCommissioning::Feature::kThreadNetworkInterface)
                                                   : chip::to_underlying(NetworkCommissioning::Feature::kWiFiNetworkInterface);
        endpoint = esp_matter::endpoint::secondary_network_interface::create(node, &config, ENDPOINT_FLAG_DESTROYABLE, nullptr);
#else
        ESP_LOGE(TAG, "Device type not supported in this build: both Thread and Wi-Fi station drivers should be enabled");
        return 1;
#endif
        break;
    }
    case ESP_MATTER_DOORBELL: {
        esp_matter::endpoint::doorbell::config_t doorbell_config;
        endpoint = esp_matter::endpoint::doorbell::create(node, &doorbell_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    case ESP_MATTER_AUDIO_DOORBELL: {
        esp_matter::endpoint::audio_doorbell::config_t audio_doorbell_config;
        static chip::app::Clusters::CameraAvStreamManagement::MockCameraAVStreamManagementDelegate cameraAvStreamManagementDelegate;
        static chip::app::Clusters::WebRTCTransportProvider::MockWebRTCTransportProviderDelegate webrtcTransportProviderDelegate;
        audio_doorbell_config.switch_cluster.feature_flags = cluster::switch_cluster::feature::momentary_switch::get_id();
        endpoint = esp_matter::endpoint::audio_doorbell::create(node, &audio_doorbell_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        VerifyOrReturnValue(endpoint, 1, ESP_LOGE(TAG, "Failed to create audio doorbell endpoint"));
        uint16_t endpoint_id = endpoint::get_id(endpoint);
        CameraAvStreamManagement::CameraAvStreamManagementConfig avsm_config;
        avsm_config.delegate = &cameraAvStreamManagementDelegate;
        CameraAvStreamManagement::SetConfig(endpoint_id, avsm_config);
        WebRTCTransportProvider::SetDelegate(endpoint_id, &webrtcTransportProviderDelegate);
        break;
    }
    case ESP_MATTER_HUMIDITY_CONDITIONER: {
        esp_matter::endpoint::humidity_conditioner::config_t humidity_conditioner_config;
        cluster::humidistat::config_t &humidistat = humidity_conditioner_config.humidistat;
        humidistat.feature_flags = cluster::humidistat::feature::humidifier::get_id() |
                                   cluster::humidistat::feature::dehumidifier::get_id() |
                                   cluster::humidistat::feature::continuous::get_id() |
                                   cluster::humidistat::feature::sensor::get_id() |
                                   cluster::humidistat::feature::fan_auto::get_id() |
                                   cluster::humidistat::feature::optimal::get_id() |
                                   cluster::humidistat::feature::warm_mist::get_id() |
                                   cluster::humidistat::feature::cold_mist::get_id() |
                                   cluster::humidistat::feature::cond_pump::get_id();
        // The spec gives no default for Mode and SystemState; start in Auto and Idle, as the device is off at boot.
        humidistat.humidistat_mode = chip::to_underlying(chip::app::Clusters::Humidistat::HumidistatModeEnum::kAuto);
        humidistat.humidistat_system_state = chip::to_underlying(chip::app::Clusters::Humidistat::HumidistatSystemStateEnum::kIdle);
        humidistat.features.humidifier.mist_type = chip::to_underlying(chip::app::Clusters::Humidistat::MistTypeBitmap::kMistCold);
        humidistat.features.sensor.min_setpoint = 10;
        humidistat.features.sensor.max_setpoint = 90;
        humidistat.features.sensor.step = 5;
        humidistat.features.sensor.user_setpoint = 50;
        humidistat.features.sensor.target_setpoint = 50;
        humidistat.features.optimal.target_setpoint = 50;
        endpoint = esp_matter::endpoint::humidity_conditioner::create(node, &humidity_conditioner_config, ENDPOINT_FLAG_DESTROYABLE, NULL);
        break;
    }
    default: {
        ESP_LOGE(TAG, "Please input a valid device type");
        break;
    }
    }

    if (!endpoint) {
        ESP_LOGE(TAG, "Matter create endpoint failed");
        return 1;
    } else {
        app_endpoint_id = endpoint::get_id(endpoint);
        ESP_LOGI(TAG, "%s created with endpoint_id %d", device_type_list[device_type_index - 1].device_name, app_endpoint_id);
        if (esp_matter::nvs_helpers::get_device_type_from_nvs(&device_type_index) != ESP_OK) {
            err = esp_matter::nvs_helpers::set_device_type_in_nvs(device_type_index);
            if (err != ESP_OK) {
                ESP_LOGE(TAG, "Failed to store device type in nvs");
                return 1;
            }
        }

        if (semaphoreHandle) {
            xSemaphoreGive(semaphoreHandle);
        }
    }

    return 0;
}

static int destroy_endpoints_except_root(esp_matter::node_t *node)
{
    esp_matter::endpoint_t *ep = esp_matter::endpoint::get_first(node);
    while (ep) {
        esp_matter::endpoint_t *next = esp_matter::endpoint::get_next(ep);
        if (esp_matter::endpoint::get_id(ep) != 0) {
            esp_err_t err = esp_matter::endpoint::destroy(node, ep);
            if (err != ESP_OK) {
                ESP_LOGE(TAG, "Failed to destroy endpoint %d", esp_matter::endpoint::get_id(ep));
                return 1;
            }
        }
        ep = next;
    }
    return 0;
}

int change(uint8_t device_type_index)
{
    esp_matter::node_t *node = node::get();
    if (!node) {
        ESP_LOGE(TAG, "Node not initialized");
        return 1;
    }

    int ret = destroy_endpoints_except_root(node);
    if (ret != 0) {
        return ret;
    }

    esp_err_t err = esp_matter::nvs_helpers::set_device_type_in_nvs(device_type_index);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "Failed to store device type in nvs");
        return 1;
    }

    ESP_LOGI(TAG, "Device type changed, rebooting...");
    esp_restart();
    return 0; /* unreachable */
}

} /* namespace data_model */
} /* namespace esp_matter */

namespace example {
namespace console {

static int create(int argc, char **argv)
{
    if (argc != 2) {
        ESP_LOGI(TAG, "Usage: create <device_type>");
        ESP_LOGI(TAG, "Available device types:");
        for (int traverse = 0; traverse < ESP_MATTER_DEVICE_TYPE_MAX - 1 ; traverse++) {
            ESP_LOGI("", "%s", device_type_list[traverse].device_name);
        }
        return 1;
    }

    uint8_t index = 0;
    std::string str = argv[1];
    for (int traverse = 0; traverse < ESP_MATTER_DEVICE_TYPE_MAX - 1 ; traverse++) {
        if (device_type_list[traverse].device_name == str) {
            index = device_type_list[traverse].device_id;
            break;
        }
    }

    return esp_matter::data_model::create(index);
}

esp_err_t register_create_device_commands()
{
    const esp_console_cmd_t create_cmd = {
        .command = "create",
        .help = "Create device type. Usage: create <device_type>",
        .hint = NULL,
        .func = &create,
        .argtable = NULL
    };

    return esp_console_cmd_register(&create_cmd);
}

static int change_cmd_handler(int argc, char **argv)
{
    if (argc != 2) {
        ESP_LOGI(TAG, "Usage: change <device_type>");
        ESP_LOGI(TAG, "Available device types:");
        for (int traverse = 0; traverse < ESP_MATTER_DEVICE_TYPE_MAX - 1 ; traverse++) {
            ESP_LOGI("", "%s", device_type_list[traverse].device_name);
        }
        return 1;
    }

    uint8_t index = 0;
    std::string str = argv[1];
    for (int traverse = 0; traverse < ESP_MATTER_DEVICE_TYPE_MAX - 1 ; traverse++) {
        if (device_type_list[traverse].device_name == str) {
            index = device_type_list[traverse].device_id;
            break;
        }
    }

    return esp_matter::data_model::change(index);
}

esp_err_t register_change_device_commands()
{
    const esp_console_cmd_t change_cmd = {
        .command = "change",
        .help = "Change device type at runtime (device will reboot after successful execution). Usage: change <device_type>",
        .hint = NULL,
        .func = &change_cmd_handler,
        .argtable = NULL
    };

    return esp_console_cmd_register(&change_cmd);
}

void init(void)
{
#if CONFIG_STORE_HISTORY
    initialize_filesystem();
    ESP_LOGI(TAG, "Command history enabled");
#endif

    initialize_console();

    register_create_device_commands();

    /* Prompt to be printed before each line.
     * This can be customized, made dynamic, etc.
     */
    const char* prompt = LOG_COLOR_I PROMPT_STR "> " LOG_RESET_COLOR;

    /* Figure out if the terminal supports escape sequences */
    int probe_status = linenoiseProbe();
    if (probe_status) { /* zero indicates success */
        linenoiseSetDumbMode(1);
#if CONFIG_LOG_COLORS
        /* Since the terminal doesn't support escape sequences,
         * don't use color codes in the prompt.
         */
        prompt = PROMPT_STR "> ";
#endif //CONFIG_LOG_COLORS
    }

    /* Main loop */
    while (true) {
        /* Get a line using linenoise.
         * The line is returned when ENTER is pressed.
         */
        char* line = linenoise(prompt);

        if (line == NULL) { /* Break on EOF or error */
            continue;
        }
        /* Add the command to the history if not empty*/
        if (strlen(line) > 0) {
            linenoiseHistoryAdd(line);
#if CONFIG_STORE_HISTORY
            /* Save command history to filesystem */
            linenoiseHistorySave(HISTORY_PATH);
#endif
        }

        /* Try to run the command */
        int ret;
        esp_err_t err = esp_console_run(line, &ret);
        if (err == ESP_ERR_NOT_FOUND) {
            printf("Unrecognized command\n");
        } else if (err == ESP_ERR_INVALID_ARG) {
            // command was empty
        } else if (err == ESP_OK && ret != ESP_OK) {
            printf("Command returned non-zero error code: 0x%x (%s)\n", ret, esp_err_to_name(ret));
        } else if (err != ESP_OK) {
            printf("Internal error: %s\n", esp_err_to_name(err));
        } else if (err == ESP_OK && ret == ESP_OK) {
            break;
        }
        /* linenoise allocates line buffer on the heap, so need to free it */
        linenoiseFree(line);
    }
}

void deinit(void)
{
    fflush(stdout);
    fsync(fileno(stdout));
    esp_console_deinit();
}
} // namespace console
} // namespace example
