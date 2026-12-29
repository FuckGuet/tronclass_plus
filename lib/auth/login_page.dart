import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:tronclass/auth/login_controller.dart';
import 'package:tronclass/auth/web_login_credential.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/routes.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  /// 其他学校：账号密码一样要填（登录时要靠它快速填充），
  /// 填好再去选学校。
  Future<void> _loginOtherOrg(LoginController controller) async {
    if (!(controller.formKey.currentState?.validate() ?? false)) return;

    final result = await Get.toNamed(
      AppRoute.orgSearchPage,
      arguments: WebLoginCredential(
        username: controller.usernameController.text.trim(),
        password: controller.passwordController.text,
      ),
    );
    if (result == true) Get.back(result: true);
  }

  @override
  Widget build(BuildContext context) {
    String? initialUsername;
    String? initialPassword;
    final args = Get.arguments;
    if (args is String) {
      initialUsername = args;
    } else if (args is Map) {
      final map = Map<String, dynamic>.from(args);
      final user = map['username'];
      final pass = map['password'];
      if (user is String) initialUsername = user;
      if (pass is String) initialPassword = pass;
    }

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GetBuilder<LoginController>(
      init: LoginController(
        initialUsername: initialUsername,
        initialPassword: initialPassword,
      ),
      builder: (controller) {
        return Scaffold(
          appBar: AppBar(title: const Text('登录')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: controller.formKey,
                    autovalidateMode: AutovalidateMode.disabled,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  scheme.primary,
                                  scheme.primary.withValues(alpha: 0.72),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: isDark
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: scheme.primary.withValues(
                                          alpha: 0.24,
                                        ),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                            ),
                            child: const Icon(
                              Icons.qr_code_scanner_rounded,
                              size: 32,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '登录 TronClass Plus',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '填写统一身份认证账号密码，选择对应学校登录',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: isDark
                                ? scheme.surfaceContainerLow
                                : scheme.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: scheme.outlineVariant.withValues(
                                alpha: isDark ? 0.45 : 0.75,
                              ),
                            ),
                            boxShadow: isDark
                                ? null
                                : [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.04,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: controller.usernameController,
                                autofocus: false,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.username],
                                decoration: const InputDecoration(
                                  labelText: '账号',
                                  hintText: '学号 / 工号',
                                  prefixIcon: Icon(Icons.person_outline_rounded),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(14),
                                    ),
                                  ),
                                ),
                                validator: (v) {
                                  return v!.trim().isNotEmpty
                                      ? null
                                      : '账号不能为空';
                                },
                              ),
                              const SizedBox(height: 14),
                              Obx(
                                () => TextFormField(
                                  controller: controller.passwordController,
                                  obscureText: !controller.passwordVisible.value,
                                  autofocus: false,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  onFieldSubmitted: (_) => controller.submit(),
                                  decoration: InputDecoration(
                                    labelText: '密码',
                                    hintText: '学校统一身份认证密码',
                                    prefixIcon: const Icon(
                                      Icons.lock_outline_rounded,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: controller.passwordVisible.value
                                          ? '隐藏密码'
                                          : '显示密码',
                                      icon: Icon(
                                        controller.passwordVisible.value
                                            ? Icons.visibility_rounded
                                            : Icons.visibility_off_rounded,
                                      ),
                                      onPressed:
                                          controller.togglePasswordVisibility,
                                    ),
                                    border: const OutlineInputBorder(
                                      borderRadius: BorderRadius.all(
                                        Radius.circular(14),
                                      ),
                                    ),
                                  ),
                                  validator: (v) {
                                    return v!.trim().isNotEmpty
                                        ? null
                                        : '密码不能为空';
                                  },
                                ),
                              ),
                              const SizedBox(height: 20),
                              Obx(
                                () => FilledButton(
                                  onPressed: controller.isSubmitting.value
                                      ? null
                                      : controller.submit,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: TronColors.primary,
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor: TronColors.primary
                                        .withValues(alpha: 0.65),
                                    disabledForegroundColor: Colors.white,
                                    minimumSize: const Size(double.infinity, 50),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: controller.isSubmitting.value
                                      ? const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor:
                                                    AlwaysStoppedAnimation<Color>(
                                                      Colors.white,
                                                    ),
                                              ),
                                            ),
                                            SizedBox(width: 10),
                                            Text('正在登录...'),
                                          ],
                                        )
                                      : Text(
                                          '${AppOrg.guet.orgName}登录',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Obx(
                                () => Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: controller.isSubmitting.value
                                            ? null
                                            : controller.loginGuetWithWeb,
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 46),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                        ),
                                        child: const Text('桂电网页验证'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: controller.isSubmitting.value
                                            ? null
                                            : () => _loginOtherOrg(controller),
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 46),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                        ),
                                        child: const Text('其他学校登录'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '短信验证异常或超时可使用「桂电网页验证」；其他学校将跳转对应认证页',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: TextButton.icon(
                            onPressed: () async {
                              final result = await Get.toNamed(
                                AppRoute.accountManagerPage,
                              );
                              if (result == true) {
                                Get.back(result: true);
                              }
                            },
                            icon: const Icon(
                              Icons.manage_accounts_outlined,
                              size: 20,
                            ),
                            label: const Text(
                              '管理已保存账号',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
