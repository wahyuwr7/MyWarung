import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

/// A period of time for reports: [start] inclusive, [end] exclusive,
/// both in local time.
class DateRange extends Equatable {
  const DateRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  /// The whole calendar day containing [day].
  factory DateRange.day(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    return DateRange(start, DateTime(day.year, day.month, day.day + 1));
  }

  /// The whole calendar month containing [day].
  factory DateRange.month(DateTime day) => DateRange(
      DateTime(day.year, day.month), DateTime(day.year, day.month + 1));

  /// From the start of [first] to the end of [last], whole days.
  factory DateRange.days(DateTime first, DateTime last) => DateRange(
        DateTime(first.year, first.month, first.day),
        DateTime(last.year, last.month, last.day + 1),
      );

  factory DateRange.today() => DateRange.day(DateTime.now());
  factory DateRange.thisMonth() => DateRange.month(DateTime.now());

  /// Last day included in the range.
  DateTime get lastDay => DateTime(end.year, end.month, end.day - 1);

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  /// Short label, e.g. "8 Des 2026", "Des 2026" or "1 Des – 15 Des 2026".
  String get label {
    final isOneDay = DateRange.day(start) == this;
    if (isOneDay) return DateFormat('d MMM yyyy', 'id_ID').format(start);
    if (DateRange.month(start) == this) {
      return DateFormat('MMMM yyyy', 'id_ID').format(start);
    }
    final f = DateFormat('d MMM yyyy', 'id_ID');
    return '${f.format(start)} – ${f.format(lastDay)}';
  }

  @override
  List<Object?> get props => [start, end];
}
