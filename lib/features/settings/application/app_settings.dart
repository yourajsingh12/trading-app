import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final themeModeProvider = StateProvider<ThemeMode>((_) => ThemeMode.system);

/// Shows Flutter's raster/UI frame-time graphs — handy for demonstrating that
/// the UI holds 60 fps under stress tick rates.
final performanceOverlayProvider = StateProvider<bool>((_) => false);
