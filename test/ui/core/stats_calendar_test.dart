import "package:ciyue/core/localization_delegates.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/stats_calendar.dart";
import "package:ciyue/viewModels/stats_view_model.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _FakeStatsViewModel extends StatsViewModel<int> {
  @override
  Future<List<int>> fetchData() async => const [];

  @override
  Future<Map<DateTime, int>>? fetchCounts() async => const {};

  @override
  DateTime getCreatedAt(int item) => DateTime.utc(2024);
}

Future<void> _pumpCalendar(WidgetTester tester, Locale locale) async {
  final viewModel = _FakeStatsViewModel();
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
        const FallbackMaterialLocalizationsDelegate(),
        const FallbackWidgetsLocalizationsDelegate(),
        const FallbackCupertinoLocalizationsDelegate(),
      ],
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 700,
            height: 600,
            child: StatsCalendar(viewModel: viewModel),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectWeekdayOrder(
  WidgetTester tester,
  List<String> labels, {
  bool rtl = false,
}) {
  final positions = [
    for (final label in labels) tester.getTopLeft(find.text(label)).dx,
  ];
  for (var i = 1; i < positions.length; i++) {
    final matcher = rtl
        ? lessThan(positions[i - 1])
        : greaterThan(positions[i - 1]);
    expect(
      positions[i],
      matcher,
      reason: "Expected ${labels[i]} after ${labels[i - 1]} in $labels",
    );
  }
}

void main() {
  final cases =
      <({String name, Locale locale, List<String> expected, bool rtl})>[
        (
          name: "English starts on Sunday",
          locale: const Locale("en"),
          expected: const ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"],
          rtl: false,
        ),
        (
          name: "Russian starts on Monday",
          locale: const Locale("ru"),
          expected: const ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"],
          rtl: false,
        ),
        (
          name: "Simplified Chinese starts on Monday",
          locale: const Locale("zh"),
          expected: const ["周一", "周二", "周三", "周四", "周五", "周六", "周日"],
          rtl: false,
        ),
        (
          name: "Traditional Chinese starts on Sunday",
          locale: const Locale("zh", "TW"),
          expected: const ["週日", "週一", "週二", "週三", "週四", "週五", "週六"],
          rtl: false,
        ),
        (
          name: "Persian starts on Saturday",
          locale: const Locale("fa"),
          expected: const ["ش", "ی", "د", "س", "چ", "پ", "ج"],
          rtl: true,
        ),
        (
          name: "Seal script uses its own weekday glyphs",
          locale: const Locale.fromSubtags(
            languageCode: "zh",
            scriptCode: "Seal",
          ),
          expected: const [
            "𽏠𽀀",
            "𽏠𿡐",
            "𽏠𽁦",
            "𽏠𿭰",
            "𽏠𿭹",
            "𽏠𿭻",
            "𽏠𾋳",
          ],
          rtl: false,
        ),
      ];

  for (final testCase in cases) {
    testWidgets("StatsCalendar ${testCase.name}", (tester) async {
      await _pumpCalendar(tester, testCase.locale);
      _expectWeekdayOrder(tester, testCase.expected, rtl: testCase.rtl);
    });
  }
}
