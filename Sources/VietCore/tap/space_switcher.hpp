// OpenUnikey - Vietnamese input for macOS. GPL v2 or later.
#pragma once

namespace vk {

enum class SpaceDirection { Left, Right };

// Moves one Space left or right. On macOS 27 and later it posts a trackpad
// dock swipe, so the Dock slides as smoothly as after a three-finger flick.
// Earlier, or if that fails, it types Control+Left/Right arrow, the default
// shortcuts of "Move left/right a space" (System Settings > Keyboard >
// Shortcuts > Mission Control). Returns at once; events are posted on a
// background queue.
void switchSpace(SpaceDirection direction);

} // namespace vk
