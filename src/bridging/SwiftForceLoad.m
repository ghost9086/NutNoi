// NutNoi: Xcode 16.4's libswiftUIKit no longer provides the
// __swift_FORCE_LOAD_$_swiftUIKit marker symbol that Swift objects
// importing UIKit reference. Define it here so linking succeeds;
// SwiftUI is linked explicitly via the Makefile, so the runtime
// libraries still load normally on device.
__attribute__((used, visibility("default")))
int __swift_FORCE_LOAD_$_swiftUIKit = 0;
