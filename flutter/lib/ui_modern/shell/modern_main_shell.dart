import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import '../dialogs/space_pairing_dialog.dart';
import '../pages/modern_devices_page.dart';
import '../pages/modern_settings_page.dart';
import '../services/lan_space_service.dart';
import '../theme/modern_tokens.dart';
import '../widgets/modern_components.dart';

enum _ModernNavTab { devices, settings }

class ModernMainShell extends StatefulWidget {
  const ModernMainShell({Key? key}) : super(key: key);

  @override
  State<ModernMainShell> createState() => _ModernMainShellState();
}

class _ModernMainShellState extends State<ModernMainShell> {
  final _uiCtrl = ModernUiController.instance;
  final _spaceSvc = LanSpaceService.instance;

  _ModernNavTab _activeTab = _ModernNavTab.devices;
  ModernSettingsSection _settingsInitial = ModernSettingsSection.general;
  Timer? _statusTimer;
  int _statusNum = 0;
  bool _svcStopped = false;
  bool _usingPublicServer = true;

  @override
  void initState() {
    super.initState();
    _uiCtrl.ensureLoaded();
    _spaceSvc.init();
    _pollConnectStatus();
    _statusTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _pollConnectStatus(),
    );
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollConnectStatus() async {
    try {
      final raw = await bind.mainGetConnectStatus();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final statusNum = (decoded['status_num'] as int?) ?? 0;
      final stopped = await mainGetBoolOption(kOptionStopService);
      final isPublic = await bind.mainIsUsingPublicServer();

      if (statusNum == 1) {
        stateGlobal.svcStatus.value = SvcStatus.ready;
      } else if (statusNum == 0) {
        stateGlobal.svcStatus.value = SvcStatus.connecting;
      } else {
        stateGlobal.svcStatus.value = SvcStatus.notReady;
      }

      if (!mounted) return;
      if (statusNum != _statusNum ||
          stopped != _svcStopped ||
          isPublic != _usingPublicServer) {
        setState(() {
          _statusNum = statusNum;
          _svcStopped = stopped;
          _usingPublicServer = isPublic;
        });
      }
    } catch (_) {}
  }

  void _openSettings(ModernSettingsSection section) {
    setState(() {
      _settingsInitial = section;
      _activeTab = _ModernNavTab.settings;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final p = ModernPalette.resolve(context, _uiCtrl.accent.value);
      final isDark = p.isDark;

      return Scaffold(
        backgroundColor: p.bgWindow,
        body: Row(
          children: [
            _buildSidebar(p, isDark),
            Expanded(
              child: Column(
                children: [
                  const ModernWindowCaptionBar(),
                  Expanded(
                    child: _activeTab == _ModernNavTab.devices
                        ? const ModernDevicesPage()
                        : ModernSettingsPage(
                            key: ValueKey(_settingsInitial),
                            initialSection: _settingsInitial,
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildSidebar(ModernPalette p, bool isDark) {
    final statusColor = _svcStopped || _statusNum == 0
        ? p.statusWarn
        : (_statusNum == 1 ? p.statusOnline : p.statusDanger);
    final statusLabel = _svcStopped
        ? '服务已暂停'
        : (_statusNum == 1
            ? '服务就绪'
            : (_statusNum == 0 ? '正在连接...' : '未连接'));

    return Container(
      width: 196,
      decoration: BoxDecoration(
        color: p.bgSidebar,
        border: Border(right: BorderSide(color: p.borderSubtle)),
      ),
      child: Column(
        children: [
          // Top drag area + macOS traffic lights clearance
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (_) {
              if (isDesktop) {
                windowManager.startDragging();
              }
            },
            child: SizedBox(height: isMacOS ? 34 : 18),
          ),
          // Brand Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: p.accentBorder),
                  ),
                  child: Icon(
                    Icons.desktop_windows_rounded,
                    size: 16,
                    color: p.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bind.mainGetAppNameSync(),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Modern Desk',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: p.textMuted,
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Main Navigation
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                _navTile(
                  p: p,
                  icon: Icons.devices_rounded,
                  label: '远程控制',
                  active: _activeTab == _ModernNavTab.devices,
                  onTap: () => setState(() => _activeTab = _ModernNavTab.devices),
                ),
                const SizedBox(height: 4),
                Obx(() => _navTile(
                      p: p,
                      icon: Icons.hub_rounded,
                      label: _spaceSvc.isInSpace ? '设备空间 · 已配对' : '局域网免密空间',
                      active: false,
                      badgeDot: _spaceSvc.isInSpace ? p.statusOnline : null,
                      onTap: () => showSpacePairingDialog(context),
                    )),
                const SizedBox(height: 4),
                _navTile(
                  p: p,
                  icon: Icons.tune_rounded,
                  label: '设置',
                  active: _activeTab == _ModernNavTab.settings,
                  onTap: () => _openSettings(ModernSettingsSection.general),
                ),
              ],
            ),
          ),
          const Spacer(),
          // Bottom Status & Theme Toggle
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: p.borderSubtle)),
            ),
            child: Column(
              children: [
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => _openSettings(ModernSettingsSection.network),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: p.pillBg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: statusColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              statusLabel,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 14,
                            color: p.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _usingPublicServer ? '公共节点' : '自建节点',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: p.textMuted),
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 28, minHeight: 28),
                      tooltip: isDark ? '切换浅色主题' : '切换深色主题',
                      icon: Icon(
                        isDark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        size: 16,
                        color: p.textSecondary,
                      ),
                      onPressed: () => _uiCtrl.toggleDarkMode(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _navTile({
    required ModernPalette p,
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
    Color? badgeDot,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: active ? p.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 17,
                color: active ? p.accent : p.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    color: active ? p.accent : p.textSecondary,
                  ),
                ),
              ),
              if (badgeDot != null)
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: badgeDot,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
