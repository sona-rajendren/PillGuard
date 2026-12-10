import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pillguard/api.dart';
import 'package:pillguard/data.dart';
import 'package:pillguard/demo_store.dart';
import 'package:pillguard/main.dart';

void main() {
  test(
    'prescription changes preserve completed history and reach all roles',
    () {
      final store = DemoStore(clock: () => DateTime(2026, 11, 18, 12));
      final rx = store.request('doctor', 'POST', '/prescriptions', {
        'patientId': DemoStore.patientId,
        'drugs': [
          {
            'name': 'Sample A',
            'dose': '1 unit',
            'times': ['16:00', '18:00'],
          },
        ],
      })['prescription'];
      List<Json> rows(String role) =>
          records(store.request(role, 'GET', '/doses/today'))
              .where((d) => d['prescriptionId'] == rx['_id'])
              .toList();
      expect(rows('patient'), hasLength(2));
      final first = rows('patient').first['_id'];
      store.request('patient', 'POST', '/doses/$first/confirm');
      expect(rows('caregiver').first['status'], 'taken');
      store.request('doctor', 'PUT', "/prescriptions/${rx['_id']}", {
        'status': 'completed',
      });
      expect(rows('patient').map((d) => d['status']), ['taken']);
      expect(
        () => store.request('caregiver', 'POST', '/prescriptions', {}),
        throwsA(isA<ApiException>()),
      );
    },
  );

  testWidgets(
    'a patient records a dose and reading, then a caregiver reviews the alert',
    (tester) async {
      tester.view.physicalSize = const Size(400, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const PillGuardApp());
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.widgetWithText(OutlinedButton, 'Patient'));
      expect(find.text('1 of 3 taken'), findsOneWidget);
      await tap(find.widgetWithText(OutlinedButton, 'Mark taken').last);
      expect(find.text('2 of 3 taken'), findsOneWidget);
      await tap(find.text('Vitals'));
      await tap(find.text('Record a reading'));
      await tester.enterText(find.byType(TextField).last, '320');
      await tap(find.text('Save reading'));
      expect(find.text('320 mg/dL'), findsOneWidget);
      await tap(find.byTooltip('Sign out'));
      await tap(find.widgetWithText(OutlinedButton, 'Caregiver'));
      expect(find.text('Attend'), findsOneWidget);
      await tap(find.text('Alerts'));
      expect(find.textContaining('320 mg/dL'), findsOneWidget);
      await tap(find.text('Acknowledge').first);
      expect(find.textContaining('320 mg/dL'), findsNothing);
      await tap(find.text('Patients'));
      await tap(find.text('Ramesh Kumar'));
      await tap(find.text('Care plan'));
      expect(find.text('Metformin · 500 mg'), findsOneWidget);
      expect(find.text('New prescription'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await Api.logout();
    },
  );

  testWidgets('a doctor can issue a prescription from the patient care plan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const PillGuardApp());
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.widgetWithText(OutlinedButton, 'Doctor'));
    await tap(find.text('Ramesh Kumar'));
    await tap(find.text('Care plan'));
    await tap(find.text('New prescription'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Medicine name'),
      'Sample medicine',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Prescribed dose'),
      '1 unit',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Daily times'),
      '23:59',
    );
    await tap(find.text('Save prescription'));
    expect(find.text('Sample medicine · 1 unit'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await Api.logout();
  });
}
