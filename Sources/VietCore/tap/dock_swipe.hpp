// OpenUnikey - Vietnamese input for macOS. GPL v2 or later.
#pragma once

#include "tap/space_switcher.hpp"

namespace vk {

// True on macOS 27 and later, where a synthetic dock swipe needs the raw IOHID
// payload that postDockSwipe() attaches, and where it is the smooth way to
// switch Spaces (the Control+arrow shortcut stutters there).
bool dockSwipeSupported();

// Posts a horizontal three-finger swipe (Began, Changed, Ended) that the Dock
// finishes with its own slide animation, as after a flick on the trackpad.
// `velocity` sets how fast the slide runs. False if an event could not be made.
bool postDockSwipe(SpaceDirection direction, double velocity);

} // namespace vk
