import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

// The windows the tests run in, in logical points, named after the device
// they stand for.

const iphone14 = Size(390, 844);
const iphone14Sideways = Size(844, 390);
const iphone16Pro = Size(402, 874);
const iphone16ProSideways = Size(874, 402);
const iphone17ProMaxSideways = Size(956, 440);
const ipadMini = Size(744, 1133);
const ipadAir = Size(820, 1180);
const ipadAirSideways = Size(1180, 820);
const ipadPro12 = Size(1024, 1366);
const ipadPro13 = Size(1032, 1376);

/// An unfolded phone held sideways.
const unfoldedSideways = Size(951, 669);

/// An iPhone upright: the island at the top, the home bar at the bottom.
const iphoneUprightInsets = FakeViewPadding(top: 62, bottom: 34);

/// An iPhone sideways: the island on one side, room kept on both.
const iphoneSidewaysInsets = FakeViewPadding(left: 62, right: 62, bottom: 21);

/// An unfolded phone held sideways: a panel down the right side.
const unfoldedSidewaysInsets = FakeViewPadding(right: 84, bottom: 34);
