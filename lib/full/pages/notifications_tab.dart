import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tronclass/common/toast.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_models.dart';
import 'package:tronclass/full/pages/activity_detail_page.dart';
import 'package:tronclass/full/pages/bulletins_page.dart';
import 'package:tronclass/full/pages/full_shell_controller.dart';
import 'package:tronclass/full/pages/homework_detail_page.dart';
import 'package:tronclass/full/theme/tron_theme.dart';
import 'package:tronclass/full/widgets/tron_html_text.dart';

class FullNotificationsTab extends StatelessWidget {
  const FullNotificationsTab({super.key, required this.controller});

  final FullShellController controller;

  @override
  Widget build(BuildContext context) {
    final categories = const [
      'all',
      '签到',
      '公告',
      '作业',
      '测验',
      '讨论',
      '直播',
      '成绩',
      '通知',
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('通知'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: '学校公告',
            icon: const Icon(Icons.campaign_outlined),
            onPressed: () async {
              if (await controller.ensureLoggedIn()) {
                Get.to(() => OrgBulletinsPage(api: controller.api));
              }
            },
          ),
          TextButton(
            onPressed: () async {
              if (!controller.isLoggedIn.value) {
                await controller.openLogin();
                return;
              }
              await controller.markAllNotificationsRead();
              toastSuccess0('已标记全部已读');
            },
            child: const Text(
              '全部已读',
              style: TextStyle(color: TronColors.primary),
            ),
          ),
        ],
      ),
      body: Obx(() {
        if (!controller.isLoggedIn.value) {
          return TronEmptyView(
            message: '登录后接收课程公告、作业、测验与签到通知',
            icon: Icons.notifications_none_outlined,
            actionLabel: '立即登录',
            onAction: controller.openLogin,
          );
        }

        return Column(
          children: [
            Container(
              color: TronTheme.cardColor(context),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Obx(() {
                final current = controller.notificationCategory.value;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: categories.map((cat) {
                      final selected = current == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat == 'all' ? '全部' : cat),
                          selected: selected,
                          selectedColor: TronColors.primary.withValues(
                            alpha: 0.16,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            color: selected
                                ? TronColors.primary
                                : TronTheme.subtitleColor(context),
                          ),
                          onSelected: (_) =>
                              controller.notificationCategory.value = cat,
                        ),
                      );
                    }).toList(),
                  ),
                );
              }),
            ),
            Expanded(
              child: RefreshIndicator(
                color: TronColors.primary,
                onRefresh: () => controller.loadNotifications(),
                child: Obx(() {
                  if (controller.isLoadingNotifications.value &&
                      controller.notifications.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: TronColors.primary,
                      ),
                    );
                  }
                  if (controller.notificationsError.value.isNotEmpty &&
                      controller.notifications.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 48),
                        TronErrorView(
                          message: controller.notificationsError.value,
                          onRetry: () => controller.loadNotifications(),
                        ),
                      ],
                    );
                  }
                  final list = controller.filteredNotifications;
                  if (list.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 48),
                        TronEmptyView(
                          message: '暂无通知',
                          icon: Icons.notifications_none_outlined,
                          actionLabel: '查看学校公告',
                          onAction: () => Get.to(
                            () => OrgBulletinsPage(api: controller.api),
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _NotificationCard(
                      item: list[index],
                      onTap: () => _handleNotificationTap(list[index]),
                    ),
                  );
                }),
              ),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _handleNotificationTap(TronNotificationItem item) async {
    if (FullModeConfig.isRollcallNotification(
      type: item.type,
      category: item.categoryLabel,
    )) {
      if (FullModeConfig.isRollcallBridged) {
        await FullModeConfig.openPlusRollcall();
      }
      return;
    }

    if (item.activityId != null && item.courseId != null) {
      try {
        final activity =
            await controller.api.getActivityDetail(item.activityId!);
        if (activity.type.toLowerCase() == 'homework') {
          Get.to(
            () => HomeworkDetailPage(
              api: controller.api,
              activity: activity,
              userId: controller.profile.value?.id ?? 0,
            ),
          );
        } else {
          Get.to(
            () => ActivityDetailPage(api: controller.api, activity: activity),
          );
        }
        return;
      } catch (_) {}
    }

    if (item.bulletinId != null) {
      Get.to(
        () => BulletinDetailPage(
          bulletin: TronBulletin(
            id: item.bulletinId!,
            title: item.title,
            content: item.content,
            createdAt: item.createdAt,
          ),
        ),
      );
    }
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item, required this.onTap});

  final TronNotificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tagColor = switch (item.categoryLabel) {
      '公告' => TronColors.sky,
      '作业' => TronColors.warning,
      '测验' => TronColors.danger,
      '讨论' => TronColors.purple,
      '直播' => TronColors.primary,
      '成绩' => TronColors.score,
      '签到' => TronColors.apple,
      _ => TronColors.info,
    };

    return TronCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TronTag(label: item.categoryLabel, color: tagColor),
              const SizedBox(width: 8),
              if (!item.isRead)
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: TronColors.danger,
                    shape: BoxShape.circle,
                  ),
                ),
              const Spacer(),
              Text(
                TronFormat.dateTime(item.createdAt),
                style: TextStyle(
                  fontSize: 11,
                  color: TronTheme.infoColor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: TronTheme.titleColor(context),
            ),
          ),
          if (item.content.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              TronFormat.stripHtml(item.content),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: TronTheme.subtitleColor(context),
              ),
            ),
          ],
          if (item.courseName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              item.courseName,
              style: TextStyle(
                fontSize: 11,
                color: TronTheme.infoColor(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
