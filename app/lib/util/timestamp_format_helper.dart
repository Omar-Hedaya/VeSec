/// Formats History/Chat timestamps as `exact24`, `exact12`, or `relative`.
class TimestampFormatHelper {
  TimestampFormatHelper._();

  static String format(DateTime dt, {String mode = 'exact24'}) {
    if (mode == 'relative') {
      final diff = DateTime.now().difference(dt);
      if (diff.inSeconds < 60) return 'just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays == 1) return 'Yesterday';
      return '${diff.inDays}d ago';
    }

    final y = dt.year;
    final mo = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');

    if (mode == 'exact12') {
      final suffix = dt.hour >= 12 ? 'PM' : 'AM';
      final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      return '$y-$mo-$d $h12:$mi $suffix';
    }

    final h = dt.hour.toString().padLeft(2, '0');
    return '$y-$mo-$d $h:$mi';
  }
}
