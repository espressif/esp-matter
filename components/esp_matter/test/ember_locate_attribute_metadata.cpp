/*
 * SPDX-FileCopyrightText: 2026 Espressif Systems (Shanghai) CO LTD
 *
 * SPDX-License-Identifier: Apache-2.0
 */

#include <unity.h>
#include <esp_matter.h>
#include <esp_matter_attribute_utils.h>
#include <esp_matter_core.h>
#include <esp_matter_data_model.h>

#include "cluster_lifecycle_common.h"

#include <app-common/zap-generated/attribute-type.h>
#include <app/util/attribute-storage.h>
#include <app/util/attribute-table.h>

using namespace esp_matter;
using chip::Protocols::InteractionModel::Status;

namespace {

constexpr uint32_t k_test_cluster_id = 0xFFF1FC21;

constexpr uint32_t k_attr_managed_array      = 0x0001;
constexpr uint32_t k_attr_managed_scalar     = 0x0002;
constexpr uint32_t k_attr_managed_char_str   = 0x0003;
constexpr uint32_t k_attr_managed_octet_str  = 0x0004;
constexpr uint32_t k_attr_override_scalar    = 0x0005;
constexpr uint32_t k_attr_bounded_u16        = 0x0006;
constexpr uint32_t k_attr_unbounded_u8       = 0x0007;
constexpr uint32_t k_attr_nonexistent        = 0x00FF;

uint16_t s_endpoint_id = 0;
int s_pre_attr_change_calls = 0;

Status test_pre_attr_changed_cb(const chip::app::ConcreteAttributePath &, EmberAfAttributeType, uint16_t, uint8_t *)
{
    ++s_pre_attr_change_calls;
    return Status::Success;
}

const cluster::function_generic_t k_cluster_functions[] = {
    reinterpret_cast<cluster::function_generic_t>(test_pre_attr_changed_cb),
};

esp_err_t dummy_override_cb(attribute::callback_type_t, uint16_t, uint32_t, uint32_t, esp_matter_attr_val_t *, void *)
{
    return ESP_OK;
}

void setup_locate_metadata_fixture()
{
    static bool done = false;
    if (done) {
        return;
    }

    node_t *node = test::get_or_create_node();
    TEST_ASSERT_NOT_NULL(node);

    endpoint_t *endpoint = endpoint::create(node, ENDPOINT_FLAG_NONE, nullptr);
    TEST_ASSERT_NOT_NULL(endpoint);
    s_endpoint_id = endpoint::get_id(endpoint);

    cluster_t *cluster = cluster::create(endpoint, k_test_cluster_id, CLUSTER_FLAG_SERVER);
    TEST_ASSERT_NOT_NULL(cluster);
    cluster::add_function_list(cluster, k_cluster_functions, CLUSTER_FLAG_PRE_ATTRIBUTE_CHANGED_FUNCTION);

    // 1. Internally managed list attribute (mirrors Thermostat::Attributes::Presets)
    TEST_ASSERT_NOT_NULL(attribute::create(
                             cluster, k_attr_managed_array,
                             ATTRIBUTE_FLAG_MANAGED_INTERNALLY | ATTRIBUTE_FLAG_WRITABLE | ATTRIBUTE_FLAG_NONVOLATILE,
                             esp_matter_array(nullptr, 0, 0)));

    // 2. Internally managed scalar attribute (also pass MIN_MAX to ensure it gets stripped)
    TEST_ASSERT_NOT_NULL(attribute::create(
                             cluster, k_attr_managed_scalar,
                             ATTRIBUTE_FLAG_MANAGED_INTERNALLY | ATTRIBUTE_FLAG_WRITABLE | ATTRIBUTE_FLAG_NULLABLE | ATTRIBUTE_FLAG_MIN_MAX,
                             esp_matter_nullable_uint16(42)));

    // 3. Internally managed string & octet string attributes
    char empty_str[] = "";
    uint8_t empty_oct[] = { 0 };
    TEST_ASSERT_NOT_NULL(attribute::create(
                             cluster, k_attr_managed_char_str, ATTRIBUTE_FLAG_MANAGED_INTERNALLY,
                             esp_matter_char_str(empty_str, 0), 16));
    TEST_ASSERT_NOT_NULL(attribute::create(
                             cluster, k_attr_managed_octet_str, ATTRIBUTE_FLAG_MANAGED_INTERNALLY,
                             esp_matter_octet_str(empty_oct, 0), 16));

    // 4. esp-matter-managed attribute with ATTRIBUTE_FLAG_OVERRIDE (0x80)
    attribute_t *override_attr = attribute::create(
                                     cluster, k_attr_override_scalar, ATTRIBUTE_FLAG_WRITABLE, esp_matter_uint8(7));
    TEST_ASSERT_NOT_NULL(override_attr);
    TEST_ASSERT_EQUAL(ESP_OK, attribute::set_override_callback(override_attr, dummy_override_cb));

    // 5. esp-matter-managed bounded uint16 attribute
    attribute_t *bounded_attr = attribute::create(
                                    cluster, k_attr_bounded_u16, ATTRIBUTE_FLAG_WRITABLE, esp_matter_uint16(250));
    TEST_ASSERT_NOT_NULL(bounded_attr);
    TEST_ASSERT_EQUAL(ESP_OK, attribute::add_bounds(bounded_attr, esp_matter_uint16(100), esp_matter_uint16(500)));

    // 6. esp-matter-managed unbounded uint8 attribute
    TEST_ASSERT_NOT_NULL(attribute::create(
                             cluster, k_attr_unbounded_u8, ATTRIBUTE_FLAG_NONE, esp_matter_uint8(3)));

    done = true;
}

} // namespace

TEST_CASE("locate metadata returns nullptr for unknown paths", "[ember_locate_metadata]")
{
    setup_locate_metadata_fixture();

    TEST_ASSERT_NULL(emberAfLocateAttributeMetadata(0xFFFE, k_test_cluster_id, k_attr_unbounded_u8));
    TEST_ASSERT_NULL(emberAfLocateAttributeMetadata(s_endpoint_id, 0xFFF1FFFF, k_attr_unbounded_u8));
    TEST_ASSERT_NULL(emberAfLocateAttributeMetadata(s_endpoint_id, k_test_cluster_id, k_attr_nonexistent));
}

TEST_CASE("locate metadata succeeds for internally managed array and scalar attributes", "[ember_locate_metadata]")
{
    setup_locate_metadata_fixture();

    const EmberAfAttributeMetadata *array_meta =
        emberAfLocateAttributeMetadata(s_endpoint_id, k_test_cluster_id, k_attr_managed_array);
    TEST_ASSERT_NOT_NULL(array_meta);
    TEST_ASSERT_EQUAL_UINT32(k_attr_managed_array, array_meta->attributeId);
    TEST_ASSERT_EQUAL_UINT8(ZCL_ARRAY_ATTRIBUTE_TYPE, array_meta->attributeType);
    TEST_ASSERT_EQUAL_UINT16(0, array_meta->size);
    TEST_ASSERT_TRUE(array_meta->IsExternal());
    TEST_ASSERT_TRUE(array_meta->IsWritable());
    TEST_ASSERT_NOT_EQUAL_UINT8(0, array_meta->mask & MATTER_ATTRIBUTE_FLAG_NONVOLATILE);
    TEST_ASSERT_FALSE(array_meta->IsAutomaticallyPersisted());
    TEST_ASSERT_FALSE(array_meta->HasMinMax());
#ifdef MATTER_ATTRIBUTE_FLAG_NO_DEFAULT_VALUE
    TEST_ASSERT_TRUE(array_meta->HasEmptyDefault());
#endif

    const EmberAfAttributeMetadata *scalar_meta =
        emberAfLocateAttributeMetadata(s_endpoint_id, k_test_cluster_id, k_attr_managed_scalar);
    TEST_ASSERT_NOT_NULL(scalar_meta);
    TEST_ASSERT_EQUAL_UINT32(k_attr_managed_scalar, scalar_meta->attributeId);
    TEST_ASSERT_EQUAL_UINT8(ZCL_INT16U_ATTRIBUTE_TYPE, scalar_meta->attributeType);
    TEST_ASSERT_EQUAL_UINT16(sizeof(uint16_t), scalar_meta->size);
    TEST_ASSERT_TRUE(scalar_meta->IsExternal());
    TEST_ASSERT_TRUE(scalar_meta->IsWritable());
    TEST_ASSERT_TRUE(scalar_meta->IsNullable());
    TEST_ASSERT_FALSE(scalar_meta->HasMinMax());
#ifdef MATTER_ATTRIBUTE_FLAG_NO_DEFAULT_VALUE
    TEST_ASSERT_TRUE(scalar_meta->HasEmptyDefault());
#endif

    const EmberAfAttributeMetadata *char_meta =
        emberAfLocateAttributeMetadata(s_endpoint_id, k_test_cluster_id, k_attr_managed_char_str);
    TEST_ASSERT_NOT_NULL(char_meta);
    TEST_ASSERT_EQUAL_UINT8(ZCL_CHAR_STRING_ATTRIBUTE_TYPE, char_meta->attributeType);
    TEST_ASSERT_EQUAL_UINT16(0, char_meta->size);
    TEST_ASSERT_TRUE(char_meta->IsExternal());

    const EmberAfAttributeMetadata *oct_meta =
        emberAfLocateAttributeMetadata(s_endpoint_id, k_test_cluster_id, k_attr_managed_octet_str);
    TEST_ASSERT_NOT_NULL(oct_meta);
    TEST_ASSERT_EQUAL_UINT8(ZCL_OCTET_STRING_ATTRIBUTE_TYPE, oct_meta->attributeType);
    TEST_ASSERT_EQUAL_UINT16(0, oct_meta->size);
    TEST_ASSERT_TRUE(oct_meta->IsExternal());
}

TEST_CASE("locate metadata strips ATTRIBUTE_FLAG_OVERRIDE from ember mask", "[ember_locate_metadata]")
{
    setup_locate_metadata_fixture();

    const EmberAfAttributeMetadata *meta =
        emberAfLocateAttributeMetadata(s_endpoint_id, k_test_cluster_id, k_attr_override_scalar);
    TEST_ASSERT_NOT_NULL(meta);
    TEST_ASSERT_EQUAL_UINT8(ZCL_INT8U_ATTRIBUTE_TYPE, meta->attributeType);
    TEST_ASSERT_EQUAL_UINT16(sizeof(uint8_t), meta->size);
    TEST_ASSERT_TRUE(meta->IsWritable());
    TEST_ASSERT_EQUAL_UINT8(0, meta->mask & 0x80);
#ifdef MATTER_ATTRIBUTE_FLAG_NO_DEFAULT_VALUE
    TEST_ASSERT_FALSE(meta->HasEmptyDefault());
#endif
}

TEST_CASE("locate metadata populates min/max bounds and resets defaultValue afterwards", "[ember_locate_metadata]")
{
    setup_locate_metadata_fixture();

    const EmberAfAttributeMetadata *bounded =
        emberAfLocateAttributeMetadata(s_endpoint_id, k_test_cluster_id, k_attr_bounded_u16);
    TEST_ASSERT_NOT_NULL(bounded);
    TEST_ASSERT_TRUE(bounded->HasMinMax());
    TEST_ASSERT_NOT_NULL(bounded->defaultValue.ptrToMinMaxValue);
    TEST_ASSERT_EQUAL_UINT16(250, bounded->defaultValue.ptrToMinMaxValue->defaultValue.defaultValue);
    TEST_ASSERT_EQUAL_UINT16(100, bounded->defaultValue.ptrToMinMaxValue->minValue.defaultValue);
    TEST_ASSERT_EQUAL_UINT16(500, bounded->defaultValue.ptrToMinMaxValue->maxValue.defaultValue);

    // Subsequent lookup on an unbounded attribute must not retain the stale ptrToMinMaxValue pointer
    const EmberAfAttributeMetadata *unbounded =
        emberAfLocateAttributeMetadata(s_endpoint_id, k_test_cluster_id, k_attr_unbounded_u8);
    TEST_ASSERT_NOT_NULL(unbounded);
    TEST_ASSERT_FALSE(unbounded->HasMinMax());
    TEST_ASSERT_EQUAL_UINT32(0, unbounded->defaultValue.defaultValue);
}

TEST_CASE("emberAfWriteAttribute rejects internally managed attributes without pre-change callback",
          "[ember_locate_metadata]")
{
    setup_locate_metadata_fixture();

    s_pre_attr_change_calls = 0;
    uint16_t new_val = 99;
    Status status = emberAfWriteAttribute(
                        s_endpoint_id, k_test_cluster_id, k_attr_managed_scalar,
                        reinterpret_cast<uint8_t *>(&new_val), ZCL_INT16U_ATTRIBUTE_TYPE);
    TEST_ASSERT_TRUE(status == Status::Failure);
    TEST_ASSERT_EQUAL_INT(0, s_pre_attr_change_calls);
}
