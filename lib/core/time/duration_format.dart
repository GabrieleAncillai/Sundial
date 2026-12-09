/// Formats a tracked duration as `HH:MM:SS`.
///
/// Sessions are corrected by the second, so the editor and the card chip show
/// the same precision. Negative values (a clock that moved backwards) collapse
/// to zero instead of rendering a negative timer.
String formatTrackedDuration(Duration value) {
  final safe = value.isNegative ? Duration.zero : value;
  final hours = safe.inHours.toString().padLeft(2, '0');
  final minutes = (safe.inMinutes % 60).toString().padLeft(2, '0');
  final seconds = (safe.inSeconds % 60).toString().padLeft(2, '0');
  return '$hours:$minutes:$seconds';
}
