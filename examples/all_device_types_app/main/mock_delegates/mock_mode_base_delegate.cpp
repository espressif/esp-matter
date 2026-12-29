/*
   This example code is in the Public Domain (or CC0 licensed, at your option.)

   Unless required by applicable law or agreed to in writing, this
   software is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR
   CONDITIONS OF ANY KIND, either express or implied.
*/

#include "esp_log.h"

#include "mock_mode_base_delegate.h"

namespace chip {
namespace app {
namespace Clusters {
namespace ModeBase {

namespace {
struct Mode {
    CharSpan label;
    uint8_t value;
    uint16_t tag;
};

// The meaning of these tags depends on the mode cluster.
const Mode kModes[] = {
    { "Mode 0"_span, 0, 0x4000 },
    { "Mode 1"_span, 1, 0x4001 },
};
} // namespace

CHIP_ERROR MockModeBaseDelegate::Init()
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockModeBaseDelegate::GetModeLabelByIndex(uint8_t modeIndex, MutableCharSpan  &label)
{
    VerifyOrReturnError(modeIndex < MATTER_ARRAY_SIZE(kModes), CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
    return CopyCharSpanToMutableCharSpan(kModes[modeIndex].label, label);
}

CHIP_ERROR MockModeBaseDelegate::GetModeValueByIndex(uint8_t modeIndex, uint8_t  &value)
{
    VerifyOrReturnError(modeIndex < MATTER_ARRAY_SIZE(kModes), CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
    value = kModes[modeIndex].value;
    return CHIP_NO_ERROR;
}

CHIP_ERROR MockModeBaseDelegate::GetModeTagsByIndex(uint8_t modeIndex, DataModel::List<detail::Structs::ModeTagStruct::Type>  &modeTags)
{
    VerifyOrReturnError(modeIndex < MATTER_ARRAY_SIZE(kModes), CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
    VerifyOrReturnError(modeTags.size() >= 1, CHIP_ERROR_INVALID_ARGUMENT);
    modeTags[0].mfgCode = NullOptional;
    modeTags[0].value = kModes[modeIndex].tag;
    modeTags.reduce_size(1);
    return CHIP_NO_ERROR;
}

void MockModeBaseDelegate::HandleChangeToMode(uint8_t NewMode, ModeBase::Commands::ChangeToModeResponse::Type  &response)
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented", __func__);
    response.status = to_underlying(StatusCode::kSuccess);
    return;
}

} // namespace ModeBase
} // namespace Clusters
} // namespace app
} // namespace chip
