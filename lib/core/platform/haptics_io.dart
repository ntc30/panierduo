import 'package:flutter/services.dart';

Future<void> hapticLight() => HapticFeedback.selectionClick();
Future<void> hapticMedium() => HapticFeedback.lightImpact();
Future<void> hapticSuccess() => HapticFeedback.mediumImpact();
