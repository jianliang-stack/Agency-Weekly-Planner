import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/dashboard_settings_model.dart';
import '../models/engagement_model.dart';
import '../models/follow_up_model.dart';
import '../models/matrix_model.dart';
import '../models/meeting_log_model.dart';
import '../models/planner_model.dart';
import '../models/policy_model.dart';
import '../models/prospect_model.dart';
import '../repositories/dashboard_settings_repository.dart';
import '../repositories/engagement_repository.dart';
import '../repositories/follow_up_repository.dart';
import '../repositories/matrix_repository.dart';
import '../repositories/meeting_log_repository.dart';
import '../repositories/planner_repository.dart';
import '../repositories/policy_repository.dart';
import '../repositories/prospect_repository.dart';
import '../utils/week_utils.dart';

/// Central data store for whichever user's workspace is currently in view
/// (the signed-in user, or the advisor a manager has switched into) — the
/// Flutter/Firestore equivalent of the original's single `appData` object.
///
/// Bound to a uid via [bindUid], called from a ChangeNotifierProxyProvider
/// whenever SessionProvider.effectiveUid changes (login, or a manager
/// switching the "TEAM VIEW" dropdown). All Firestore access for the 4
/// module screens goes through this provider.
class WorkspaceProvider extends ChangeNotifier {
  final ProspectRepository _prospectRepo;
  final PolicyRepository _policyRepo;
  final FollowUpRepository _followUpRepo;
  final PlannerRepository _plannerRepo;
  final MatrixRepository _matrixRepo;
  final DashboardSettingsRepository _settingsRepo;
  final EngagementRepository _engagementRepo;
  final MeetingLogRepository _meetingLogRepo;

  WorkspaceProvider({
    ProspectRepository? prospectRepo,
    PolicyRepository? policyRepo,
    FollowUpRepository? followUpRepo,
    PlannerRepository? plannerRepo,
    MatrixRepository? matrixRepo,
    DashboardSettingsRepository? settingsRepo,
    EngagementRepository? engagementRepo,
    MeetingLogRepository? meetingLogRepo,
  })  : _prospectRepo = prospectRepo ?? ProspectRepository(),
        _policyRepo = policyRepo ?? PolicyRepository(),
        _followUpRepo = followUpRepo ?? FollowUpRepository(),
        _plannerRepo = plannerRepo ?? PlannerRepository(),
        _matrixRepo = matrixRepo ?? MatrixRepository(),
        _settingsRepo = settingsRepo ?? DashboardSettingsRepository(),
        _engagementRepo = engagementRepo ?? EngagementRepository(),
        _meetingLogRepo = meetingLogRepo ?? MeetingLogRepository();

  String? _uid;
  String? get currentUid => _uid;

  /// The matrix has no week-navigation UI in the original app — it always
  /// reflects the current ISO week, fixed for the provider's lifetime.
  final String matrixWeekId = currentWeekId();
  String plannerWeekId = currentWeekId();
  String plannerDay = 'Mon';

  /// Fixed "today" week, independent of [plannerWeekId] — AdvisorDashboardScreen's
  /// "Today's Schedule" checklist must always reflect today regardless of
  /// whatever week/day the Daily Schedule Planner screen has navigated to.
  final String todayWeekId = currentWeekId();

  List<ProspectModel> prospects = const [];
  List<PolicyModel> policies = const [];
  List<FollowUpModel> followUps = const [];
  List<MeetingLogModel> meetingLogs = const [];
  PlannerWeekModel plannerWeek = PlannerWeekModel.empty(currentWeekId());
  PlannerWeekModel todayPlannerWeek = PlannerWeekModel.empty(currentWeekId());
  MatrixWeekModel matrixWeek = MatrixWeekModel.empty(currentWeekId());
  DashboardSettingsModel settings = const DashboardSettingsModel();
  EngagementModel engagement = const EngagementModel();

  bool isLoading = true;
  String? errorMessage;

  StreamSubscription? _prospectsSub;
  StreamSubscription? _policiesSub;
  StreamSubscription? _followUpsSub;
  StreamSubscription? _meetingLogsSub;
  StreamSubscription? _plannerSub;
  StreamSubscription? _todayPlannerSub;
  StreamSubscription? _matrixSub;
  StreamSubscription? _settingsSub;
  StreamSubscription? _engagementSub;

  /// Guards against evaluating the daily check-in streak against the
  /// default/placeholder EngagementModel() before the real Firestore
  /// document has actually loaded — doing so would silently stomp a real
  /// multi-day streak back down to 1. Reset per uid bind; set the first
  /// (and only the first) time [_engagementSub] delivers real data.
  bool _dailyCheckInEvaluated = false;

  /// Total FYC actually achieved — derived by summing policies, matching
  /// renderPolicies() in the original, unless an explicit override is set.
  double get actualFyc => settings.actualFycOverride ?? policies.fold<double>(0, (sum, p) => sum + p.fyc);

  void bindUid(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _resubscribeAll();
  }

  void _resubscribeAll() {
    _cancelAll();
    _dailyCheckInEvaluated = false;
    final uid = _uid;
    if (uid == null) {
      prospects = const [];
      policies = const [];
      followUps = const [];
      meetingLogs = const [];
      engagement = const EngagementModel();
      todayPlannerWeek = PlannerWeekModel.empty(todayWeekId);
      isLoading = false;
      notifyListeners();
      return;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    _prospectsSub = _prospectRepo.watchAll(uid).listen((v) {
      prospects = v;
      notifyListeners();
    }, onError: _onStreamError);

    _policiesSub = _policyRepo.watchAll(uid).listen((v) {
      policies = v;
      notifyListeners();
    }, onError: _onStreamError);

    _followUpsSub = _followUpRepo.watchAll(uid).listen((v) {
      followUps = v;
      notifyListeners();
    }, onError: _onStreamError);

    _meetingLogsSub = _meetingLogRepo.watchRecent(uid).listen((v) {
      meetingLogs = v;
      notifyListeners();
    }, onError: _onStreamError);

    _settingsSub = _settingsRepo.watch(uid).listen((v) {
      settings = v;
      isLoading = false;
      notifyListeners();
    }, onError: _onStreamError);

    _engagementSub = _engagementRepo.watch(uid).listen((v) {
      engagement = v;
      notifyListeners();
      // Only the first snapshot per uid bind reflects "the real saved
      // state" — later snapshots include our own optimistic writes (e.g.
      // from _evaluateDailyCheckIn's own save), so re-running the check-in
      // logic against those would be redundant at best.
      if (!_dailyCheckInEvaluated) {
        _dailyCheckInEvaluated = true;
        _evaluateDailyCheckIn();
      }
    }, onError: _onStreamError);

    _subscribePlanner();
    _subscribeTodayPlanner();
    _subscribeMatrix();
  }

  void _subscribePlanner() {
    _plannerSub?.cancel();
    final uid = _uid;
    if (uid == null) return;
    _plannerSub = _plannerRepo.watchWeek(uid, plannerWeekId).listen((v) {
      plannerWeek = v;
      notifyListeners();
    }, onError: _onStreamError);
  }

  void _subscribeTodayPlanner() {
    _todayPlannerSub?.cancel();
    final uid = _uid;
    if (uid == null) return;
    _todayPlannerSub = _plannerRepo.watchWeek(uid, todayWeekId).listen((v) {
      todayPlannerWeek = v;
      notifyListeners();
    }, onError: _onStreamError);
  }

  void _subscribeMatrix() {
    _matrixSub?.cancel();
    final uid = _uid;
    if (uid == null) return;
    _matrixSub = _matrixRepo.watchWeek(uid, matrixWeekId).listen((v) {
      matrixWeek = v;
      notifyListeners();
    }, onError: _onStreamError);
  }

  void _onStreamError(Object error) {
    errorMessage = 'Failed to load data: $error';
    isLoading = false;
    notifyListeners();
  }

  void changePlannerWeek(String weekId) {
    if (weekId == plannerWeekId) return;
    plannerWeekId = weekId;
    plannerWeek = PlannerWeekModel.empty(weekId);
    notifyListeners();
    _subscribePlanner();
  }

  void setPlannerDay(String day) {
    plannerDay = day;
    notifyListeners();
  }

  /// Backs the Month grid view — fetches an arbitrary week's data once
  /// (no live subscription) so the calendar can show activity counts for
  /// weeks other than the one currently bound to [plannerWeek].
  Future<PlannerWeekModel> fetchPlannerWeek(String weekId) => _plannerRepo.fetchWeek(_requireUid, weekId);

  /// Backs the Monthly Dashboard's activity heatmap — fetches an arbitrary
  /// week's matrix data once (no live subscription), same rationale as
  /// [fetchPlannerWeek].
  Future<MatrixWeekModel> fetchMatrixWeek(String weekId) => _matrixRepo.fetchWeek(_requireUid, weekId);

  String get _requireUid {
    final uid = _uid;
    if (uid == null) throw StateError('No active workspace user — cannot write data.');
    return uid;
  }

  // --- Project 100 ---
  Future<void> addProspect(ProspectModel prospect) => _prospectRepo.add(_requireUid, prospect);
  Future<void> deleteProspect(String id) => _prospectRepo.delete(_requireUid, id);
  Future<void> setProspectStage(String id, String stage) => _prospectRepo.setStage(_requireUid, id, stage);
  Future<void> setProspectFavorite(String id, bool favorite) => _prospectRepo.setFavorite(_requireUid, id, favorite);

  /// Advances a prospect one step through the New Lead -> Contacted ->
  /// Qualified -> Proposal Sent -> Converted funnel. No-op once Converted
  /// or if the prospect can't be found in the currently-loaded list.
  Future<void> advanceProspectStage(String id) {
    ProspectModel? prospect;
    for (final p in prospects) {
      if (p.id == id) {
        prospect = p;
        break;
      }
    }
    if (prospect == null) return Future.value();
    final idx = ProspectModel.stages.indexOf(prospect.stage);
    final nextIdx = (idx < 0 ? 0 : idx) + 1;
    if (nextIdx >= ProspectModel.stages.length) return Future.value();
    return setProspectStage(id, ProspectModel.stages[nextIdx]);
  }

  // --- Monthly Policies ---
  Future<void> addPolicy(PolicyModel policy) => _policyRepo.add(_requireUid, policy);
  Future<void> deletePolicy(String id) => _policyRepo.delete(_requireUid, id);

  // --- Follow Ups ---
  Future<void> addFollowUp(FollowUpModel followUp) => _followUpRepo.add(_requireUid, followUp);
  Future<void> setFollowUpResolved(String id, bool resolved) =>
      _followUpRepo.setResolved(_requireUid, id, resolved);
  Future<void> deleteFollowUp(String id) => _followUpRepo.delete(_requireUid, id);

  // --- Daily Schedule Planner ---
  /// Saves all 17 hour-slots for one day in a single write, mirroring the
  /// original's "Save & Report" button (which persisted the whole day's
  /// fields at once rather than on every keystroke).
  Future<void> savePlannerDay(String day, List<PlannerSlot> slots) async {
    plannerWeek = PlannerWeekModel(weekId: plannerWeek.weekId, days: {...plannerWeek.days, day: slots});
    notifyListeners(); // optimistic UI update; Firestore listener will reconcile
    await _plannerRepo.saveWeek(_requireUid, plannerWeek);
  }

  // --- Weekly Matrix ---
  Future<void> saveMatrixCount(String activityId, String day, int count) async {
    matrixWeek = matrixWeek.copyWithCount(activityId, day, count);
    notifyListeners();
    await _matrixRepo.saveWeek(_requireUid, matrixWeek);
  }

  /// Persists a full local edit pass over the matrix grid in one write,
  /// instead of one Firestore write per keystroke like the original's
  /// oninput-driven appData mutation would translate to literally.
  Future<void> saveMatrixEntries(Map<String, Map<String, int>> entries) async {
    matrixWeek = MatrixWeekModel(weekId: matrixWeek.weekId, entries: entries, leaderNotes: matrixWeek.leaderNotes);
    notifyListeners();
    await _matrixRepo.saveWeek(_requireUid, matrixWeek);
  }

  Future<void> saveLeaderNotes(String notes) async {
    matrixWeek = matrixWeek.copyWithLeaderNotes(notes);
    notifyListeners();
    await _matrixRepo.saveWeek(_requireUid, matrixWeek);
  }

  // --- Monthly Dashboard settings ---
  Future<void> saveDashboardSettings(DashboardSettingsModel newSettings) async {
    settings = newSettings;
    notifyListeners();
    await _settingsRepo.save(_requireUid, newSettings);
  }

  // --- Advisor Dashboard: Today's Schedule checklist ---
  /// Toggles one slot's completion state on [todayPlannerWeek] — deliberately
  /// separate from [savePlannerDay] since that method targets whatever
  /// week/day the Daily Schedule Planner has navigated to, which may not be
  /// today.
  Future<void> toggleTodayScheduleItem(String day, int index, bool done) async {
    final slots = List<PlannerSlot>.from(todayPlannerWeek.days[day] ?? const []);
    if (index >= slots.length) return;
    slots[index] = slots[index].copyWith(done: done);
    final updated = PlannerWeekModel(weekId: todayWeekId, days: {...todayPlannerWeek.days, day: slots});
    todayPlannerWeek = updated;
    notifyListeners();
    await _plannerRepo.saveWeek(_requireUid, updated);
  }

  // --- Advisor Dashboard: engagement streak + MDRT target tier ---
  /// Bumps the daily check-in streak at most once per calendar day.
  /// Auto-invoked from the `_engagementSub` listener above the moment the
  /// real EngagementModel loads — deliberately NOT called from the UI layer,
  /// since evaluating this against the placeholder `EngagementModel()`
  /// default (before Firestore's first snapshot arrives) would read a real
  /// multi-day streak as "never checked in" and reset it to 1.
  Future<void> _evaluateDailyCheckIn() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final last = engagement.lastCheckInDate;
    if (last != null && last.year == today.year && last.month == today.month && last.day == today.day) {
      return; // already checked in today
    }
    final lastDateOnly = last == null ? null : DateTime(last.year, last.month, last.day);
    final isConsecutiveDay = lastDateOnly != null && today.difference(lastDateOnly).inDays == 1;
    final newStreak = isConsecutiveDay ? engagement.currentStreak + 1 : 1;
    final updated = engagement.copyWith(
      currentStreak: newStreak,
      longestStreak: newStreak > engagement.longestStreak ? newStreak : engagement.longestStreak,
      lastCheckInDate: today,
    );
    engagement = updated;
    notifyListeners();
    await _engagementRepo.save(_requireUid, updated);
  }

  Future<void> setMdrtTargetTier(String tierId) async {
    final updated = engagement.copyWith(targetTierId: tierId);
    engagement = updated;
    notifyListeners();
    await _engagementRepo.save(_requireUid, updated);
  }

  // --- Advisor Dashboard: meeting check-in log ---
  Future<void> logMeeting(MeetingLogModel log) => _meetingLogRepo.add(_requireUid, log);
  Future<void> deleteMeetingLog(String id) => _meetingLogRepo.delete(_requireUid, id);

  void _cancelAll() {
    _prospectsSub?.cancel();
    _policiesSub?.cancel();
    _followUpsSub?.cancel();
    _meetingLogsSub?.cancel();
    _plannerSub?.cancel();
    _todayPlannerSub?.cancel();
    _matrixSub?.cancel();
    _settingsSub?.cancel();
    _engagementSub?.cancel();
  }

  @override
  void dispose() {
    _cancelAll();
    super.dispose();
  }
}
