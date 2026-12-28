import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/features/notifications/domain/models/airing_schedule.dart';
import 'package:shonenx/features/notifications/data/airing_data_repository.dart';
import 'package:shonenx/features/tracking/engine/trackers/mal/mal_metadata.dart';

class MALAiringRepository implements AiringDataRepository {
  final HTTP _http;

  MALAiringRepository(this._http);

  @override
  Future<List<AiringSchedule>> getAiringSchedule(String mediaId) async {
    final id = int.tryParse(mediaId);
    if (id == null) return [];

    try {
      final response = await _http.get(
        'https://api.myanimelist.net/v2/anime/$id',
        queryParameters: {'fields': 'broadcast,start_date,status,num_episodes'},
        headers: {'X-MAL-CLIENT-ID': MalMetadata.defaultClientId},
        cacheDuration: const Duration(hours: 1),
      );

      final json = response.json;
      if (json['error'] != null ||
          json['status'] != 'currently_airing' ||
          json['broadcast'] is! Map) {
        return [];
      }

      final broadcast = json['broadcast'] as Map;
      final dayString = broadcast['day_of_the_week']
          ?.toString()
          .toLowerCase()
          .trim();
      final timeString = broadcast['start_time']?.toString().trim();

      final Map<String, int> weekdayMap = {
        'monday': DateTime.monday,
        'tuesday': DateTime.tuesday,
        'wednesday': DateTime.wednesday,
        'thursday': DateTime.thursday,
        'friday': DateTime.friday,
        'saturday': DateTime.saturday,
        'sunday': DateTime.sunday,
      };

      final targetWeekday = weekdayMap[dayString];
      if (targetWeekday != null &&
          timeString != null &&
          timeString.contains(':')) {
        final parts = timeString.split(':');
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);

        if (hour != null && minute != null) {
          final nowUtc = DateTime.now().toUtc();
          final nowJst = nowUtc.add(const Duration(hours: 9));

          // All wall-clock arithmetic is done in UTC so the result does not
          // depend on the device's timezone, then converted to an instant.
          final jstWall = DateTime.utc(
            nowJst.year,
            nowJst.month,
            nowJst.day,
            hour,
            minute,
          );

          var daysDiff = targetWeekday - nowJst.weekday;
          if (daysDiff < 0 || (daysDiff == 0 && nowJst.isAfter(jstWall))) {
            daysDiff += 7;
          }

          final firstAiringJst = jstWall.add(Duration(days: daysDiff));

          final startDateStr = json['start_date'] as String?;
          final startDate = startDateStr != null
              ? _parseDateOnly(startDateStr)
              : null;
          if (startDate != null) {
            final firstDiffDays = firstAiringJst
                .difference(startDate)
                .inDays;
            if (firstDiffDays >= 0) {
              final episodes = json['num_episodes'] as int?;
              final firstEpisode = (firstDiffDays / 7).floor() + 1;
              final schedules = <AiringSchedule>[];
              // MAL only exposes the weekly broadcast slot, so project the
              // next 12 episodes for entire-season subscriptions.
              for (var k = 0; k < 12; k++) {
                final episode = firstEpisode + k;
                if (episodes != null && episode > episodes) break;
                final airingJst = firstAiringJst.add(Duration(days: 7 * k));
                final airingAt = airingJst.subtract(const Duration(hours: 9));
                schedules.add(
                  AiringSchedule(episode: episode, airingAt: airingAt),
                );
              }
              if (schedules.isNotEmpty) return schedules;
            }
          }
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  /// Parses MAL's `YYYY-MM-DD` start date as UTC midnight without letting the
  /// device timezone shift the day.
  static DateTime? _parseDateOnly(String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value.trim());
    if (match == null) return null;
    final year = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final day = int.tryParse(match.group(3)!);
    if (year == null || month == null || day == null) return null;
    return DateTime.utc(year, month, day);
  }
}
