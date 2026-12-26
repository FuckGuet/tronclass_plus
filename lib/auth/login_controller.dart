import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:tronclass/auth/auth_controller.dart';
import 'package:tronclass/auth/generic_login.dart';
import 'package:tronclass/auth/saved_account_storage.dart';
import 'package:tronclass/auth/web_login_credential.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/data/service/login.dart';
import 'package:tronclass/data/service/tronclass.dart';

enum _Verification { sms, web }

class LoginController extends GetxController {
  LoginController({this.initialUsername, this.initialPassword});

  final formKey = GlobalKey<FormState>();
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();

  final isSubmitting = false.obs;
  final passwordVisible = false.obs;
  final passwordErrorCount = 0.obs;
  final suppressPasswordError = true.obs;
  final isFirstLoginAttempt = true.obs;

  final String? initialUsername;
  final String? initialPassword;

  @override
  void onInit() {
    super.onInit();
    final savedUsername =
        initialUsername ??
        getStorage.read<String>(GetStorageKeys.lastLoginUsername);
    if (savedUsername?.isNotEmpty ?? false) {
      usernameController.text = savedUsername!;
    }
    final prefPassword = initialPassword;
    if (prefPassword?.isNotEmpty ?? false) {
      passwordController.text = prefPassword!;
    }
  }

  Future<void> submit() async {
    if (!(formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (isSubmitting.value) {
      return;
    }
    isSubmitting.value = true;

    final username = usernameController.text.trim();
    final password = passwordController.text;
    // 先使用非激活实例完成认证，成功后再原子切换当前学校和活跃账号
    final client = ChangkeClient.getInstance(
      username: username,
      org: AppOrg.guet,
      activate: false,
    );

    var retries = isFirstLoginAttempt.value ? 2 : 0;
    isFirstLoginAttempt.value = false;
    var smsVerified = false;

    Future<void> loginInBrowser() async {
      final success = await GenericLogin.run(
        AppOrg.guet,
        credential: WebLoginCredential(username: username, password: password),
      );
      if (success == true && !isClosed) Get.back(result: true);
    }

    try {
      while (true) {
        try {
          await client.login(
            username: username,
            password: password,
            captchaRequester: _showCaptchaDialog,
          );
          break;
        } on CaptchaCancelledException {
          return;
        } on RequireLoginVerificationCodeException {
          if (!smsVerified) {
            final choice = await _showVerificationCodeDialog(
              casDio: client.casDio,
              username: username,
            );
            if (choice == null || isClosed) return;
            if (choice == _Verification.sms) {
              smsVerified = true;
              retries = 0;
              continue;
            }
            await loginInBrowser();
            return;
          }
          if (await _offerWebLogin()) await loginInBrowser();
          return;
        } on UnsupportedCasPageException {
          if (await _offerWebLogin()) await loginInBrowser();
          return;
        } on LogonFailedException catch (e) {
          if (!e.retryable || retries == 0) rethrow;
          retries--;
        } on DioException catch (e) {
          final transient = e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.sendTimeout;
          if (!transient || retries == 0 || e.response?.statusCode == 401) {
            rethrow;
          }
          retries--;
        }
      }

      final displayName = await _fetchDisplayName(client);
      await AppOrg.setCurrent(AppOrg.guet);
      ChangkeClient.activate(username: username, org: AppOrg.guet);
      await SavedAccountStorage.upsertAccount(
        username: username,
        password: password,
        displayName: displayName,
        org: AppOrg.guet,
        loginMethod: LoginMethod.password,
      );
      await getStorage.write(GetStorageKeys.lastLoginUsername, username);
      await getStorage.write(GetStorageKeys.isCleanWebSession, true);
      Get.find<AuthController>().refreshState();

      passwordErrorCount.value = 0;
      suppressPasswordError.value = true;

      toastSuccess0('登录成功');
      if (!isClosed) Get.back(result: true);
    } catch (e) {
      _handleLoginError(e);
    } finally {
      if (!isClosed) isSubmitting.value = false;
    }
  }

  Future<bool> _offerWebLogin() async {
    final result = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('需要网页验证'),
        content: const Text('当前认证页面无法直接完成登录，请改用网页验证。'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('改用网页登录'),
          ),
        ],
      ),
    );
    return result == true && !isClosed;
  }

  /// 取一次姓名，给账号列表用。拿不到不影响登录。
  Future<String?> _fetchDisplayName(ChangkeClient client) async {
    try {
      final profile = await TronClassService.getProfile(
        client.dio,
        apiUrl: AppOrg.guet.apiUrl,
      );
      final name = profile['name'];
      return name is String && name.isNotEmpty ? name : null;
    } catch (_) {
      return null;
    }
  }

  void togglePasswordVisibility() {
    passwordVisible.value = !passwordVisible.value;
  }

  Future<String> _showCaptchaDialog(Uint8List image) async {
    final controller = TextEditingController();

    final result = await Get.dialog<String>(
      AlertDialog(
        title: const Text('请输入验证码'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.memory(image, width: 160, height: 80, fit: BoxFit.contain),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(hintText: '验证码'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back<String>(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: controller.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
      barrierDismissible: false,
    );

    controller.dispose();
    return result ?? '';
  }

  @override
  void onClose() {
    usernameController.dispose();
    passwordController.dispose();
    super.onClose();
  }

  void _handleLoginError(Object error) {
    final message = error.toString();
    final isPasswordError =
        message.contains('密码有误') || message.contains('密码错误');

    if (isPasswordError) {
      passwordErrorCount.value++;
      if (suppressPasswordError.value && passwordErrorCount.value <= 3) {
        toastFailure0('登录过程发生错误，请核对密码并重试');
      } else {
        suppressPasswordError.value = false;
        toastFailure0('登录失败，请检查密码并重试');
      }
      return;
    }

    toastFailure(message: '登录失败', error: error);
  }

  Future<_Verification?> _showVerificationCodeDialog({
    required Dio casDio,
    required String username,
  }) async {
    final codeController = TextEditingController();
    Timer? countdownTimer;
    int? countdown;
    String? maskedMobile;
    bool sending = false;
    bool verifying = false;

    void stopTimer() {
      countdownTimer?.cancel();
      countdownTimer = null;
    }

    final result = await Get.dialog<_Verification>(
      StatefulBuilder(
        builder: (context, setState) {
          Future<void> startCountdown(int seconds) async {
            stopTimer();
            setState(() {
              countdown = seconds;
            });
            countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
              setState(() {
                if (countdown != null && countdown! > 1) {
                  countdown = countdown! - 1;
                } else {
                  countdown = null;
                  stopTimer();
                }
              });
            });
          }

          Future<void> sendCode() async {
            if (sending) return;
            setState(() {
              sending = true;
            });
            try {
              final resp = await LoginService.sendDynamicCode(
                dio: casDio,
                username: username,
              );
              if (!context.mounted || !sending) return;
              maskedMobile = resp.mobile;
              final seconds = resp.codeTime ?? 120;
              await startCountdown(seconds);
              final message = resp.returnMessage ?? '验证码已发送';
              toastSuccess0(message);
            } catch (e) {
              if (!context.mounted || !sending) return;
              toastFailure(message: '发送验证码失败', error: e);
            } finally {
              if (context.mounted) {
                setState(() => sending = false);
              }
            }
          }

          Future<void> verifyCode() async {
            if (verifying) return;
            final code = codeController.text.trim();
            if (code.isEmpty) {
              toastFailure0('请输入验证码');
              return;
            }
            setState(() {
              verifying = true;
            });
            try {
              final resp = await LoginService.reAuthCheck(
                dio: casDio,
                code: code,
              );
              if (!context.mounted || !verifying) return;
              if (resp.code == 'reAuth_success') {
                toastSuccess0('验证成功');
                Get.back(result: _Verification.sms);
              } else {
                toastFailure0(resp.msg ?? '验证失败，请重试');
              }
            } catch (e) {
              if (!context.mounted || !verifying) return;
              toastFailure(message: '验证失败', error: e);
            } finally {
              if (context.mounted) {
                setState(() => verifying = false);
              }
            }
          }

          return AlertDialog(
            title: const Text('短信验证'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('智慧校园要求短信二次验证，请先发送验证码并输入完成验证。验证通过后将自动申请信任本设备，减少重复验证。'),
                if (maskedMobile != null) ...[
                  const SizedBox(height: 8),
                  Text('验证码已发送到：$maskedMobile'),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: codeController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: '短信验证码',
                    hintText: '请输入短信验证码',
                    prefixIcon: const Icon(Icons.message),
                    suffixIcon: countdown == null
                        ? IconButton(
                            onPressed: sending ? null : sendCode,
                            icon: sending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                            child: Center(
                              child: Text('${countdown!}s'),
                            ),
                          ),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(16)),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: verifying
                    ? null
                    : () {
                        Get.back<_Verification>();
                      },
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: verifying
                    ? null
                    : () => Get.back(result: _Verification.web),
                child: const Text('改用网页登录'),
              ),
              FilledButton(
                onPressed: verifying ? null : verifyCode,
                child: verifying
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('验证并继续'),
              ),
            ],
          );
        },
      ),
      barrierDismissible: false,
    );

    sending = false;
    verifying = false;
    stopTimer();
    codeController.dispose();
    return result;
  }
}
