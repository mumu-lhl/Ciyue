import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/e_ink.dart";
import "package:ciyue/viewModels/stats_view_model.dart";
// table_calendar still uses package:flutter/material.dart, so its Material
// ancestor must come from the legacy library.
// ignore: deprecated_member_use
import "package:flutter/material.dart" as flutter_material;
import "package:material_ui/material_ui.dart";
import "package:table_calendar/table_calendar.dart";

String _shortWeekday(AppLocalizations locale, int weekday) => switch (weekday) {
  DateTime.monday => locale.weekdayShortMon,
  DateTime.tuesday => locale.weekdayShortTue,
  DateTime.wednesday => locale.weekdayShortWed,
  DateTime.thursday => locale.weekdayShortThu,
  DateTime.friday => locale.weekdayShortFri,
  DateTime.saturday => locale.weekdayShortSat,
  DateTime.sunday => locale.weekdayShortSun,
  _ => "",
};

/// Converts Material's first-day index (0 = Sunday) to TableCalendar's
/// Monday-based enum.
StartingDayOfWeek _startingDayOfWeek(int firstDayOfWeekIndex) =>
    StartingDayOfWeek.values[((firstDayOfWeekIndex % 7) + 6) % 7];

class StatsCalendar extends StatelessWidget {
  final StatsViewModel viewModel;
  const StatsCalendar({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final startingDayOfWeek = _startingDayOfWeek(
      MaterialLocalizations.of(context).firstDayOfWeekIndex,
    );
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
        if (viewModel.isLoading) {
          return const Center(child: EInkAwareSpinner());
        }

        Widget? dayBuilder(context, day, focusedDay) {
          final wordCount = viewModel.getEventsForDay(day).first;
          if (wordCount > 0) {
            final color = Theme.of(context).colorScheme.primary;
            final opacity = (wordCount / viewModel.maxItemsInFocusedMonth)
                .clamp(0.1, 1.0);
            return AnimatedContainer(
              duration: motionDuration(const Duration(milliseconds: 300)),
              decoration: BoxDecoration(
                color: color.withAlpha((255 * opacity).toInt()),
                shape: BoxShape.circle,
              ),
              margin: const EdgeInsets.all(6.0),
              child: Center(
                child: Text(
                  "${day.day}",
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ),
            );
          }
          return null;
        }

        return flutter_material.Material(
          type: flutter_material.MaterialType.transparency,
          child: TableCalendar(
            firstDay: DateTime.utc(2024, 8, 15),
            lastDay: DateTime.utc(2077, 12, 31),
            focusedDay: viewModel.focusedDay,
            startingDayOfWeek: startingDayOfWeek,
            eventLoader: (day) {
              final events = viewModel.getEventsForDay(day);
              return events.where((event) => event > 0).toList();
            },
            onPageChanged: viewModel.onPageChanged,
            availableCalendarFormats: {CalendarFormat.month: locale.month},
            daysOfWeekStyle: DaysOfWeekStyle(
              dowTextFormatter: (date, _) =>
                  _shortWeekday(locale, date.weekday),
            ),
            calendarStyle: const CalendarStyle(
              todayDecoration: BoxDecoration(),
              defaultTextStyle: TextStyle(fontWeight: FontWeight.bold),
              weekendTextStyle: TextStyle(fontWeight: FontWeight.bold),
            ),
            calendarBuilders: CalendarBuilders(
              todayBuilder: dayBuilder,
              defaultBuilder: dayBuilder,
              markerBuilder: (context, day, events) {
                if (events.isEmpty) return null;

                return Positioned(
                  right: 1,
                  bottom: 1,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 12,
                      minHeight: 12,
                    ),
                    child: Text(
                      "${events.first}",
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSecondary,
                        fontSize: 11,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              },
              headerTitleBuilder: (context, day) {
                return GestureDetector(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: day,
                      firstDate: DateTime.utc(2024, 8, 15),
                      lastDate: DateTime.utc(2077, 12, 31),
                      initialDatePickerMode: DatePickerMode.year,
                    );
                    viewModel.onDatePicked(picked);
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "${day.year} - ${day.month}",
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.secondary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          "${viewModel.itemsInFocusedMonth}",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSecondary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
