import 'dart:async';
import 'dart:math';

import 'package:get/get.dart';
import 'package:tronclass/auth/auth_controller.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/data/service/tronclass.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/engine/tron_local_asset_server.dart';
import 'package:tronclass/routes.dart';

/// 统一主外壳控制器：严格绑定当前 `AppOrg + ChangkeClient` 账号。
/// 当未登录时不发任何网络请求；切换账号或重新登录后自动清空旧状态并拉取新数据。
class FullShellController extends GetxController {
  FullShellController({
    TronFullApiService? api,
    bool Function()? isLoggedInProvider,
  }) : api = api ?? TronFullApiService(),
       _isLoggedInProvider =
           isLoggedInProvider ?? (() => ChangkeClient.instance.isLoggedIn);

  final TronFullApiService api;
  final bool Function() _isLoggedInProvider;

  final tabIndex = 0.obs;
  final isLoggedIn = false.obs;
  final ongoingRollcallCount = 0.obs;
  final greeting = '你好'.obs;

  final isLoadingHome = false.obs;
  final isLoadingCourses = false.obs;
  final isLoadingNotifications = false.obs;
  final authExpired = false.obs;
  final homeError = ''.obs;
  final coursesError = ''.obs;
  final notificationsError = ''.obs;

  final profile = Rxn<TronUserProfile>();
  final avatarVersion = 0.obs;
  final recentCourses = <TronCourse>[].obs;
  final todos = <TronTodoItem>[].obs;
  final orgBulletins = <TronBulletin>[].obs;

  final allCourses = <TronCourse>[].obs;
  final academicYears = <TronTermOption>[].obs;
  final semesters = <TronTermOption>[].obs;
  final courseKeyword = ''.obs;
  final courseStatusFilter = 'all'.obs;
  final selectedAcademicYearId = RxnInt();
  final selectedSemesterId = RxnInt();

  final notifications = <TronNotificationItem>[].obs;
  final unreadCount = 0.obs;
  final notificationCategory = 'all'.obs;

  String _boundAccountKey = '';
  int _syncGeneration = 0;

  bool _isStale(int gen, String expectedKey) =>
      gen != _syncGeneration || currentAccountKey != expectedKey;

  String get currentAccountKey =>
      '${AppOrg.current.orgKey}|${ChangkeClient.instance.username}';

  String get orgName => AppOrg.current.orgName;

  String get loginMethodLabel {
    if (Get.isRegistered<AuthController>()) {
      return Get.find<AuthController>().loginMethodLabel.value;
    }
    return '';
  }

  String get displayName {
    final p = profile.value;
    if (p != null && p.name.isNotEmpty) return p.name;
    if (Get.isRegistered<AuthController>()) {
      final label = Get.find<AuthController>().accountLabel.value;
      if (label.isNotEmpty) return label;
    }
    final user = ChangkeClient.instance.username;
    return user.isNotEmpty ? user : '未登录';
  }

  List<TronCourse> get filteredCourses {
    final kw = courseKeyword.value.trim().toLowerCase();
    final status = courseStatusFilter.value;
    return allCourses.where((c) {
      if (status != 'all' && !c.matchesStatus(status)) return false;
      if (kw.isEmpty) return true;
      return c.name.toLowerCase().contains(kw) ||
          c.courseCode.toLowerCase().contains(kw) ||
          c.instructorsText.toLowerCase().contains(kw);
    }).toList();
  }

  List<TronNotificationItem> get filteredNotifications {
    final cat = notificationCategory.value;
    if (cat == 'all') return notifications;
    return notifications.where((n) => n.categoryLabel == cat).toList();
  }

  @override
  void onInit() {
    super.onInit();
    _updateGreeting();
    ensureSyncedWithCurrentAccount(forceReload: true);
  }

  void _updateGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 6 && hour < 12) {
      greeting.value = '早上好，今天也是充满活力的一天！';
    } else if (hour >= 12 && hour < 18) {
      greeting.value = '下午好，保持充实的一天！';
    } else if (hour >= 18 && hour < 24) {
      greeting.value = '晚上好，放松一下吧！';
    } else {
      greeting.value = '夜深了，请注意休息';
    }
  }

  void _syncAuthController() {
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : Get.put(AuthController());
    auth.refreshState();
    isLoggedIn.value = _isLoggedInProvider();
  }

  /// 检查当前活跃账号是否发生变化；未登录时不发起网络请求；变化则清空旧状态并重建会话。
  Future<void> ensureSyncedWithCurrentAccount({
    bool forceReload = false,
  }) async {
    _updateGreeting();
    _syncAuthController();
    if (!isLoggedIn.value) {
      _clearAccountState();
      _boundAccountKey = '';
      return;
    }

    final key = currentAccountKey;
    final switched = _boundAccountKey != key;
    if (!switched && !forceReload) return;

    if (switched) {
      _clearAccountState();
      _boundAccountKey = key;
      TronLocalAssetServer.instance.invalidateAccountSession();
    }

    await Future.wait([
      loadHome(),
      loadCourses(),
      loadFilters(),
    ]);
    await loadNotifications();
  }

  Future<bool> ensureLoggedIn() async {
    _syncAuthController();
    if (isLoggedIn.value) return true;
    final result = await Get.toNamed(AppRoute.loginPage);
    _syncAuthController();
    if (result == true || isLoggedIn.value) {
      await ensureSyncedWithCurrentAccount(forceReload: true);
    }
    return isLoggedIn.value;
  }

  Future<void> openLogin() async {
    final result = await Get.toNamed(AppRoute.loginPage);
    _syncAuthController();
    if (result == true || isLoggedIn.value) {
      await ensureSyncedWithCurrentAccount(forceReload: true);
    }
  }

  Future<void> openAccountManager() async {
    await Get.toNamed(AppRoute.accountManagerPage);
    _syncAuthController();
    await ensureSyncedWithCurrentAccount(forceReload: true);
  }

  Future<void> logoutCurrent() async {
    if (Get.isRegistered<AuthController>()) {
      Get.find<AuthController>().logout();
    } else {
      ChangkeClient.instance.logout();
    }
    TronLocalAssetServer.instance.invalidateAccountSession();
    await ensureSyncedWithCurrentAccount(forceReload: true);
  }

  void _clearAccountState() {
    _syncGeneration++;
    isLoadingHome.value = false;
    isLoadingCourses.value = false;
    isLoadingNotifications.value = false;
    authExpired.value = false;
    homeError.value = '';
    coursesError.value = '';
    notificationsError.value = '';
    ongoingRollcallCount.value = 0;
    profile.value = null;
    recentCourses.clear();
    todos.clear();
    orgBulletins.clear();
    allCourses.clear();
    academicYears.clear();
    semesters.clear();
    notifications.clear();
    unreadCount.value = 0;
    courseKeyword.value = '';
    courseStatusFilter.value = 'all';
    selectedAcademicYearId.value = null;
    selectedSemesterId.value = null;
  }

  Future<void> loadHome() async {
    if (!isLoggedIn.value) return;
    final gen = _syncGeneration;
    final expectedKey = currentAccountKey;
    isLoadingHome.value = true;
    homeError.value = '';
    authExpired.value = false;
    try {
      final results = await Future.wait<dynamic>([
        api.getProfile().then<TronUserProfile?>((v) => v).catchError((e) {
          if (e is TronClassAuthExpiredException) throw e;
          return null;
        }),
        api.getRecentlyVisitedCourses().catchError((_) => <TronCourse>[]),
        api.getTodos().catchError((e) {
          if (e is TronClassAuthExpiredException) throw e;
          return <TronTodoItem>[];
        }),
        api.getOrgBulletins().catchError((_) => <TronBulletin>[]),
        api.getOngoingRollcallCount().catchError((_) => 0),
      ]);
      if (_isStale(gen, expectedKey)) return;

      final p = results[0] as TronUserProfile?;
      if (p != null) {
        profile.value = p;
        TronLocalAssetServer.instance.setActiveProfile(p);
      }
      recentCourses.assignAll(results[1] as List<TronCourse>);
      todos.assignAll(results[2] as List<TronTodoItem>);
      orgBulletins.assignAll(results[3] as List<TronBulletin>);
      ongoingRollcallCount.value = results[4] as int;
    } on TronClassAuthExpiredException {
      if (_isStale(gen, expectedKey)) return;
      authExpired.value = true;
      homeError.value = '当前账号登录已过期，请切换账号或重新登录';
    } catch (e) {
      if (_isStale(gen, expectedKey)) return;
      homeError.value = '加载首页数据失败：$e';
    } finally {
      if (!_isStale(gen, expectedKey)) {
        isLoadingHome.value = false;
      }
    }
  }

  Future<void> recordCourseVisit(TronCourse course) async {
    if (course.id <= 0) return;
    final gen = _syncGeneration;
    final expectedKey = currentAccountKey;
    final existingIds = recentCourses.map((e) => e.id).toList();
    final updated = <TronCourse>[
      course,
      ...recentCourses.where((e) => e.id != course.id),
    ];
    recentCourses.assignAll(updated);

    if (!isLoggedIn.value) return;
    final ok = await api.recordCourseVisit(
      course.id,
      existingCourseIds: existingIds,
    );
    if (_isStale(gen, expectedKey)) return;
    if (ok) {
      try {
        final serverList = await api.getRecentlyVisitedCourses();
        if (_isStale(gen, expectedKey)) return;
        if (serverList.isNotEmpty) {
          recentCourses.assignAll(serverList);
        }
      } catch (_) {}
    }
  }

  Future<void> loadFilters() async {
    if (!isLoggedIn.value) return;
    final gen = _syncGeneration;
    final expectedKey = currentAccountKey;
    try {
      final results = await Future.wait([
        api.getAcademicYears(),
        api.getSemesters(),
      ]);
      if (_isStale(gen, expectedKey)) return;
      academicYears.assignAll(results[0]);
      semesters.assignAll(results[1]);
    } catch (_) {}
  }

  Future<void> loadCourses() async {
    if (!isLoggedIn.value) return;
    final gen = _syncGeneration;
    final expectedKey = currentAccountKey;
    isLoadingCourses.value = true;
    coursesError.value = '';
    try {
      final list = await api.getMyCourses(
        academicYearIds: selectedAcademicYearId.value != null
            ? [selectedAcademicYearId.value!]
            : null,
        semesterIds: selectedSemesterId.value != null
            ? [selectedSemesterId.value!]
            : null,
      );
      if (_isStale(gen, expectedKey)) return;
      allCourses.assignAll(list);
    } on TronClassAuthExpiredException {
      if (_isStale(gen, expectedKey)) return;
      authExpired.value = true;
      coursesError.value = '当前账号登录已过期，请重新登录';
    } catch (e) {
      if (_isStale(gen, expectedKey)) return;
      coursesError.value = '加载课程失败：$e';
    } finally {
      if (!_isStale(gen, expectedKey)) {
        isLoadingCourses.value = false;
      }
    }
  }

  String get _readIdsKey => 'notification_read_ids_$currentAccountKey';

  String get _readAllBeforeKey =>
      'notification_read_all_before_$currentAccountKey';

  Set<String> _loadLocalReadIds() {
    try {
      final raw = networkCacheStorage.read(_readIdsKey);
      if (raw is List) {
        return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  void _saveLocalReadIds(Set<String> ids) {
    try {
      final list = ids.toList();
      final trimmed = list.length > 300
          ? list.sublist(list.length - 300)
          : list;
      networkCacheStorage.write(_readIdsKey, trimmed);
    } catch (_) {}
  }

  int _loadReadAllBeforeMs() {
    try {
      final raw = networkCacheStorage.read(_readAllBeforeKey);
      if (raw is num) return raw.toInt();
      if (raw is String) return int.tryParse(raw) ?? 0;
    } catch (_) {}
    return 0;
  }

  void _saveReadAllBeforeMs(int tsMs) {
    try {
      networkCacheStorage.write(_readAllBeforeKey, tsMs);
    } catch (_) {}
  }

  bool _isLocallyRead(
    TronNotificationItem item,
    Set<String> readIds,
    int readAllBeforeMs,
  ) {
    if (item.isRead) return true;
    if (readIds.contains(item.id)) return true;
    if (readAllBeforeMs > 0) {
      final createdMs = item.createdAt?.millisecondsSinceEpoch;
      if (createdMs == null || createdMs <= readAllBeforeMs) {
        return true;
      }
    }
    return false;
  }

  Future<void> loadNotifications() async {
    if (!isLoggedIn.value) return;
    final gen = _syncGeneration;
    final expectedKey = currentAccountKey;
    final userId = profile.value?.id;
    if (userId == null || userId <= 0) {
      try {
        final p = await api.getProfile();
        if (_isStale(gen, expectedKey)) return;
        profile.value = p;
        TronLocalAssetServer.instance.setActiveProfile(p);
      } on TronClassAuthExpiredException {
        if (_isStale(gen, expectedKey)) return;
        authExpired.value = true;
        return;
      } catch (_) {
        return;
      }
    }

    final uid = profile.value?.id ?? 0;
    if (uid <= 0) return;

    isLoadingNotifications.value = true;
    notificationsError.value = '';
    try {
      final results = await Future.wait<dynamic>([
        api.getNotifications(userId: uid, limit: 30, offset: 0),
        api.getUnreadNotificationCount(uid),
      ]);
      if (_isStale(gen, expectedKey)) return;
      final rawList = results[0] as List<TronNotificationItem>;
      final serverUnread = results[1] as int;
      final readIds = _loadLocalReadIds();
      final readAllBeforeMs = _loadReadAllBeforeMs();

      final normalizedList = rawList
          .map(
            (n) => _isLocallyRead(n, readIds, readAllBeforeMs) && !n.isRead
                ? n.copyWith(isRead: true)
                : n,
          )
          .toList();
      final localUnreadInList =
          normalizedList.where((n) => !n.isRead).length;

      notifications.assignAll(normalizedList);
      if (readAllBeforeMs > 0) {
        unreadCount.value = localUnreadInList;
      } else {
        final locallyMarkedCount = rawList
            .where((n) => !n.isRead && readIds.contains(n.id))
            .length;
        unreadCount.value = max(0, serverUnread - locallyMarkedCount);
      }
    } on TronClassAuthExpiredException {
      if (_isStale(gen, expectedKey)) return;
      authExpired.value = true;
      notificationsError.value = '当前账号登录已过期，请重新登录';
    } catch (e) {
      if (_isStale(gen, expectedKey)) return;
      notificationsError.value = '加载通知失败：$e';
    } finally {
      if (!_isStale(gen, expectedKey)) {
        isLoadingNotifications.value = false;
      }
    }
  }

  Future<void> markNotificationRead(TronNotificationItem item) async {
    if (!isLoggedIn.value) return;
    final readIds = _loadLocalReadIds();
    final newlyAdded = readIds.add(item.id);
    if (newlyAdded) {
      _saveLocalReadIds(readIds);
    }

    final idx = notifications.indexWhere((n) => n.id == item.id);
    if (idx != -1 && !notifications[idx].isRead) {
      notifications[idx] = notifications[idx].copyWith(isRead: true);
      unreadCount.value = (unreadCount.value - 1).clamp(0, 9999);
    }

    final uid = profile.value?.id ?? 0;
    if (uid > 0 && item.id.trim().isNotEmpty) {
      unawaited(
        api.markNotificationItemRead(uid, item.id).catchError((_) => false),
      );
    }
  }

  Future<void> markAllNotificationsRead() async {
    if (!isLoggedIn.value) return;
    var maxItemMs = 0;
    for (final item in notifications) {
      final ms = item.createdAt?.millisecondsSinceEpoch ?? 0;
      if (ms > maxItemMs) maxItemMs = ms;
    }
    final nowMs = max(DateTime.now().millisecondsSinceEpoch, maxItemMs);
    _saveReadAllBeforeMs(nowMs);

    if (notifications.any((n) => !n.isRead)) {
      notifications.assignAll(
        notifications.map((n) => n.isRead ? n : n.copyWith(isRead: true)),
      );
    }
    unreadCount.value = 0;

    final uid = profile.value?.id ?? 0;
    if (uid > 0) {
      unawaited(api.markNotificationsRead(uid).catchError((_) => false));
    }
  }
}
