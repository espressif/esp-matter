/*
   This example code is in the Public Domain (or CC0 licensed, at your option.)

   Unless required by applicable law or agreed to in writing, this
   software is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR
   CONDITIONS OF ANY KIND, either express or implied.
*/

#include "esp_log.h"

#include "mock_chime_delegate.h"

namespace chip {
namespace app {
namespace Clusters {
namespace Chime {

namespace {
struct ChimeSound {
    uint8_t id;
    CharSpan name;
};

const ChimeSound kChimes[] = {
    { 0, "Ding Dong"_span },
    { 1, "Ring Ring"_span },
};
} // namespace

MockChimeDelegate::~MockChimeDelegate() = default;

CHIP_ERROR MockChimeDelegate::GetChimeSoundByIndex(uint8_t chimeIndex, uint8_t  &chimeID, MutableCharSpan  &name)
{
    ReturnErrorOnFailure(GetChimeIDByIndex(chimeIndex, chimeID));
    return CopyCharSpanToMutableCharSpan(kChimes[chimeIndex].name, name);
}

CHIP_ERROR MockChimeDelegate::GetChimeIDByIndex(uint8_t chimeIndex, uint8_t  &chimeID)
{
    VerifyOrReturnError(chimeIndex < MATTER_ARRAY_SIZE(kChimes), CHIP_ERROR_PROVIDER_LIST_EXHAUSTED);
    chimeID = kChimes[chimeIndex].id;
    return CHIP_NO_ERROR;
}

Protocols::InteractionModel::Status MockChimeDelegate::PlayChimeSound(uint8_t chimeID)
{
    // Implement your own logic here.
    ESP_LOGE(LOG_TAG, "%s is not implemented (chimeID=%u)", __func__, chimeID);
    return Protocols::InteractionModel::Status::Success;
}

} // namespace Chime
} // namespace Clusters
} // namespace app
} // namespace chip
