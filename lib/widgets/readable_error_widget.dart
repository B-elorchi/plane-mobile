import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Shown in place of a widget that failed to build (instead of Flutter's red
/// error screen), e.g. when the server returned null for a field the screen
/// expects. Says what failed in plain words and keeps the rest of the screen
/// usable.
class ReadableErrorWidget extends StatelessWidget {
  const ReadableErrorWidget(this.details, {super.key});

  final FlutterErrorDetails details;

  /// Install as the app-wide [ErrorWidget.builder].
  static void install() {
    ErrorWidget.builder = (details) => ReadableErrorWidget(details);
  }

  /// Plain words for the common data errors, plus the raw message.
  static String describe(Object exception) {
    final raw = exception.toString();
    final typeError =
        RegExp(r"type '(\w+)' is not a subtype of type '([\w<>, ?]+)'")
            .firstMatch(raw);
    if (typeError != null) {
      final got = typeError.group(1);
      final expected = typeError.group(2);
      if (got == 'Null') {
        return 'Some data from the server is missing (expected $expected). '
            'The server may be newer than this app version.';
      }
      return 'Some data from the server has an unexpected format '
          '($got instead of $expected).';
    }
    if (raw.contains('Null check operator') ||
        (raw.contains('NoSuchMethodError') && raw.contains('null'))) {
      return 'Some data from the server is missing. '
          'The server may be newer than this app version.';
    }
    if (exception is RangeError || raw.contains('No element')) {
      return 'An item this screen refers to could not be found.';
    }
    return 'This part of the screen could not be shown.';
  }

  @override
  Widget build(BuildContext context) {
    final raw = details.exceptionAsString();
    final message = describe(details.exception);
    // ErrorWidget may be built without Directionality/Material ancestors.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: const Color(0xFFFFF4F4),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE5484D)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Could not show this',
                  style: TextStyle(
                      color: Color(0xFFB4232A),
                      fontWeight: FontWeight.w600,
                      fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style:
                      const TextStyle(color: Color(0xFF3A3A3A), fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  // The technical detail helps when reporting the problem.
                  raw.length > 300 ? '${raw.substring(0, 300)}...' : raw,
                  maxLines: kDebugMode ? 12 : 4,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(color: Color(0xFF6B6B6B), fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
