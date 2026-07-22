import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/pending_approval_model.dart';
import '../models/user_model.dart';
import '../models/user_role.dart';
import '../repositories/pending_approval_repository.dart';
import '../services/auth_service.dart';
import '../services/user_repository.dart';

enum AuthStatus {
  initializing, // app just started, waiting on the first authStateChanges event
  unauthenticated, // no Firebase user -> show LoginScreen
  unprovisioned, // Firebase user exists but has no users/{uid} Firestore doc -> blocked
  ready, // Firebase user + Firestore profile both loaded -> show the app
}

/// Field-level permission scopes, mirroring applyPermissions() in the legacy
/// index.html: general form/table inputs vs. the manager-only leader notes box.
enum FieldScope { generalData, leaderNotes }

/// Single source of truth for "who is signed in, what role do they have, and
/// what are they allowed to edit right now" — the global RBAC guard every
/// screen consults instead of re-deriving permission logic locally.
class SessionProvider extends ChangeNotifier {
  final AuthService _authService;
  final UserRepository _userRepository;
  final PendingApprovalRepository _pendingApprovalRepository;

  SessionProvider({
    AuthService? authService,
    UserRepository? userRepository,
    PendingApprovalRepository? pendingApprovalRepository,
  })  : _authService = authService ?? AuthService(),
        _userRepository = userRepository ?? UserRepository(),
        _pendingApprovalRepository = pendingApprovalRepository ?? PendingApprovalRepository() {
    _authSub = _authService.authStateChanges.listen(_onAuthChanged);
  }

  late final StreamSubscription<User?> _authSub;
  StreamSubscription<UserModel?>? _profileSub;
  StreamSubscription<List<UserModel>>? _teamSub;

  AuthStatus _status = AuthStatus.initializing;
  UserModel? _profile; // the signed-in user's own profile
  UserModel? _viewingProfile; // null = viewing self; set = manager viewing an advisor
  List<UserModel> _team = const [];
  String? _errorMessage;
  bool _isSigningIn = false;

  AuthStatus get status => _status;
  UserModel? get profile => _profile;
  List<UserModel> get team => _team;
  String? get errorMessage => _errorMessage;
  bool get isSigningIn => _isSigningIn;

  /// The profile currently being displayed — self by default, or the advisor
  /// a manager has switched into via the team-view dropdown.
  UserModel? get viewingProfile => _viewingProfile ?? _profile;

  /// The uid whose Firestore subcollections (prospects/policies/planner/matrix)
  /// data providers in later phases should read and write.
  String? get effectiveUid => viewingProfile?.uid;

  bool get isViewingOther => _profile != null && _viewingProfile != null && _viewingProfile!.uid != _profile!.uid;

  UserRole? get role => _profile?.role;

  /// The raw Firebase Auth uid, available even in AuthStatus.unprovisioned
  /// (before a users/{uid} profile exists) — NotProvisionedScreen needs this
  /// to look up the caller's own pending_approvals request.
  String? get firebaseUid => _authService.currentUser?.uid;

  Future<void> _onAuthChanged(User? firebaseUser) async {
    await _profileSub?.cancel();
    await _teamSub?.cancel();
    _teamSub = null;

    if (firebaseUser == null) {
      _profile = null;
      _viewingProfile = null;
      _team = const [];
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    _profileSub = _userRepository.watchProfile(firebaseUser.uid).listen((profile) {
      _profile = profile;
      // Note: deliberately NOT resetting _viewingProfile here — this callback
      // re-fires on every change to the signed-in user's own profile doc
      // (e.g. updatedAt bumps), and would otherwise silently kick a manager
      // out of "viewing an advisor" mode for unrelated reasons.
      _status = profile == null ? AuthStatus.unprovisioned : AuthStatus.ready;

      _teamSub?.cancel();
      _teamSub = null;
      if (profile != null && profile.role.isManager) {
        _teamSub = _userRepository.watchTeam(profile.uid).listen((team) {
          _team = team;
          notifyListeners();
        }, onError: (Object error) {
          debugPrint('SessionProvider: team stream error for ${profile.uid}: $error');
        });
      } else {
        _team = const [];
      }

      notifyListeners();
    }, onError: (Object error) {
      // A rules-rejected read here (as opposed to a simply-missing doc, which
      // watchProfile reports as a null value, not a stream error) means the
      // signed-in Firebase Auth user's own uid failed `isOwner(uid)` on
      // `users/{uid}` — should be unreachable, but surface it loudly instead
      // of leaving the caller on the splash spinner forever.
      debugPrint('SessionProvider: profile stream error for ${firebaseUser.uid}: $error');
      _errorMessage = 'Failed to load your profile: $error';
      notifyListeners();
    });
  }

  Future<bool> signIn({required String email, required String password}) async {
    _isSigningIn = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _authService.signIn(email: email, password: password);
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isSigningIn = false;
      notifyListeners();
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    try {
      await _authService.sendPasswordReset(email);
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  /// Self-service registration: creates the Firebase Auth account, then
  /// either provisions access immediately or queues it for review depending
  /// on [requestedRole]:
  ///  - advisor: self-provisions the `users/{uid}` profile directly (no
  ///    manager assigned yet) — the router sees a ready profile right away
  ///    and sends the user straight into the app.
  ///  - manager: creates a `pending_approvals/{uid}` request instead — the
  ///    router's unprovisioned gate sends the user to NotProvisionedScreen
  ///    until an admin approves it from AdminDashboardScreen.
  Future<bool> register({
    required String email,
    required String password,
    required String username,
    required String agencyId,
    required UserRole requestedRole,
  }) async {
    _isSigningIn = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final uid = await _authService.registerWithEmailAndPassword(email: email, password: password);
      if (requestedRole == UserRole.advisor) {
        await _userRepository.provisionUser(UserModel(
          uid: uid,
          email: email.trim(),
          username: username,
          agencyId: agencyId,
          role: UserRole.advisor,
        ));
      } else {
        await _pendingApprovalRepository.submit(PendingApprovalModel(
          uid: uid,
          email: email.trim(),
          username: username,
          requestedRole: requestedRole.value,
          agencyId: agencyId,
        ));
      }
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isSigningIn = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _viewingProfile = null;
    _errorMessage = null;
    await _authService.signOut();
  }

  /// Manager switches the "TEAM VIEW" dropdown. Pass null to return to "My Planner".
  void switchViewTo(UserModel? advisor) {
    if (_profile == null || !_profile!.role.isManager) return;
    _viewingProfile = advisor;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Mirrors applyPermissions() exactly:
  /// - admin: read-only everywhere.
  /// - advisor: can edit their own general data, never the leader notes.
  /// - manager viewing self: can edit everything.
  /// - manager viewing an advisor: read-only on general data, can still edit leader notes.
  bool canEdit(FieldScope scope) {
    final r = role;
    if (r == null) return false;
    if (r.isAdmin) return false;

    if (scope == FieldScope.leaderNotes) {
      return r.isManager; // manager only, whether viewing self or a team member
    }

    // FieldScope.generalData
    if (r.isAdvisor) return true;
    if (r.isManager) return !isViewingOther;
    return false;
  }

  @override
  void dispose() {
    _authSub.cancel();
    _profileSub?.cancel();
    _teamSub?.cancel();
    super.dispose();
  }
}
