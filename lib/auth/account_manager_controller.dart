import 'package:get/get.dart';

import 'package:tronclass/auth/web_login_credential.dart';
import 'package:tronclass/auth/auth_controller.dart';
import 'package:tronclass/auth/generic_login.dart';
import 'package:tronclass/auth/public_login.dart';
import 'package:tronclass/auth/saved_account_storage.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/data/service/tronclass.dart';
import 'package:tronclass/full/engine/tron_local_asset_server.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/routes.dart';

class AccountManagerController extends GetxController {
  static bool _isSwitching = false;

  final accounts = <SavedAccount>[].obs;
  final isProcessing = false.obs;
  final currentUsername = ''.obs;
  final currentOrgKey = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadAccounts();
    refreshCurrentUser();
  }

  void loadAccounts() {
    accounts.assignAll(SavedAccountStorage.loadAccounts());
    refreshCurrentUser();
  }

  void refreshCurrentUser() {
    final stored = getStorage.read<String>(GetStorageKeys.lastLoginUsername);
    currentUsername.value = stored ?? '';
    currentOrgKey.value = AppOrg.current.orgKey;
  }

  bool isCurrentAccount(SavedAccount account) =>
      account.username == currentUsername.value &&
      account.org.orgKey == currentOrgKey.value;

  /// 这个账号还留着会话没有——留着才能直接切过去。
  bool hasSession(SavedAccount account) => ChangkeClient.hasStoredSession(
    username: account.username,
    org: account.org,
  );

  /// 可复用的会话切换逻辑：探活成功后激活目标账号并同步全局状态。
  static Future<bool> switchAccountSession(SavedAccount account) async {
    if (_isSwitching) {
      toastFailure0('正在切换账号，请稍候');
      return false;
    }
    _isSwitching = true;
    try {
      final client = ChangkeClient.getInstance(
        username: account.username,
        org: account.org,
        activate: false,
      );
      if (!client.isLoggedIn) {
        toastFailure0('这个账号还没有登录过，先登录一次');
        return false;
      }

      final profile = await TronClassService.probeSession(
        client.dio,
        apiUrl: account.org.apiUrl,
      );
      if (profile == null) {
        toastFailure0('登录已过期，需要重新登录');
        return false;
      }

      await AppOrg.setCurrent(account.org);
      ChangkeClient.activate(username: account.username, org: account.org);
      TronLocalAssetServer.instance.invalidateAccountSession();
      await getStorage.write(GetStorageKeys.lastLoginUsername, account.username);
      await getStorage.write(GetStorageKeys.isCleanWebSession, true);
      if (Get.isRegistered<AuthController>()) {
        Get.find<AuthController>().refreshState();
      }
      if (Get.isRegistered<FullShellController>()) {
        Get.find<FullShellController>().ensureSyncedWithCurrentAccount(
          forceReload: true,
        );
      }
      final name = profile['name'];
      toastSuccess0(
        '已切换到 ${name is String && name.isNotEmpty ? name : account.username}',
      );
      return true;
    } catch (e) {
      toastFailure0('切换失败：$e');
      return false;
    } finally {
      _isSwitching = false;
    }
  }

  /// 直接切过去：登录态本来就存着，能用就不用重登。
  /// 会话过期了就照实说，让用户自己决定要不要重新登录。
  Future<void> switchToAccount(SavedAccount account) async {
    if (isProcessing.value) return;
    isProcessing.value = true;
    try {
      final ok = await switchAccountSession(account);
      if (!ok) return;
      refreshCurrentUser();
      Get.back(result: true);
    } finally {
      isProcessing.value = false;
    }
  }

  /// 退出当前账号：只清掉这套会话，账号本身还在列表里。
  void logoutCurrent() {
    if (Get.isRegistered<AuthController>()) {
      Get.find<AuthController>().logout();
    } else {
      ChangkeClient.instance.logout();
    }
    loadAccounts();
    toastSuccess0('已退出当前账号');
  }

  Future<void> deleteAccount(SavedAccount account) async {
    final deletingCurrent = isCurrentAccount(account);
    await SavedAccountStorage.removeAccount(
      username: account.username,
      org: account.org,
    );
    await ChangkeClient.removeAccountData(
      username: account.username,
      org: account.org,
    );
    if (deletingCurrent) {
      await getStorage.remove(GetStorageKeys.lastLoginUsername);
      await getStorage.write(GetStorageKeys.isCleanWebSession, true);
      if (Get.isRegistered<AuthController>()) {
        Get.find<AuthController>().refreshState();
      }
    }
    loadAccounts();
  }

  Future<void> loginWithAccount(SavedAccount account) async {
    isProcessing.value = true;
    final password = SavedAccountStorage.decryptPassword(account);
    isProcessing.value = false;

    // 当初怎么登进来的，就还怎么登：网页登录的账号回认证页去登，
    // 存过的账号密码带过去，落到那张快速填充卡片上。
    if (account.loginMethod == LoginMethod.webView) {
      final ok = await GenericLogin.run(
        account.org,
        credential: WebLoginCredential(
          username: account.username,
          password: password ?? '',
        ),
      );
      refreshCurrentUser();
      if (ok) Get.back(result: true);
      return;
    }

    // 非桂电公有云直登学校：有已保存密码则直接走 PublicLogin，避免误进桂电 CAS 通道
    if (account.org.supportsPasswordLogin &&
        account.org.apiUrl != AppOrg.guet.apiUrl &&
        password != null &&
        password.isNotEmpty) {
      final ok = await PublicLogin.run(
        account.org,
        credential: WebLoginCredential(
          username: account.username,
          password: password,
        ),
      );
      refreshCurrentUser();
      if (ok) Get.back(result: true);
      return;
    }

    final args = {
      'username': account.username,
      if (password != null && password.isNotEmpty) 'password': password,
    };

    final result = await Get.toNamed(AppRoute.loginPage, arguments: args);
    refreshCurrentUser();
    if (result == true) {
      Get.back(result: true);
    }
  }
}
