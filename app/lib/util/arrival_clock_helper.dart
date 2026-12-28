/// Formats the estimated completion clock time from a remaining [Duration].
class ArrivalClockHelper {
  ArrivalClockHelper._();

  static String formatFinishClock(Duration remaining) {
    final eta = DateTime.now().add(remaining);
    final suffix = eta.hour >= 12 ? 'PM' : 'AM';
    final h12 = eta.hour % 12 == 0 ? 12 : eta.hour % 12;
    final m = eta.minute.toString().padLeft(2, '0');
    return '$h12:$m $suffix';
  }
}
