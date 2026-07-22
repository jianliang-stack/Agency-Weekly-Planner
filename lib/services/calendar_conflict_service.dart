import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as gcal;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../models/planner_model.dart';

/// ============================================================================
/// GOOGLE CALENDAR INTEGRATION
/// ============================================================================
///
/// Live read-only integration: [GoogleCalendarConnection] handles Google
/// sign-in and fetching today's events; [TimeBlockConflictChecker] cross-checks
/// them against the app's own `plannerWeeks` slots. [MockCalendarAvailabilityProvider]
/// is kept for local demoing without a real Google account connected.
///
/// ---- One-time setup required before "Connect Google Calendar" works ----
///
/// 1. Google Cloud Console (console.cloud.google.com), same project as (or a
///    new project linked to) this Firebase project:
///      - APIs & Services > Library > enable "Google Calendar API".
///      - APIs & Services > OAuth consent screen > configure as "External"
///        (or "Internal" if every advisor is on the same Google Workspace
///        domain) — no enterprise/Workspace API tier is required for
///        read-only calendar access; the standard free Cloud Console tier
///        covers this.
///      - APIs & Services > Credentials > Create Credentials > OAuth client
///        ID > Application type "Web application" — add this app's serving
///        origin(s) (e.g. http://localhost:PORT for local dev, and your
///        production domain) to "Authorized JavaScript origins".
///
/// 2. Paste the resulting Client ID into BOTH of these (both are required for
///    Flutter web's google_sign_in plugin):
///      - [kGoogleOAuthClientId] below.
///      - The `google-signin-client_id` meta tag in web/index.html.
///
/// 3. Scope requested is `CalendarApi.calendarReadonlyScope`
///    (`https://www.googleapis.com/auth/calendar.readonly`) only — this app
///    only ever reads busy/free time and event titles, never creates or
///    modifies anything on the advisor's calendar.
///
/// Until step 2 is done, `GoogleSignIn.signIn()` will fail — AdvisorDashboardScreen
/// surfaces that as a SnackBar rather than crashing, so the rest of the
/// dashboard stays usable.

/// PASTE YOUR OAUTH CLIENT ID HERE (see setup steps above).
const String kGoogleOAuthClientId =
    'REPLACE_ME.apps.googleusercontent.com';

/// One externally-busy interval, provider-agnostic (works for the mock and
/// real Google Calendar events alike).
class CalendarBusySlot {
  final DateTime start;
  final DateTime end;
  final String title;
  const CalendarBusySlot({required this.start, required this.end, required this.title});
}

abstract class CalendarAvailabilityProvider {
  /// Returns every busy interval overlapping [rangeStart, rangeEnd).
  Future<List<CalendarBusySlot>> fetchBusySlots({required DateTime rangeStart, required DateTime rangeEnd});
}

/// In-memory provider for local development/demoing the conflict banner
/// without a connected Google account. Seed it with whatever busy windows
/// you want to simulate.
class MockCalendarAvailabilityProvider implements CalendarAvailabilityProvider {
  final List<CalendarBusySlot> seedEvents;
  const MockCalendarAvailabilityProvider({this.seedEvents = const []});

  @override
  Future<List<CalendarBusySlot>> fetchBusySlots({required DateTime rangeStart, required DateTime rangeEnd}) async {
    return seedEvents.where((e) => e.start.isBefore(rangeEnd) && e.end.isAfter(rangeStart)).toList();
  }
}

/// A detected overlap between an internal Daily Schedule slot and an
/// external calendar event.
class ScheduleConflict {
  final PlannerSlot internalSlot;
  final CalendarBusySlot externalEvent;
  const ScheduleConflict({required this.internalSlot, required this.externalEvent});
}

/// Cross-checks the app's own `plannerWeeks` slots against an injected
/// [CalendarAvailabilityProvider] for one calendar day.
class TimeBlockConflictChecker {
  final CalendarAvailabilityProvider provider;
  const TimeBlockConflictChecker(this.provider);

  Future<List<ScheduleConflict>> findConflicts({
    required DateTime day,
    required List<PlannerSlot> internalSlots,
  }) async {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final busySlots = await provider.fetchBusySlots(rangeStart: dayStart, rangeEnd: dayEnd);
    if (busySlots.isEmpty) return const [];

    final conflicts = <ScheduleConflict>[];
    for (final slot in internalSlots) {
      if (slot.isEmpty) continue;
      final range = hourSlotRange(day, slot.hour);
      if (range == null) continue;
      for (final event in busySlots) {
        // Standard half-open interval overlap test.
        if (range.$1.isBefore(event.end) && event.start.isBefore(range.$2)) {
          conflicts.add(ScheduleConflict(internalSlot: slot, externalEvent: event));
        }
      }
    }
    return conflicts;
  }

  /// Parses a kPlannerHours-style label ("08:00 AM") into a one-hour
  /// (start, end) range on [day]. Returns null for anything unparsable
  /// rather than throwing — a malformed hour label should just be skipped,
  /// not take down the whole conflict check. Public: AdvisorDashboardScreen
  /// reuses it to test each schedule row against fetched events directly.
  static (DateTime, DateTime)? hourSlotRange(DateTime day, String hourLabel) {
    try {
      final parsed = DateFormat('hh:mm a').parseLoose(hourLabel);
      final start = DateTime(day.year, day.month, day.day, parsed.hour, parsed.minute);
      return (start, start.add(const Duration(hours: 1)));
    } catch (_) {
      return null;
    }
  }
}

/// Owns the advisor's Google sign-in session and today's fetched events.
/// Implements [CalendarAvailabilityProvider] so it plugs straight into
/// [TimeBlockConflictChecker] once connected. Registered as a top-level
/// ChangeNotifierProvider in main.dart so both the Today's Schedule
/// checklist and the Meeting Check-In conflict banner share one connection.
class GoogleCalendarConnection extends ChangeNotifier implements CalendarAvailabilityProvider {
  GoogleCalendarConnection()
      : _googleSignIn = GoogleSignIn(
          clientId: kGoogleOAuthClientId,
          scopes: [gcal.CalendarApi.calendarReadonlyScope],
        );

  final GoogleSignIn _googleSignIn;
  GoogleSignInAccount? _account;
  List<CalendarBusySlot> _todayEvents = const [];
  bool _isLoading = false;
  String? _error;

  bool get isConnected => _account != null;
  String? get connectedEmail => _account?.email;
  List<CalendarBusySlot> get todayEvents => _todayEvents;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> connect() async {
    _error = null;
    try {
      final account = await _googleSignIn.signIn();
      _account = account;
      notifyListeners();
      if (account != null) await refreshToday();
    } catch (e) {
      _error = 'Could not connect Google Calendar: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> disconnect() async {
    await _googleSignIn.signOut();
    _account = null;
    _todayEvents = const [];
    _error = null;
    notifyListeners();
  }

  Future<void> refreshToday() async {
    if (_account == null) return;
    _isLoading = true;
    notifyListeners();
    try {
      final now = DateTime.now();
      _todayEvents = await fetchBusySlots(
        rangeStart: DateTime(now.year, now.month, now.day),
        rangeEnd: DateTime(now.year, now.month, now.day).add(const Duration(days: 1)),
      );
      _error = null;
    } catch (e) {
      _error = 'Failed to load today\'s events: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  Future<List<CalendarBusySlot>> fetchBusySlots({required DateTime rangeStart, required DateTime rangeEnd}) async {
    final account = _account;
    if (account == null) return const [];
    final authHeaders = await account.authHeaders;
    final client = _GoogleAuthClient(authHeaders);
    try {
      final api = gcal.CalendarApi(client);
      final events = await api.events.list(
        'primary',
        timeMin: rangeStart.toUtc(),
        timeMax: rangeEnd.toUtc(),
        singleEvents: true,
        orderBy: 'startTime',
      );
      return [
        for (final e in events.items ?? const <gcal.Event>[])
          if (e.start?.dateTime != null && e.end?.dateTime != null)
            CalendarBusySlot(
              start: e.start!.dateTime!.toLocal(),
              end: e.end!.dateTime!.toLocal(),
              title: e.summary ?? '(No title)',
            ),
      ];
    } finally {
      client.close();
    }
  }
}

/// Attaches GoogleSignIn's OAuth headers to every request — the `googleapis`
/// client classes need a plain http.Client, not a raw headers map.
class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();
  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
