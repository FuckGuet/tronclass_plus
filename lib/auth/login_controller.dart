import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:tronclass/full/theme/tron_theme.dart';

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

  static const _smsFollowupMessage =
      '短信验证已通过，但直连继续登录超时或受限，建议改用网页验证直接完成登录。';

  Future<void> loginGuetWithWeb() async {
    final success = await GenericLogin.run(
      AppOrg.guet,
      credential: WebLoginCredential(
        username: usernameController.text.trim(),
        password: passwordController.text,
      ),
    );
    if (success == true && !isClosed) Get.back(result: true);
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
            clearSessionCookies: true,
          );
          break;
        } on CaptchaCancelledException {
          return;
        } on RequireLoginVerificationCodeException catch (e) {
          if (!smsVerified) {
            final choice = await _showVerificationCodeDialog(
              casDio: client.casDio,
              username: username,
              service: e.service,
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
          if (await _offerWebLogin(message: _smsFollowupMessage)) {
            await loginInBrowser();
          }
          return;
        } on UnsupportedCasPageException {
          if (await _offerWebLogin(
            message: smsVerified ? _smsFollowupMessage : null,
          )) {
            await loginInBrowser();
          }
          return;
        } on LogonFailedException catch (e) {
          if (smsVerified) {
            if (await _offerWebLogin(message: _smsFollowupMessage)) {
              await loginInBrowser();
            }
            return;
          }
          if (!e.retryable || retries == 0) rethrow;
          retries--;
        } on DioException catch (e) {
          if (smsVerified) {
            if (await _offerWebLogin(message: _smsFollowupMessage)) {
              await loginInBrowser();
            }
            return;
          }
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

  Future<bool> _offerWebLogin({String? message}) async {
    final result = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('需要网页验证'),
        content: Text(message ?? '当前认证页面无法直接完成登录，请改用网页验证。'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            style: FilledButton.styleFrom(
              backgroundColor: TronColors.primary,
              foregroundColor: Colors.white,
            ),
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
    final result = await Get.dialog<String>(
      _ImageCaptchaDialog(image: image),
      barrierDismissible: false,
    );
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

    if (error is DioException &&
        (error.type == DioExceptionType.connectionTimeout ||
            error.type == DioExceptionType.receiveTimeout ||
            error.type == DioExceptionType.sendTimeout)) {
      toastFailure0('连接统一身份认证超时，请重试或改用网页登录');
      return;
    }

    toastFailure(message: '登录失败', error: error);
  }

  Future<_Verification?> _showVerificationCodeDialog({
    required Dio casDio,
    required String username,
    String service = '',
  }) {
    return Get.dialog<_Verification>(
      _SmsVerificationDialog(
        casDio: casDio,
        username: username,
        service: service,
      ),
      barrierDismissible: false,
    );
  }
}

class _ImageCaptchaDialog extends StatefulWidget {
  const _ImageCaptchaDialog({required this.image});

  final Uint8List image;

  @override
  State<_ImageCaptchaDialog> createState() => _ImageCaptchaDialogState();
}

class _ImageCaptchaDialogState extends State<_ImageCaptchaDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Get.back<String>(result: _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('请输入验证码'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              height: 72,
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              alignment: Alignment.center,
              child: Image.memory(widget.image, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: '图形验证码',
              hintText: '请输入图中字符',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back<String>(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('确定'),
        ),
      ],
    );
  }
}

class _SmsVerificationDialog extends StatefulWidget {
  const _SmsVerificationDialog({
    required this.casDio,
    required this.username,
    this.service = '',
  });

  final Dio casDio;
  final String username;
  final String service;

  @override
  State<_SmsVerificationDialog> createState() => _SmsVerificationDialogState();
}

class _SmsVerificationDialogState extends State<_SmsVerificationDialog> {
  final _codeController = TextEditingController();
  Timer? _countdownTimer;
  CancelToken? _requestCancelToken;
  int? _countdown;
  String? _maskedMobile;
  String? _errorText;
  bool _sending = false;
  bool _verifying = false;

  @override
  void dispose() {
    _requestCancelToken?.cancel('dialog_disposed');
    _stopTimer();
    _codeController.dispose();
    super.dispose();
  }

  void _stopTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  void _startCountdown(int seconds) {
    _stopTimer();
    final total = seconds > 0 ? seconds : 60;
    setState(() => _countdown = total);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_countdown != null && _countdown! > 1) {
          _countdown = _countdown! - 1;
        } else {
          _countdown = null;
          _stopTimer();
        }
      });
    });
  }

  void _dismiss([_Verification? result]) {
    _requestCancelToken?.cancel('user_dismissed');
    Get.back<_Verification>(result: result);
  }

  Future<void> _sendCode() async {
    if (_sending || _countdown != null) return;
    final token = CancelToken();
    _requestCancelToken = token;
    setState(() {
      _sending = true;
      _errorText = null;
    });
    try {
      final resp = await LoginService.sendDynamicCode(
        dio: widget.casDio,
        username: widget.username,
        cancelToken: token,
      );
      if (!mounted || token.isCancelled) return;
      setState(() => _maskedMobile = resp.mobile);
      _startCountdown(resp.codeTime ?? 120);
      toastSuccess0(resp.returnMessage ?? '验证码已发送');
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || !mounted) return;
      final isTimeout = e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      setState(() {
        _errorText = isTimeout
            ? '发送验证码超时，请重试或改用网页登录'
            : '发送验证码失败，请稍后重试';
      });
      toastFailure(message: '发送验证码失败', error: e);
    } catch (e) {
      if (!mounted || token.isCancelled) return;
      setState(() => _errorText = e.toString());
      toastFailure(message: '发送验证码失败', error: e);
    } finally {
      if (identical(_requestCancelToken, token)) {
        _requestCancelToken = null;
      }
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _verifyCode() async {
    if (_verifying) return;
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _errorText = '请输入短信验证码');
      toastFailure0('请输入验证码');
      return;
    }
    final token = CancelToken();
    _requestCancelToken = token;
    setState(() {
      _verifying = true;
      _errorText = null;
    });
    try {
      final resp = await LoginService.reAuthCheck(
        dio: widget.casDio,
        code: code,
        service: widget.service,
        cancelToken: token,
      );
      if (!mounted || token.isCancelled) return;
      if (resp.code == 'reAuth_success') {
        toastSuccess0('验证成功');
        Get.back<_Verification>(result: _Verification.sms);
      } else {
        final msg = resp.msg?.trim().isNotEmpty == true
            ? resp.msg!.trim()
            : '验证失败，请核对验证码后重试';
        setState(() => _errorText = msg);
        toastFailure0(msg);
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || !mounted) return;
      final isTimeout = e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      final msg = isTimeout ? '验证请求超时，请重试或改用网页登录' : '网络异常，请重试或改用网页登录';
      setState(() => _errorText = msg);
      toastFailure0(msg);
    } catch (e) {
      if (!mounted || token.isCancelled) return;
      setState(() => _errorText = e.toString());
      toastFailure(message: '验证失败', error: e);
    } finally {
      if (identical(_requestCancelToken, token)) {
        _requestCancelToken = null;
      }
      if (mounted) {
        setState(() => _verifying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('短信二次验证'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '智慧校园要求短信二次验证，请先发送验证码并输入完成验证。验证通过后将自动申请信任本设备。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            if (_maskedMobile != null && _maskedMobile!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sms_outlined,
                      size: 15,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '已发送至 $_maskedMobile',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 3,
                      color: scheme.onSurface,
                    ),
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
                      }
                    },
                    onSubmitted: (_) => _verifyCode(),
                    decoration: const InputDecoration(
                      labelText: '短信验证码',
                      hintText: '6 位数字',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 48,
                  child: FilledButton.tonal(
                    onPressed: (_sending || _countdown != null)
                        ? null
                        : _sendCode,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _countdown == null ? '发送' : '${_countdown!}s',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                  ),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.error,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _dismiss(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => _dismiss(_Verification.web),
          child: const Text('改用网页登录'),
        ),
        FilledButton(
          onPressed: _verifying ? null : _verifyCode,
          style: FilledButton.styleFrom(
            backgroundColor: TronColors.primary,
            foregroundColor: Colors.white,
          ),
          child: _verifying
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
  }
}
