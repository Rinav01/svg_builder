import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Singleton service managing the single universal Guided Tour completion flag
/// (`hasCompletedGuidedTour`) across the entire studio application.
///
/// Behavior:
/// - Defaults to `false` on a brand-new installation so first-time users automatically
///   receive the interactive 6-step Guided Tour when entering the workspace.
/// - As soon as the user completes Step 6 OR dismisses (`×`) the tour, [markTourCompleted]
///   sets the universal flag to `true` and persists it to disk so it never auto-opens again.
/// - Clicking the dedicated **"Take Guided Tour"** button anywhere in the app calls
///   [resetTourForReplay] to replay the tour on demand.
class StudioTourService {
  StudioTourService._();

  static final StudioTourService instance = StudioTourService._();

  final ValueNotifier<bool> hasCompletedNotifier = ValueNotifier<bool>(false);
  bool _initialized = false;

  /// The single universal flag indicating whether the user has already taken or dismissed the tour.
  bool get hasCompletedGuidedTour => hasCompletedNotifier.value;

  /// Loads the persisted universal flag from local storage (safe no-op in headless unit tests).
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final file = await _getSettingsFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final completed = decoded['hasCompletedGuidedTour'];
          if (completed is bool) {
            hasCompletedNotifier.value = completed;
          }
        }
      }
    } catch (_) {
      // In unit/widget test environments without path_provider platform channels,
      // gracefully keep the in-memory value.
    }
  }

  /// Marks the universal guided tour flag as completed (`true`) and persists to disk.
  Future<void> markTourCompleted() async {
    _initialized = true;
    if (!hasCompletedNotifier.value) {
      hasCompletedNotifier.value = true;
    }
    await _persist();
  }

  /// Resets the universal guided tour flag (`false`) when the user clicks the dedicated
  /// "Take Guided Tour" replay button.
  Future<void> resetTourForReplay() async {
    _initialized = true;
    if (hasCompletedNotifier.value) {
      hasCompletedNotifier.value = false;
    }
    await _persist();
  }

  /// Synchronous helper for deterministic unit/widget tests.
  @visibleForTesting
  void setCompletedForTesting(bool completed) {
    _initialized = true;
    hasCompletedNotifier.value = completed;
  }

  Future<void> _persist() async {
    try {
      final file = await _getSettingsFile();
      final payload = jsonEncode({
        'hasCompletedGuidedTour': hasCompletedNotifier.value,
      });
      await file.writeAsString(payload, flush: true);
    } catch (_) {
      // Ignore file I/O errors in headless test runners.
    }
  }

  Future<File> _getSettingsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'svg_builder_studio_settings.json'));
  }
}
