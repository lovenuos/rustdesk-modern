import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../theme/modern_tokens.dart';
import '../widgets/modern_components.dart';

enum _CapsulePanel { none, perf, quality, input, actions }

/// UU-Remote inspired top-center floating capsule toolbar for RemotePage.
/// Preserves the underlying RustDesk GPU texture canvas, input capture, and
/// focus-return semantics while replacing the legacy heavy top toolbar.
class ModernFloatingCapsule extends StatefulWidget {
  final String id;
  final FFI ffi;
  final Function(int, Function(bool)) onEnterOrLeaveImageSetter;
  final Function(int) onEnterOrLeaveImageCleaner;

  const ModernFloatingCapsule({
    Key? key,
    required this.id,
    required this.ffi,
    required this.onEnterOrLeaveImageSetter,
    required this.onEnterOrLeaveImageCleaner,
  }) : super(key: key);

  @override
  State<ModernFloatingCapsule> createState() => _ModernFloatingCapsuleState();
}

class _ModernFloatingCapsuleState extends State<ModernFloatingCapsule> {
  final _uiCtrl = ModernUiController.instance;
  late final int _instanceId;

  _CapsulePanel _panel = _CapsulePanel.none;
  bool _hoverCapsule = false;
  bool _autoHide = false;
  Timer? _hideTimer;

  String _quality = kRemoteImageQualityBalanced;
  String _viewStyle = kRemoteViewStyleAdaptive;
  int _selectedFps = 30;
  bool _muteAudio = false;
  bool _disableClipboard = false;
  bool _showRemoteCursor = true;
  bool _lockAfterEnd = false;

  SessionID get _sid => widget.ffi.sessionId;
  PeerInfo get _pi => widget.ffi.ffiModel.pi;

  @override
  void initState() {
    super.initState();
    _uiCtrl.ensureLoaded();
    _autoHide = _uiCtrl.capsuleAutoHide.value;
    _instanceId = hashCode;
    widget.onEnterOrLeaveImageSetter(_instanceId, _onCursorEnterOrLeaveImage);
    _syncSessionOptions();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    widget.onEnterOrLeaveImageCleaner(_instanceId);
    super.dispose();
  }

  void _onCursorEnterOrLeaveImage(bool enterImage) {
    if (enterImage && _panel != _CapsulePanel.none && !_hoverCapsule) {
      setState(() => _panel = _CapsulePanel.none);
    }
  }

  Future<void> _syncSessionOptions() async {
    try {
      final q = await bind.sessionGetImageQuality(sessionId: _sid);
      final vs = await bind.sessionGetViewStyle(sessionId: _sid);
      final fps = int.tryParse(
        await bind.sessionGetOption(sessionId: _sid, arg: 'custom-fps') ?? '',
      );
      final mute = bind.sessionGetToggleOptionSync(
        sessionId: _sid,
        arg: 'disable-audio',
      );
      final noClip = bind.sessionGetToggleOptionSync(
        sessionId: _sid,
        arg: 'disable-clipboard',
      );
      final cursor = bind.sessionGetToggleOptionSync(
        sessionId: _sid,
        arg: 'show-remote-cursor',
      );
      final lockEnd = bind.sessionGetToggleOptionSync(
        sessionId: _sid,
        arg: 'lock-after-session-end',
      );
      if (!mounted) return;
      setState(() {
        if (q != null && q.isNotEmpty) _quality = q;
        if (vs != null && vs.isNotEmpty) _viewStyle = vs;
        _selectedFps = fps ?? 30;
        _muteAudio = mute;
        _disableClipboard = noClip;
        _showRemoteCursor = cursor;
        _lockAfterEnd = lockEnd;
      });
    } catch (_) {}
  }

  void _closePanel() {
    if (_panel != _CapsulePanel.none) {
      setState(() => _panel = _CapsulePanel.none);
    }
  }

  void _togglePanel(_CapsulePanel next) {
    setState(() {
      _panel = _panel == next ? _CapsulePanel.none : next;
    });
    if (_panel != _CapsulePanel.none) {
      _syncSessionOptions();
    }
  }

  void _scheduleAutoHide() {
    _hideTimer?.cancel();
    if (!_autoHide || _panel != _CapsulePanel.none) return;
    _hideTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted && _autoHide && _panel == _CapsulePanel.none) {
        setState(() => _hoverCapsule = false);
      }
    });
  }

  bool get _isExpanded =>
      !_autoHide || _hoverCapsule || _panel != _CapsulePanel.none;

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.of(
      isDark: true,
      accentKind: _uiCtrl.accent.value,
    );

    return ChangeNotifierProvider.value(
      value: widget.ffi.qualityMonitorModel,
      child: Align(
        alignment: Alignment.topCenter,
        child: MouseRegion(
          onEnter: (_) {
            _hideTimer?.cancel();
            if (!_hoverCapsule) setState(() => _hoverCapsule = true);
          },
          onExit: (_) => _scheduleAutoHide(),
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeOutCubic,
                  child: _isExpanded
                      ? _buildCapsuleBar(p)
                      : _buildCollapsedHandle(p),
                ),
                if (_panel != _CapsulePanel.none) ...[
                  const SizedBox(height: 8),
                  _buildPopover(p),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsedHandle(ModernPalette p) {
    return GestureDetector(
      key: const ValueKey('collapsed'),
      onTap: () => setState(() => _hoverCapsule = true),
      child: Container(
        width: 78,
        height: 6,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(115),
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(140),
              blurRadius: 8,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCapsuleBar(ModernPalette p) {
    return Container(
      key: const ValueKey('expanded'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: p.bgElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withAlpha(32)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(150),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Live FPS & Latency Telemetry Pill
          Consumer<QualityMonitorModel>(
            builder: (_, qm, __) {
              final fps = qm.data.fps ?? '--';
              final delay = qm.data.delay ?? '--';
              return _capsuleChip(
                p: p,
                active: _panel == _CapsulePanel.perf,
                onTap: () => _togglePanel(_CapsulePanel.perf),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.statusOnline,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$fps FPS · ${delay}ms',
                      style: modernTabularStyle(
                        fontSize: 11.5,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          _divider(),
          // Multi-display quick switcher
          Obx(() {
            final count = _pi.displays.length;
            if (count <= 1) return const SizedBox.shrink();
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(count > 4 ? 4 : count, (idx) {
                      final active = _pi.currentDisplay == idx;
                      return GestureDetector(
                        onTap: () async {
                          await bind.sessionSwitchDisplay(
                            isDesktop: isDesktop,
                            sessionId: _sid,
                            value: Int32List.fromList([idx]),
                          );
                          setState(() {});
                        },
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: active ? p.accent : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '屏${idx + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: active
                                    ? p.accentForeground
                                    : p.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                _divider(),
              ],
            );
          }),
          // Quality & Display
          _capsuleAction(
            p: p,
            icon: Icons.hd_outlined,
            label: '画质',
            active: _panel == _CapsulePanel.quality,
            onTap: () => _togglePanel(_CapsulePanel.quality),
          ),
          const SizedBox(width: 2),
          // Audio & Input
          _capsuleAction(
            p: p,
            icon: _muteAudio
                ? Icons.volume_off_rounded
                : Icons.volume_up_rounded,
            label: '键鼠音频',
            active: _panel == _CapsulePanel.input,
            onTap: () => _togglePanel(_CapsulePanel.input),
          ),
          const SizedBox(width: 2),
          // Quick Actions
          _capsuleAction(
            p: p,
            icon: Icons.bolt_rounded,
            label: '快捷操作',
            active: _panel == _CapsulePanel.actions,
            onTap: () => _togglePanel(_CapsulePanel.actions),
          ),
          _divider(),
          // Pin / Auto-hide
          _capsuleIcon(
            p: p,
            tooltip: _autoHide ? '固定悬浮条' : '自动贴边收起',
            icon: _autoHide
                ? Icons.push_pin_outlined
                : Icons.push_pin_rounded,
            color: _autoHide ? p.textSecondary : p.accent,
            onTap: () {
              setState(() => _autoHide = !_autoHide);
              _uiCtrl.setCapsuleAutoHide(_autoHide);
              showToast(_autoHide ? '悬浮胶囊已设为自动贴边收起' : '悬浮胶囊已固定在顶部');
            },
          ),
          // Fullscreen
          Obx(() {
            final fs = stateGlobal.fullscreen.value;
            return _capsuleIcon(
              p: p,
              tooltip: fs ? '退出全屏' : '全屏显示',
              icon: fs
                  ? Icons.fullscreen_exit_rounded
                  : Icons.fullscreen_rounded,
              color: p.textSecondary,
              onTap: () => stateGlobal.setFullscreen(!fs),
            );
          }),
          const SizedBox(width: 4),
          // Disconnect Button
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => clientClose(_sid, widget.ffi),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: p.statusDanger,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.close_rounded, size: 13, color: Colors.white),
                    SizedBox(width: 3),
                    Text(
                      '断开',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Container(
      width: 1,
      height: 14,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: Colors.white.withAlpha(32),
    );
  }

  Widget _capsuleChip({
    required ModernPalette p,
    required bool active,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: active ? Colors.white.withAlpha(24) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _capsuleAction({
    required ModernPalette p,
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return _capsuleChip(
      p: p,
      active: active,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: active ? p.accent : p.textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? p.accent : p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _capsuleIcon({
    required ModernPalette p,
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Icon(icon, size: 15, color: color),
          ),
        ),
      ),
    );
  }

  Widget _buildPopover(ModernPalette p) {
    return Container(
      width: 312,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xF0181C24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withAlpha(30)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(165),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: _buildPopoverContent(p),
    );
  }

  Widget _buildPopoverContent(ModernPalette p) {
    switch (_panel) {
      case _CapsulePanel.perf:
        return Consumer<QualityMonitorModel>(
          builder: (_, qm, __) {
            final d = qm.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '实时传输状态',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _kvRow(p, '设备名称', _pi.hostname.isNotEmpty ? _pi.hostname : widget.id),
                _kvRow(p, '编码格式', d.codecFormat ?? '--'),
                _kvRow(p, '实时帧率', '${d.fps ?? '--'} FPS'),
                _kvRow(p, '端到端延迟', '${d.delay ?? '--'} ms'),
                _kvRow(p, '当前速率', d.speed ?? '--'),
              ],
            );
          },
        );

      case _CapsulePanel.quality:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '画质与帧率',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text('画面清晰度', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            const SizedBox(height: 6),
            Row(
              children: [
                _segBtn(p, '流畅', _quality == kRemoteImageQualityLow, () async {
                  setState(() => _quality = kRemoteImageQualityLow);
                  await bind.sessionSetImageQuality(
                    sessionId: _sid,
                    value: kRemoteImageQualityLow,
                  );
                  await bind.sessionSetCustomFps(
                    sessionId: _sid,
                    fps: _selectedFps,
                  );
                }),
                const SizedBox(width: 6),
                _segBtn(p, '均衡', _quality == kRemoteImageQualityBalanced, () async {
                  setState(() => _quality = kRemoteImageQualityBalanced);
                  await bind.sessionSetImageQuality(
                    sessionId: _sid,
                    value: kRemoteImageQualityBalanced,
                  );
                  await bind.sessionSetCustomFps(
                    sessionId: _sid,
                    fps: _selectedFps,
                  );
                }),
                const SizedBox(width: 6),
                _segBtn(p, '原画', _quality == kRemoteImageQualityBest, () async {
                  setState(() => _quality = kRemoteImageQualityBest);
                  await bind.sessionSetImageQuality(
                    sessionId: _sid,
                    value: kRemoteImageQualityBest,
                  );
                  await bind.sessionSetCustomFps(
                    sessionId: _sid,
                    fps: _selectedFps,
                  );
                }),
              ],
            ),
            const SizedBox(height: 12),
            Text('目标帧率上限', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            const SizedBox(height: 6),
            Row(
              children: [30, 60, 120].map((fps) {
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: fps == 120 ? 0 : 6),
                    child: _segBtn(
                      p,
                      '$fps FPS',
                      _selectedFps == fps,
                      () async {
                        setState(() => _selectedFps = fps);
                        await bind.sessionSetCustomFps(
                          sessionId: _sid,
                          fps: fps,
                        );
                      },
                      expand: false,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Text('画面缩放', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            const SizedBox(height: 6),
            Row(
              children: [
                _segBtn(p, '自适应', _viewStyle == kRemoteViewStyleAdaptive, () async {
                  setState(() => _viewStyle = kRemoteViewStyleAdaptive);
                  await bind.sessionSetViewStyle(
                    sessionId: _sid,
                    value: kRemoteViewStyleAdaptive,
                  );
                  widget.ffi.canvasModel.updateViewStyle();
                }),
                const SizedBox(width: 6),
                _segBtn(p, '原始比例', _viewStyle == kRemoteViewStyleOriginal, () async {
                  setState(() => _viewStyle = kRemoteViewStyleOriginal);
                  await bind.sessionSetViewStyle(
                    sessionId: _sid,
                    value: kRemoteViewStyleOriginal,
                  );
                  widget.ffi.canvasModel.updateViewStyle();
                }),
              ],
            ),
          ],
        );

      case _CapsulePanel.input:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '键鼠与音频',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            _popToggle(p, '同步远程桌面声音', !_muteAudio, (_) async {
              await bind.sessionToggleOption(
                sessionId: _sid,
                value: 'disable-audio',
              );
              await _syncSessionOptions();
            }),
            _popToggle(p, '显示远程鼠标指针', _showRemoteCursor, (_) async {
              await bind.sessionToggleOption(
                sessionId: _sid,
                value: 'show-remote-cursor',
              );
              await _syncSessionOptions();
            }),
            _popToggle(p, '同步剪贴板', !_disableClipboard, (_) async {
              await bind.sessionToggleOption(
                sessionId: _sid,
                value: 'disable-clipboard',
              );
              await _syncSessionOptions();
            }),
            _popToggle(p, '断开会话后自动锁屏', _lockAfterEnd, (_) async {
              await bind.sessionToggleOption(
                sessionId: _sid,
                value: 'lock-after-session-end',
              );
              await _syncSessionOptions();
            }),
          ],
        );

      case _CapsulePanel.actions:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '快捷操作',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _quickActionTile(
                    p: p,
                    title: 'Ctrl+Alt+Del',
                    sub: '呼出安全界面',
                    onTap: () {
                      bind.sessionCtrlAltDel(sessionId: _sid);
                      _closePanel();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _quickActionTile(
                    p: p,
                    title: '快速截屏',
                    sub: '截取当前画面',
                    onTap: () {
                      bind.sessionTakeScreenshot(
                        sessionId: _sid,
                        display: _pi.currentDisplay,
                      );
                      _closePanel();
                      showToast('已触发远程截屏');
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _quickActionTile(
                    p: p,
                    title: '文件传输',
                    sub: '打开文件窗口',
                    onTap: () {
                      _closePanel();
                      connect(context, widget.id, isFileTransfer: true);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _quickActionTile(
                    p: p,
                    title: '锁定远程电脑',
                    sub: '离开时一键锁屏',
                    onTap: () {
                      bind.sessionLockScreen(sessionId: _sid);
                      _closePanel();
                    },
                  ),
                ),
              ],
            ),
          ],
        );

      case _CapsulePanel.none:
        return const SizedBox.shrink();
    }
  }

  Widget _kvRow(ModernPalette p, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: TextStyle(fontSize: 12, color: p.textMuted)),
          Text(
            v,
            style: modernTabularStyle(fontSize: 12, color: p.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _segBtn(
    ModernPalette p,
    String label,
    bool active,
    VoidCallback onTap, {
    bool expand = true,
  }) {
    final child = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? p.accent : Colors.white.withAlpha(14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: active ? p.accentForeground : p.textPrimary,
            ),
          ),
        ),
      ),
    );
    return expand ? Expanded(child: child) : child;
  }

  Widget _popToggle(
    ModernPalette p,
    String label,
    bool val,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: p.textPrimary)),
          ModernToggle(value: val, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _quickActionTile({
    required ModernPalette p,
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withAlpha(18)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                style: TextStyle(fontSize: 10.5, color: p.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
