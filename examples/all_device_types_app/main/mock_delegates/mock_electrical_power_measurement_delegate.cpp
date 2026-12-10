/*
   This example code is in the Public Domain (or CC0 licensed, at your option.)

   Unless required by applicable law or agreed to in writing, this
   software is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR
   CONDITIONS OF ANY KIND, either express or implied.
*/

#include "esp_log.h"

#include "mock_electrical_power_measurement_delegate.h"

namespace chip {
namespace app {
namespace Clusters {
namespace ElectricalPowerMeasurement {

// ActivePower is the one measurement type that every device must report.
static const Structs::MeasurementAccuracyRangeStruct::Type kActivePowerAccuracyRanges[] = {
    {
        .rangeMin   = -50'000'000, // -50 kW
        .rangeMax   = 50'000'000,  // 50 kW
        .percentMax = MakeOptional(static_cast<chip::Percent100ths>(500)),
    },
};

static const Structs::MeasurementAccuracyStruct::Type kMeasurementAccuracies[] = {
    {
        .measurementType  = MeasurementTypeEnum::kActivePower,
        .measured         = true,
        .minMeasuredValue = -50'000'000,
        .maxMeasuredValue = 50'000'000,
        .accuracyRanges   = DataModel::List<const Structs::MeasurementAccuracyRangeStruct::Type>(kActivePowerAccuracyRanges),
    },
};

PowerModeEnum MockElectricalPowerMeasurementDelegate::GetPowerMode()
{
    // A device must report AC or DC: Unknown is not a valid mode to report.
    return PowerModeEnum::kAc;
}

uint8_t MockElectricalPowerMeasurementDelegate::GetNumberOfMeasurementTypes()
{
    return MATTER_ARRAY_SIZE(kMeasurementAccuracies);
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::StartAccuracyRead()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::GetAccuracyByIndex(uint8_t index, Structs::MeasurementAccuracyStruct::Type  &accuracy)
{
    if (index >= MATTER_ARRAY_SIZE(kMeasurementAccuracies)) {
        return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
    }
    accuracy = kMeasurementAccuracies[index];
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::EndAccuracyRead()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::StartRangesRead()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::GetRangeByIndex(uint8_t index, Structs::MeasurementRangeStruct::Type  &range)
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::EndRangesRead()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::StartHarmonicCurrentsRead()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::GetHarmonicCurrentsByIndex(uint8_t index, Structs::HarmonicMeasurementStruct::Type  &harmonic)
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::EndHarmonicCurrentsRead()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::StartHarmonicPhasesRead()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::GetHarmonicPhasesByIndex(uint8_t index, Structs::HarmonicMeasurementStruct::Type  &harmonic)
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_ERROR_PROVIDER_LIST_EXHAUSTED;
}

CHIP_ERROR MockElectricalPowerMeasurementDelegate::EndHarmonicPhasesRead()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetVoltage()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetActiveCurrent()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetReactiveCurrent()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetApparentCurrent()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetActivePower()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetReactivePower()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetApparentPower()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetRMSVoltage()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetRMSCurrent()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetRMSPower()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetFrequency()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetPowerFactor()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

DataModel::Nullable<int64_t> MockElectricalPowerMeasurementDelegate::GetNeutralCurrent()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return DataModel::Nullable<int64_t>();
}

} // namespace ElectricalPowerMeasurement
} // namespace Clusters
} // namespace app
} // namespace chip