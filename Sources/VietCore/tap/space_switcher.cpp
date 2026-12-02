// OpenUnikey - Vietnamese input for macOS. GPL v2 or later.
#include "tap/space_switcher.hpp"

#include "tap/dock_swipe.hpp"

#include <ApplicationServices/ApplicationServices.h>
#include <dispatch/dispatch.h>
#include <os/log.h>

namespace vk {
namespace {

constexpr CGKeyCode kControlKey = 59;
constexpr CGKeyCode kLeftArrow = 123;
constexpr CGKeyCode kRightArrow = 124;
// Arrow keys carry these flags from a real keyboard; the Mission Control
// shortcut is registered as Control + (Fn) arrow and matches on them.
constexpr CGEventFlags kArrowFlags =
    kCGEventFlagMaskControl | kCGEventFlagMaskSecondaryFn | kCGEventFlagMaskNumericPad;
constexpr double kDefaultSwipeVelocity = 15;

void post(CGKeyCode key, bool down, CGEventFlags flags, CGEventType type = kCGEventKeyDown) {
    CGEventRef event = CGEventCreateKeyboardEvent(nullptr, key, down);
    if (!event) return;
    if (type == kCGEventFlagsChanged) CGEventSetType(event, kCGEventFlagsChanged);
    CGEventSetFlags(event, flags);
    CGEventPost(kCGHIDEventTap, event); // through WindowServer, like a real key
    CFRelease(event);
}

// How fast the Dock's slide runs. Beta: `defaults write io.github.openunikey
// spaceSwipeVelocity -int N` tunes it without a rebuild (read on each switch).
double swipeVelocity() {
    CFStringRef app = CFSTR("io.github.openunikey");
    CFPreferencesAppSynchronize(app);
    Boolean valid = false;
    const CFIndex value = CFPreferencesGetAppIntegerValue(CFSTR("spaceSwipeVelocity"), app, &valid);
    return valid && value > 0 ? (double)value : kDefaultSwipeVelocity;
}

void switchNow(void* context) {
    const auto direction = static_cast<SpaceDirection>(reinterpret_cast<uintptr_t>(context));
    const bool right = direction == SpaceDirection::Right;
    if (dockSwipeSupported()) {
        const double velocity = swipeVelocity();
        if (postDockSwipe(direction, velocity)) {
            os_log_info(OS_LOG_DEFAULT, "OpenUnikey: Space %{public}s by dock swipe, velocity %d",
                        right ? "right" : "left", (int)velocity);
            return;
        }
    }
    os_log_info(OS_LOG_DEFAULT, "OpenUnikey: Space %{public}s by Control+arrow",
                right ? "right" : "left");
    const CGKeyCode arrow = direction == SpaceDirection::Left ? kLeftArrow : kRightArrow;
    post(kControlKey, true, kCGEventFlagMaskControl, kCGEventFlagsChanged);
    post(arrow, true, kArrowFlags);
    post(arrow, false, kArrowFlags);
    post(kControlKey, false, 0, kCGEventFlagsChanged);
}

dispatch_queue_t shortcutQueue() {
    static dispatch_queue_t queue =
        dispatch_queue_create("OpenUnikey.SpaceSwitcher", DISPATCH_QUEUE_SERIAL);
    return queue;
}

} // namespace

void switchSpace(SpaceDirection direction) {
    dispatch_async_f(shortcutQueue(), reinterpret_cast<void*>(static_cast<uintptr_t>(direction)),
                     switchNow);
}

} // namespace vk
