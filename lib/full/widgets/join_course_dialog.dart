import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/theme/tron_theme.dart';

/// 统一的「邀请码加入课程」弹窗，独立托管并安全释放 [TextEditingController]。
Future<void> showJoinCourseDialog(
  BuildContext context,
  FullShellController controller,
) async {
  final code = await Get.dialog<String>(const _JoinCourseDialog());
  if (code == null || code.isEmpty) return;
  try {
    final ok = await controller.api.joinCourseByAccessCode(code);
    if (ok) {
      toastSuccess0('加入课程成功');
      controller.loadCourses();
    } else {
      toastFailure0('加入失败，请核对邀请码');
    }
  } catch (e) {
    toastFailure0('加入失败：$e');
  }
}

class _JoinCourseDialog extends StatefulWidget {
  const _JoinCourseDialog();

  @override
  State<_JoinCourseDialog> createState() => _JoinCourseDialogState();
}

class _JoinCourseDialogState extends State<_JoinCourseDialog> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _input.text.trim();
    if (code.isEmpty) {
      toastFailure0('请输入课程邀请码');
      return;
    }
    Get.back<String>(result: code);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('通过邀请码加入课程'),
      content: TextField(
        controller: _input,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: const InputDecoration(
          labelText: '课程邀请码',
          hintText: '输入老师提供的课程邀请码',
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back<String>(),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: TronColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: _submit,
          child: const Text('加入'),
        ),
      ],
    );
  }
}
