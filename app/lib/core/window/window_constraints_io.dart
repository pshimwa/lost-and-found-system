import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

final bool _platformSupportsWindowConstraints = switch (defaultTargetPlatform) {
  TargetPlatform.windows || TargetPlatform.linux || TargetPlatform.macOS =>
    true,
  _ => false,
};

bool _windowConstraintsAvailable = _platformSupportsWindowConstraints;

bool get supportsWindowConstraints => _windowConstraintsAvailable;

Future<void> initializeWindowConstraints() async {
  if (!_platformSupportsWindowConstraints) {
    return;
  }

  try {
    await windowManager.ensureInitialized();
    _windowConstraintsAvailable = true;
  } on MissingPluginException {
    _windowConstraintsAvailable = false;
  }
}

Future<void> applyMinimumWindowSize(Size? minSize) async {
  if (!supportsWindowConstraints) {
    return;
  }

  try {
    final effectiveMinSize = minSize ?? Size.zero;
    await windowManager.setMinimumSize(effectiveMinSize);

    if (minSize == null) {
      return;
    }

    final currentSize = await windowManager.getSize();
    final targetSize = Size(
      currentSize.width < minSize.width ? minSize.width : currentSize.width,
      currentSize.height < minSize.height ? minSize.height : currentSize.height,
    );

    if (targetSize != currentSize) {
      await windowManager.setSize(targetSize);
    }
  } on MissingPluginException {
    _windowConstraintsAvailable = false;
  }
}
