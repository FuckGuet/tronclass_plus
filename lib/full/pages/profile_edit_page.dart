import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/data/backup/storage_access.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/theme/tron_theme.dart';

/// 仿原版 `/profile/user/overview` 的原生个人资料与头像编辑页。
class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key, required this.controller});

  final FullShellController controller;

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  bool _uploadingAvatar = false;
  Uint8List? _localAvatarPreview;

  Future<void> _changeAvatar() async {
    if (_uploadingAvatar) return;
    PickedFile? picked;
    try {
      picked = await StorageAccess.openImage();
    } catch (e) {
      toastFailure0('选择图片失败：$e');
      return;
    }
    if (picked == null) return;

    setState(() {
      _uploadingAvatar = true;
      _localAvatarPreview = picked!.bytes;
    });

    try {
      final uploadId = await widget.controller.api.uploadAttachment(
        fileName: picked.name,
        bytes: picked.bytes,
        parentType: 'user_avatar',
      );
      if (uploadId == null || uploadId <= 0) {
        throw Exception('未返回有效的上传 ID');
      }
      await widget.controller.api.updateProfileAvatar(uploadId);
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      widget.controller.avatarVersion.value++;
      await widget.controller.loadHome();
      toastSuccess0('头像修改成功');
    } catch (e) {
      if (mounted) {
        setState(() => _localAvatarPreview = null);
      }
      toastFailure0('头像修改失败：$e');
    } finally {
      if (mounted) {
        setState(() => _uploadingAvatar = false);
      }
    }
  }

  Future<void> _editName() async {
    final p = widget.controller.profile.value;
    final ctrl = TextEditingController(text: p?.name ?? '');
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('修改姓名'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: '姓名',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TronColors.primary),
            onPressed: () => Get.back(result: true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final val = ctrl.text.trim();
    if (val.isEmpty) {
      toastFailure0('姓名不能为空');
      return;
    }
    try {
      final done = await widget.controller.api.updateProfileName(val);
      if (done) {
        await widget.controller.loadHome();
        toastSuccess0('姓名已更新');
      } else {
        toastFailure0('姓名更新失败');
      }
    } catch (e) {
      toastFailure0('姓名更新失败：$e');
    }
  }

  Future<void> _editEmail() async {
    final p = widget.controller.profile.value;
    final emailCtrl = TextEditingController(text: p?.email ?? '');
    final pwdCtrl = TextEditingController();
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('修改邮箱'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailCtrl,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: '新邮箱',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pwdCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: '当前密码（若学校要求验证请填写）',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TronColors.primary),
            onPressed: () => Get.back(result: true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final val = emailCtrl.text.trim();
    if (val.isEmpty) {
      toastFailure0('邮箱不能为空');
      return;
    }
    try {
      final done = await widget.controller.api.updateProfileEmail(
        val,
        currentPassword: pwdCtrl.text,
      );
      if (done) {
        await widget.controller.loadHome();
        toastSuccess0('邮箱已更新');
      } else {
        toastFailure0('邮箱更新失败，请检查密码或学校权限');
      }
    } catch (e) {
      toastFailure0('邮箱更新失败：$e');
    }
  }

  Future<void> _editMobile() async {
    final p = widget.controller.profile.value;
    final ctrl = TextEditingController(text: p?.mobilePhone ?? '');
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('修改手机号'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: '手机号',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TronColors.primary),
            onPressed: () => Get.back(result: true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final val = ctrl.text.trim();
    if (val.isEmpty) {
      toastFailure0('手机号不能为空');
      return;
    }
    try {
      final done = await widget.controller.api.updateProfileMobile(val);
      if (done) {
        await widget.controller.loadHome();
        toastSuccess0('手机号已更新');
      } else {
        toastFailure0('手机号更新失败');
      }
    } catch (e) {
      toastFailure0('手机号更新失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gapColor = isDark ? TronColors.pageBgDark : TronColors.pageBgLight;

    return Theme(
      data: TronTheme.build(context),
      child: Scaffold(
        backgroundColor: gapColor,
        appBar: AppBar(title: const Text('个人资料与头像')),
        body: Obx(() {
          final p = widget.controller.profile.value;
          final avatarVer = widget.controller.avatarVersion.value;
          final rawAvatar = p?.avatarUrl ?? '';
          final avatarUrl = rawAvatar.startsWith('http')
              ? (rawAvatar.contains('?')
                    ? '$rawAvatar&_v=$avatarVer'
                    : '$rawAvatar?_v=$avatarVer')
              : '';

          ImageProvider? avatarProvider;
          if (_localAvatarPreview != null) {
            avatarProvider = MemoryImage(_localAvatarPreview!);
          } else if (avatarUrl.isNotEmpty) {
            avatarProvider = NetworkImage(avatarUrl);
          }

          return ListView(
            padding: const EdgeInsets.only(top: 10, bottom: 28),
            children: [
              // 头像行
              Container(
                color: TronTheme.cardColor(context),
                child: InkWell(
                  onTap: _uploadingAvatar ? null : _changeAvatar,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Text(
                          '头像',
                          style: TextStyle(
                            fontSize: 15,
                            color: TronTheme.titleColor(context),
                          ),
                        ),
                        const Spacer(),
                        if (_uploadingAvatar)
                          const Padding(
                            padding: EdgeInsets.only(right: 12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: TronColors.primary,
                              ),
                            ),
                          ),
                        Text(
                          _uploadingAvatar ? '上传中…' : '更换头像',
                          style: TextStyle(
                            fontSize: 13,
                            color: TronTheme.infoColor(context),
                          ),
                        ),
                        const SizedBox(width: 10),
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: TronColors.primary.withValues(
                            alpha: 0.12,
                          ),
                          backgroundImage: avatarProvider,
                          child: avatarProvider == null
                              ? const Icon(
                                  Icons.person_rounded,
                                  color: TronColors.primary,
                                  size: 28,
                                )
                              : null,
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: TronColors.placeholder,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // 可编辑资料
              _InfoGroup(
                children: [
                  _InfoRow(
                    label: '姓名',
                    value: (p?.name.isNotEmpty ?? false)
                        ? p!.name
                        : widget.controller.displayName,
                    onTap: _editName,
                  ),
                  _InfoRow(
                    label: '邮箱',
                    value: (p?.email.isNotEmpty ?? false) ? p!.email : '未设置',
                    onTap: _editEmail,
                  ),
                  _InfoRow(
                    label: '手机号',
                    value: (p?.mobilePhone.isNotEmpty ?? false)
                        ? p!.mobilePhone
                        : '未绑定',
                    onTap: _editMobile,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // 只读档案信息
              _InfoGroup(
                children: [
                  _InfoRow(
                    label: '学号 / 工号',
                    value: (p?.userNo.isNotEmpty ?? false) ? p!.userNo : '—',
                  ),
                  _InfoRow(
                    label: '所属院系',
                    value: (p?.departmentName.isNotEmpty ?? false)
                        ? p!.departmentName
                        : '—',
                  ),
                  _InfoRow(label: '所在学校', value: widget.controller.orgName),
                  _InfoRow(
                    label: '身份角色',
                    value: _roleLabel(p?.role ?? ''),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: Text(
                  '提示：部分学校统一身份认证账号会锁定姓名或邮箱，修改结果以学校服务端返回为准。',
                  style: TextStyle(fontSize: 12, color: TronColors.info),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  String _roleLabel(String role) {
    final lower = role.toLowerCase();
    if (lower.contains('instructor') || lower.contains('teacher')) return '教师';
    if (lower.contains('assistant')) return '助教';
    if (lower.contains('student')) return '学生';
    return role.isEmpty ? '学生' : role;
  }
}

class _InfoGroup extends StatelessWidget {
  const _InfoGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          Divider(
            height: 1,
            indent: 18,
            color: TronTheme.borderColor(context),
          ),
        );
      }
    }
    return Container(
      color: TronTheme.cardColor(context),
      child: Column(children: rows),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              color: TronTheme.titleColor(context),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                color: TronTheme.infoColor(context),
              ),
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: TronColors.placeholder,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: body),
    );
  }
}
