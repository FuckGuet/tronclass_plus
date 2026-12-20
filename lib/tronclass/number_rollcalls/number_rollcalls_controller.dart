import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/rollcall_history_storage.dart';
import 'package:tronclass/data/service/tronclass.dart';
import 'package:tronclass/tronclass/common.dart';

enum RollcallState {
  input, // 输入状态
  success, // 成功状态
  failure, // 失败状态
}

class NumberRollcallsController extends GetxController {
  static const int bruteForceConcurrency = 20;

  final int rollcallId;

  var code = ''.obs;
  var hasError = false.obs;
  var errorMessage = ''.obs;
  var currentState = RollcallState.input.obs;
  var successTime = ''.obs;
  var successCode = ''.obs;
  var isBruteForcing = false.obs;
  var bruteForceAttempts = 0.obs;
  final maxLength = 4;

  CancelToken? _bruteForceCancelToken;
  bool _bruteForceCancelled = false;

  NumberRollcallsController({required this.rollcallId});

  @override
  void onClose() {
    cancelBruteForce();
    super.onClose();
  }

  void cancelBruteForce() {
    if (!isBruteForcing.value && _bruteForceCancelToken == null) return;
    _bruteForceCancelled = true;
    _bruteForceCancelToken?.cancel('user_cancelled');
  }

  void updateCode(String value) {
    code.value = value;
  }

  void pasteCode(String clipboardText) {
    final filtered = clipboardText.replaceAll(RegExp(r'[^0-9]'), '');
    if (filtered.isNotEmpty) {
      code.value = filtered.substring(
          0, filtered.length > maxLength ? maxLength : filtered.length);
    }
  }

  void clearError() {
    hasError.value = false;
    errorMessage.value = '';
  }

  void setError(String message) {
    hasError.value = true;
    errorMessage.value = message;
  }

  Future<void> submitCode(String inputCode) async {
    if (inputCode.length != maxLength || int.tryParse(inputCode) == null) {
      setError('请输入完整的签到密码');
      return;
    }

    try {
      final result = await _performSignRequest(inputCode);
      if (!result.success) {
        final msg = result.message ?? '签到失败，请检查签到码或点名状态';
        toastFailure0(msg);
        showFailureState(msg);
        return;
      }

      toastSuccess0("签到成功");
      showSuccessState(code: inputCode);
    } catch (e) {
      toastFailure0('签到失败，请稍后再试');
      showFailureState('签到失败，请稍后再试');
    }
  }

  Future<void> bruteForceSignCodes() async {
    if (isBruteForcing.value) return;

    resetToInputState();
    isBruteForcing.value = true;
    bruteForceAttempts.value = 0;
    _bruteForceCancelled = false;
    final cancelToken = CancelToken();
    _bruteForceCancelToken = cancelToken;

    const int maxCode = 10000; // 0000-9999
    int currentIndex = 0;
    var found = false;
    var abort = false;
    String? abortMessage;
    // 设备号跟着账号走，同一个账号每次签到都是同一台设备
    final deviceId = ChangkeClient.instance.deviceId;

    Future<void> worker() async {
      while (true) {
        if (found || abort || _bruteForceCancelled) break;
        final int index = currentIndex;
        if (index >= maxCode) break;
        currentIndex++;
        final candidate = index.toString().padLeft(4, '0');

        late final _SignAttemptResult attemptResult;
        try {
          attemptResult = await _performSignRequest(
            candidate,
            deviceIdOverride: deviceId,
            cancelToken: cancelToken,
          );
        } on DioException catch (e) {
          if (e.type == DioExceptionType.cancel) {
            break;
          }
          abortMessage ??= '网络异常，请稍后再试';
          abort = true;
          break;
        } catch (_) {
          abortMessage ??= '一键签到失败，请稍后再试';
          abort = true;
          break;
        } finally {
          if (!_bruteForceCancelled) {
            bruteForceAttempts.value++;
          }
        }

        if (attemptResult.isAuthExpired) {
          abortMessage ??= attemptResult.message;
          abort = true;
          cancelToken.cancel('auth_expired');
          break;
        }

        if (attemptResult.success && !found) {
          found = true;
          cancelToken.cancel('found');
          if (!isClosed) {
            toastSuccess0('已自动匹配签到码 $candidate');
            showSuccessState(code: candidate);
          }
          break;
        }
      }
    }

    final workerCount = math.min(bruteForceConcurrency, maxCode);
    await Future.wait(List.generate(workerCount, (_) => worker()));

    if (identical(_bruteForceCancelToken, cancelToken)) {
      _bruteForceCancelToken = null;
    }
    if (isClosed) return;

    isBruteForcing.value = false;

    if (!found) {
      if (_bruteForceCancelled) {
        toastFailure0('已停止一键签到');
        return;
      }
      final message = abort
          ? (abortMessage ?? '一键签到失败，请稍后再试')
          : '一键签到失败，未匹配到正确签到码';
      toastFailure0(message);
      showFailureState(message);
    }
  }

  Future<_SignAttemptResult> _performSignRequest(
    String inputCode, {
    String? deviceIdOverride,
    CancelToken? cancelToken,
  }) async {
    final deviceId = deviceIdOverride ?? ChangkeClient.instance.deviceId;
    final response = await TronClassService.signNumber(
      ChangkeClient.instance.dio,
      rollcallId: rollcallId.toString(),
      numberCode: inputCode,
      deviceId: deviceId,
      cancelToken: cancelToken,
    );

    final responseData = response.data;
    final String? status = responseData?["status"];
    if (response.statusCode == 200 && status == "on_call") {
      return const _SignAttemptResult(success: true);
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      return const _SignAttemptResult(
        success: false,
        isAuthExpired: true,
        message: '登录已过期，请重新登录',
      );
    }
    final rawMessage = responseData?['message'];
    final message = (rawMessage is String && rawMessage.isNotEmpty)
        ? getMappingMessage(rawMessage)
        : '签到失败，请检查签到码或点名状态';
    return _SignAttemptResult(success: false, message: message);
  }

  void showSuccessState({String? code}) {
    clearError();
    currentState.value = RollcallState.success;
    successCode.value = code ?? '';
    final now = DateTime.now();
    successTime.value =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    unawaited(
      RollcallHistoryStorage.record(
        type: RollcallHistoryType.number,
        rollcallId: rollcallId.toString(),
        success: true,
        message: '签到成功',
        detail: (code != null && code.isNotEmpty) ? '签到码 $code' : null,
      ),
    );
  }

  void showFailureState(String message) {
    errorMessage.value = message;
    currentState.value = RollcallState.failure;
    successCode.value = '';

    unawaited(
      RollcallHistoryStorage.record(
        type: RollcallHistoryType.number,
        rollcallId: rollcallId.toString(),
        success: false,
        message: message,
      ),
    );
  }

  void resetToInputState() {
    currentState.value = RollcallState.input;
    clearError();
    code.value = '';
    successTime.value = '';
    successCode.value = '';
  }

  void triggerPrinterAnimation() {
    // 这个方法可以被页面调用来重新启动打印机动画
  }
}

class _SignAttemptResult {
  const _SignAttemptResult({
    required this.success,
    this.message,
    this.isAuthExpired = false,
  });

  final bool success;
  final String? message;
  final bool isAuthExpired;
}
