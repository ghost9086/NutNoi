// NutNoi: Xcode's libswiftUIKit no longer provides the
// __swift_FORCE_LOAD_$_swiftUIKit marker symbol that Swift objects
// importing UIKit reference. Define it here so linking succeeds.
//
// NOTE: nm shows Mach-O symbol names with the C-level underscore prefix.
// The referenced symbol is "__swift_FORCE_LOAD_$_swiftUIKit" (two leading
// underscores), which corresponds to the C identifier
// "_swift_FORCE_LOAD_$_swiftUIKit" (one leading underscore). Writing two
// underscores in C produced a three-underscore symbol that never matched.
__attribute__((used, visibility("default")))
int _swift_FORCE_LOAD_$_swiftUIKit = 0;
