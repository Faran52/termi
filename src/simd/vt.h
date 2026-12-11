#if defined(TERMI_SIMD_VT_H_) == defined(HWY_TARGET_TOGGLE)
#ifdef TERMI_SIMD_VT_H_
#undef TERMI_SIMD_VT_H_
#else
#define TERMI_SIMD_VT_H_
#endif

#include <hwy/highway.h>

HWY_BEFORE_NAMESPACE();
namespace termi {
namespace HWY_NAMESPACE {

namespace hn = hwy::HWY_NAMESPACE;

}  // namespace HWY_NAMESPACE
}  // namespace termi
HWY_AFTER_NAMESPACE();

#if HWY_ONCE

namespace termi {

typedef void (*PrintFunc)(const char32_t* chars, size_t count);

}  // namespace termi

#endif  // HWY_ONCE

#endif  // TERMI_SIMD_VT_H_
