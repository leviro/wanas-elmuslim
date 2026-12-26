/// Which phone the app runs on. Android plays the adhan, draws widgets and the
/// floating reminder with code of the app's own; iOS has none of that.
library;

import 'package:flutter/foundation.dart';

bool get isIos => defaultTargetPlatform == TargetPlatform.iOS;
