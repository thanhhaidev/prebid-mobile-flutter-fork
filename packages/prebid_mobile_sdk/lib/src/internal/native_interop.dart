import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Whether Pigeon's Native Interop reaches the plugin's native code: on
/// Android and iOS, the platforms it implements.
///
/// The Flutter API receivers register with it only there. Elsewhere (unit
/// tests on a desktop host, where the generated bindings can't find the
/// plugin's classes) they stay unregistered, and tests call them directly.
final bool nativeInteropAvailable =
    !kIsWeb && (Platform.isAndroid || Platform.isIOS);
