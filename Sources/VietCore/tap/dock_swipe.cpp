// OpenUnikey - Vietnamese input for macOS. GPL v2 or later.
// Synthetic trackpad dock swipes. The private CGEvent fields, the companion
// gesture event and the macOS 27 IOHID payload follow the reverse engineering
// published by InstantSpaceSwitcher (github.com/jurplel/InstantSpaceSwitcher,
// MIT) and iss (github.com/joshuarli/iss, 0BSD). Those tools post a huge
// velocity to skip the animation; this posts a moderate one to keep it.
#include "tap/dock_swipe.hpp"

#include <ApplicationServices/ApplicationServices.h>
#include <mach/mach_time.h>
#include <sys/sysctl.h>

#include <cstdio>
#include <cstring>
#include <vector>

namespace vk {
namespace {

constexpr auto kTypeField = static_cast<CGEventField>(55); // the real CGS event type
constexpr auto kHidType = static_cast<CGEventField>(110);
constexpr auto kSwipeMotion = static_cast<CGEventField>(123);
constexpr auto kSwipeProgress = static_cast<CGEventField>(124);
constexpr auto kSwipePositionX = static_cast<CGEventField>(125);
constexpr auto kSwipeVelocityX = static_cast<CGEventField>(129);
constexpr auto kPhase = static_cast<CGEventField>(132);
constexpr auto kPhaseAlias = static_cast<CGEventField>(134);
constexpr auto kZoomDeltaY = static_cast<CGEventField>(138);
constexpr auto kTimestampAlias = static_cast<CGEventField>(169);
constexpr uint16_t kRawIohidPayload = 4205;

constexpr int64_t kCgsGesture = 29;
constexpr int64_t kCgsDockControl = 30;
constexpr int64_t kHidDockSwipe = 23;
constexpr int64_t kMotionHorizontal = 1;
constexpr int64_t kBegan = 1, kChanged = 2, kEnded = 4;
// The smallest non-zero 16.16 value: direction only, the fling does the rest.
constexpr double kProgress = 0.000016;

#pragma pack(push, 1)
struct HidEventBase {
    uint32_t size, type, options;
    uint8_t depth, reserved[3];
};
struct HidFluidGesture {
    HidEventBase base;
    int32_t positionX, positionY, positionZ;
    uint32_t swipeMask;
    uint16_t motion, flavor;
    int32_t progress;
};
struct HidVelocity {
    HidEventBase base;
    int32_t x, y, z;
};
struct HidQueueHeader {
    uint64_t timestamp, senderID;
    uint32_t options, attributeLength, eventCount;
};
#pragma pack(pop)
static_assert(sizeof(HidFluidGesture) == 40 && sizeof(HidVelocity) == 28 &&
                  sizeof(HidQueueHeader) == 28,
              "IOHID payload layout");

int32_t fixed1616(double value) {
    const auto fixed = static_cast<int32_t>(value * 65536.0);
    if (fixed == 0 && value != 0.0) return value > 0 ? 1 : -1;
    return fixed;
}

template <typename T> void append(std::vector<uint8_t>& out, const T& value) {
    const auto* bytes = reinterpret_cast<const uint8_t*>(&value);
    out.insert(out.end(), bytes, bytes + sizeof(T));
}

// The serialized IOHID queue element macOS 27 checks synthetic swipes against.
std::vector<uint8_t> hidPayload(int64_t phase, double progress, double velocity) {
    const bool withVelocity = phase == kEnded;
    HidQueueHeader header{};
    header.timestamp = mach_absolute_time();
    header.eventCount = withVelocity ? 2 : 1;

    HidFluidGesture fluid{};
    fluid.base.size = sizeof(HidFluidGesture);
    fluid.base.type = 23; // kIOHIDEventTypeFluidTouchGesture
    fluid.base.options = static_cast<uint32_t>((phase & 0xFF) << 24);
    fluid.positionX = fixed1616(0.1);
    fluid.motion = static_cast<uint16_t>(kMotionHorizontal);
    fluid.flavor = 3; // dock primary
    fluid.progress = fixed1616(progress);

    std::vector<uint8_t> out;
    append(out, header);
    append(out, fluid);
    if (withVelocity) {
        HidVelocity v{};
        v.base.size = sizeof(HidVelocity);
        v.base.type = 9; // velocity
        v.base.depth = 1;
        v.x = fixed1616(velocity);
        append(out, v);
    }
    return out;
}

// Appends the payload as field 4205 of the serialized event and rebuilds it.
CGEventRef withHidPayload(CGEventRef event, const std::vector<uint8_t>& payload) {
    CFDataRef data = CGEventCreateData(kCFAllocatorDefault, event);
    if (!data) return nullptr;
    const UInt8* bytes = CFDataGetBytePtr(data);
    const CFIndex length = CFDataGetLength(data);
    CGEventRef result = nullptr;
    // Version 2 of the format: big-endian length and field tag, then the value.
    if (length >= 4 && bytes[0] == 0 && bytes[1] == 0 && bytes[2] == 0 && bytes[3] == 2) {
        std::vector<uint8_t> out(bytes, bytes + length);
        out.push_back(static_cast<uint8_t>(payload.size() >> 8));
        out.push_back(static_cast<uint8_t>(payload.size()));
        out.push_back(static_cast<uint8_t>(kRawIohidPayload >> 8));
        out.push_back(static_cast<uint8_t>(kRawIohidPayload));
        out.insert(out.end(), payload.begin(), payload.end());
        CFDataRef rebuilt = CFDataCreate(kCFAllocatorDefault, out.data(), (CFIndex)out.size());
        if (rebuilt) {
            result = CGEventCreateFromData(kCFAllocatorDefault, rebuilt);
            CFRelease(rebuilt);
        }
    }
    CFRelease(data);
    return result;
}

// On macOS 27 moving right is negative with natural scrolling, positive without.
double directionSign(SpaceDirection direction) {
    CFPreferencesAppSynchronize(kCFPreferencesAnyApplication);
    Boolean valid = false;
    const bool natural = CFPreferencesGetAppBooleanValue(
        CFSTR("com.apple.swipescrolldirection"), kCFPreferencesAnyApplication, &valid);
    const double sign = direction == SpaceDirection::Right ? -1.0 : 1.0;
    return (!valid || natural) ? sign : -sign;
}

bool postPhase(int64_t phase, double sign, double velocity) {
    CGEventRef event = CGEventCreate(nullptr);
    if (!event) return false;
    CGEventSetIntegerValueField(event, kTypeField, kCgsDockControl);
    CGEventSetIntegerValueField(event, kHidType, kHidDockSwipe);
    CGEventSetIntegerValueField(event, kPhase, phase);
    CGEventSetIntegerValueField(event, kPhaseAlias, phase);
    CGEventSetIntegerValueField(event, kSwipeMotion, kMotionHorizontal);
    CGEventSetDoubleValueField(event, kSwipeProgress, sign * kProgress);
    CGEventSetDoubleValueField(event, kSwipePositionX, 0.1);
    CGEventSetDoubleValueField(event, kZoomDeltaY, 3.0); // a real swipe carries it
    CGEventSetDoubleValueField(event, kTimestampAlias, (double)mach_absolute_time());
    if (phase == kEnded) CGEventSetDoubleValueField(event, kSwipeVelocityX, sign * velocity);

    CGEventRef dock = withHidPayload(event, hidPayload(phase, sign * kProgress, sign * velocity));
    CFRelease(event);
    if (!dock) return false;
    // The Dock ignores a DockControl event that comes without a gesture event.
    CGEventRef companion = CGEventCreate(nullptr);
    if (!companion) {
        CFRelease(dock);
        return false;
    }
    CGEventSetIntegerValueField(companion, kTypeField, kCgsGesture);
    CGEventPost(kCGSessionEventTap, dock);
    CGEventPost(kCGSessionEventTap, companion);
    CFRelease(dock);
    CFRelease(companion);
    return true;
}

} // namespace

bool dockSwipeSupported() {
    static const bool supported = [] {
        char version[32] = {};
        size_t size = sizeof(version) - 1;
        int major = 0;
        if (sysctlbyname("kern.osproductversion", version, &size, nullptr, 0) != 0) return false;
        return std::sscanf(version, "%d", &major) == 1 && major >= 27;
    }();
    return supported;
}

bool postDockSwipe(SpaceDirection direction, double velocity) {
    const double sign = directionSign(direction);
    // Began first: if it cannot be made, nothing reached the Dock yet.
    return postPhase(kBegan, sign, velocity) && postPhase(kChanged, sign, velocity) &&
           postPhase(kEnded, sign, velocity);
}

} // namespace vk
