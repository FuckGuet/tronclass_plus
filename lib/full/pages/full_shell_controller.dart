import 'package:get/get.dart';
import 'package:tronclass/auth/auth_controller.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/data/service/tronclass.dart';
import 'package:tronclass/full/data/tron_full_api_service.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/engine/tron_local_asset_server.dart';

/// 完整功能外壳控制器：严格绑定当前 `AppOrg + ChangkeClient` 账号。
/// 当用户在 `tronclass_plus` 切换账号后再次进入或返回完整功能，会自动清空旧状态并重新拉取。
class FullShellController extends GetxController {
  FullShellController({TronFullApiService? api})
    : api = api ?? TronFullApiService();

  final TronFullApiService api;

  final tabIndex = 0.obs;
  final isLoadingHome = false.obs;
  final isLoadingCourses = false.obs;
  final isLoadingNotifications = false.obs;
  final authExpired = false.obs;
  final homeError = ''.obs;
  final coursesError = ''.obs;
  final notificationsError = ''.obs;

  final profile = Rxn<TronUserProfile>();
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

  String get currentAccountKey =>
      '${AppOrg.current.orgKey}|${ChangkeClient.instance.username}';

  String get orgName => AppOrg.current.orgName;

  String get displayName {
    final p = profile.value;
    if (p != null && p.name.isNotEmpty) return p.name;
    if (Get.isRegistered<AuthController>()) {
      final label = Get.find<AuthController>().accountLabel.value;
      if (label.isNotEmpty) return label;
    }
    return ChangkeClient.instance.username;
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
    ensureSyncedWithCurrentAccount(forceReload: true);
  }

  /// 检查当前活跃账号是否发生变化；若变化则彻底清空旧账号数据并重建会话状态。
  Future<void> ensureSyncedWithCurrentAccount({bool forceReload = false}) async {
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

  void _clearAccountState() {
    authExpired.value = false;
    homeError.value = '';
    coursesError.value = '';
    notificationsError.value = '';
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
      ]);

      final p = results[0] as TronUserProfile?;
      if (p != null) {
        profile.value = p;
        TronLocalAssetServer.instance.setActiveProfile(p);
      }
      recentCourses.assignAll(results[1] as List<TronCourse>);
      todos.assignAll(results[2] as List<TronTodoItem>);
      orgBulletins.assignAll(results[3] as List<TronBulletin>);
    } on TronClassAuthExpiredException {
      authExpired.value = true;
      homeError.value = '当前账号登录已过期，请返回切换或重新登录';
    } catch (e) {
      homeError.value = '加载首页数据失败：$e';
    } finally {
      isLoadingHome.value = false;
    }
  }

  Future<void> loadFilters() async {
    try {
      final results = await Future.wait([
        api.getAcademicYears(),
        api.getSemesters(),
      ]);
      academicYears.assignAll(results[0]);
      semesters.assignAll(results[1]);
    } catch (_) {}
  }

  Future<void> loadCourses() async {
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
      allCourses.assignAll(list);
    } on TronClassAuthExpiredException {
      authExpired.value = true;
      coursesError.value = '当前账号登录已过期，请重新登录';
    } catch (e) {
      coursesError.value = '加载课程失败：$e';
    } finally {
      isLoadingCourses.value = false;
    }
  }

  Future<void> loadNotifications() async {
    final userId = profile.value?.id;
    if (userId == null || userId <= 0) {
      try {
        final p = await api.getProfile();
        profile.value = p;
        TronLocalAssetServer.instance.setActiveProfile(p);
      } on TronClassAuthExpiredException {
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
      notifications.assignAll(results[0] as List<TronNotificationItem>);
      unreadCount.value = results[1] as int;
    } on TronClassAuthExpiredException {
      authExpired.value = true;
      notificationsError.value = '当前账号登录已过期，请重新登录';
    } catch (e) {
      notificationsError.value = '加载通知失败：$e';
    } finally {
      isLoadingNotifications.value = false;
    }
  }

  Future<void> markAllNotificationsRead() async {
    final uid = profile.value?.id ?? 0;
    if (uid <= 0) return;
    final ok = await api.markNotificationsRead(uid);
    if (ok) {
      unreadCount.value = 0;
      await loadNotifications();
    }
  }
}
