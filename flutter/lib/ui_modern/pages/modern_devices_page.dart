import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' hide Dialog;
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dialogs/space_pairing_dialog.dart';
import '../services/lan_space_service.dart';
import '../theme/modern_tokens.dart';
import '../widgets/modern_components.dart';

enum _DeviceFilter { all, fav, recent, lan }

class ModernDevicesPage extends StatefulWidget {
  const ModernDevicesPage({Key? key}) : super(key: key);

  @override
  State<ModernDevicesPage> createState() => _ModernDevicesPageState();
}

class _ModernDevicesPageState extends State<ModernDevicesPage> {
  static const _eventTag = 'modern_devices_page';
  final _quickConnectCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final _spaceSvc = LanSpaceService.instance;

  _DeviceFilter _filter = _DeviceFilter.all;
  bool _pwdVisible = false;
  bool _svcStopped = false;
  String _searchText = '';

  List<Peer> _recentPeers = [];
  List<Peer> _lanPeers = [];
  Set<String> _favIds = {};
  final Map<String, bool> _onlineMap = {};

  // macOS permissions watch state
  Timer? _permTimer;
  bool _macScreenOk = true;
  bool _macAccOk = true;
  bool _macInputOk = true;

  @override
  void initState() {
    super.initState();
    gFFI.serverModel.fetchID();
    _spaceSvc.init();
    _registerEvents();
    _loadAllPeers();
    _refreshServiceState();
    if (isMacOS) {
      _refreshMacPermissions();
      _permTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _refreshMacPermissions(),
      );
    }
  }

  @override
  void dispose() {
    _permTimer?.cancel();
    platformFFI.unregisterEventHandler('load_recent_peers', _eventTag);
    platformFFI.unregisterEventHandler('load_lan_peers', _eventTag);
    platformFFI.unregisterEventHandler('callback_query_onlines', _eventTag);
    _quickConnectCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _registerEvents() {
    platformFFI.registerEventHandler('load_recent_peers', _eventTag, (evt) async {
      final parsed = _parsePeersPayload(evt['peers']);
      if (!mounted) return;
      setState(() => _recentPeers = parsed);
      _queryOnlineStates();
    });
    platformFFI.registerEventHandler('load_lan_peers', _eventTag, (evt) async {
      final parsed = _parsePeersPayload(evt['peers']);
      await _spaceSvc.refreshLanPeers();
      if (!mounted) return;
      setState(() => _lanPeers = parsed);
    });
    platformFFI.registerEventHandler('callback_query_onlines', _eventTag, (evt) async {
      final onlines = (evt['onlines'] ?? '').toString().split(',');
      final offlines = (evt['offlines'] ?? '').toString().split(',');
      var changed = false;
      for (final id in onlines) {
        if (id.isNotEmpty && _onlineMap[id] != true) {
          _onlineMap[id] = true;
          changed = true;
        }
      }
      for (final id in offlines) {
        if (id.isNotEmpty && _onlineMap[id] != false) {
          _onlineMap[id] = false;
          changed = true;
        }
      }
      if (changed && mounted) {
        setState(() {});
      }
    });
  }

  List<Peer> _parsePeersPayload(dynamic raw) {
    if (raw == null) return [];
    final text = raw.toString();
    if (text.isEmpty) return [];
    try {
      final list = jsonDecode(text);
      if (list is! List) return [];
      return list
          .whereType<Map<String, dynamic>>()
          .map((m) => Peer.fromJson(m))
          .where((p) => p.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _loadAllPeers() async {
    try {
      final favs = await bind.mainGetFav();
      if (mounted) {
        setState(() => _favIds = favs.toSet());
      }
    } catch (_) {}
    await bind.mainLoadRecentPeers();
    await bind.mainLoadLanPeers();
    await _spaceSvc.refreshLanPeers();
  }

  Future<void> _refreshServiceState() async {
    try {
      final stopped = await mainGetBoolOption(kOptionStopService);
      if (mounted) {
        setState(() => _svcStopped = stopped);
      }
    } catch (_) {}
  }

  void _refreshMacPermissions() {
    if (!isMacOS || !mounted) return;
    try {
      final screenOk = bind.isOutgoingOnly() ||
          bind.mainIsCanScreenRecording(prompt: false);
      final accOk =
          bind.isOutgoingOnly() || bind.mainIsProcessTrusted(prompt: false);
      final inputOk = bind.mainIsCanInputMonitoring(prompt: false);
      if (screenOk != _macScreenOk ||
          accOk != _macAccOk ||
          inputOk != _macInputOk) {
        setState(() {
          _macScreenOk = screenOk;
          _macAccOk = accOk;
          _macInputOk = inputOk;
        });
      }
    } catch (_) {}
  }

  void _queryOnlineStates() {
    final ids = <String>{
      ..._recentPeers.map((e) => e.id),
      ..._favIds,
    }.where((id) => id.isNotEmpty).toList();
    if (ids.isNotEmpty) {
      bind.queryOnlines(ids: ids);
    }
  }

  List<Peer> _buildVisiblePeers() {
    final merged = <String, Peer>{};
    for (final p in _recentPeers) {
      merged[p.id] = p;
    }
    for (final p in _lanPeers) {
      if (!merged.containsKey(p.id)) {
        merged[p.id] = p;
      }
    }
    for (final lan in _spaceSvc.lanPeersById.values) {
      if (!merged.containsKey(lan.id)) {
        merged[lan.id] = Peer(
          id: lan.id,
          hash: '',
          password: '',
          username: lan.username,
          hostname: lan.hostname,
          platform: lan.platform,
          alias: '',
          tags: [],
          forceAlwaysRelay: false,
          rdpPort: '',
          rdpUsername: '',
          loginName: '',
          device_group_name: '',
          note: '',
        );
      }
    }

    var list = merged.values.toList();

    switch (_filter) {
      case _DeviceFilter.all:
        break;
      case _DeviceFilter.fav:
        list = list.where((p) => _favIds.contains(p.id)).toList();
        break;
      case _DeviceFilter.recent:
        final recentSet = _recentPeers.map((e) => e.id).toSet();
        list = list.where((p) => recentSet.contains(p.id)).toList();
        break;
      case _DeviceFilter.lan:
        list = list
            .where((p) => _spaceSvc.findLanInfo(p.id) != null || _lanPeers.any((l) => l.id == p.id))
            .toList();
        break;
    }

    final q = _searchText.trim().toLowerCase();
    if (q.isNotEmpty) {
      final qCompact = q.replaceAll(' ', '');
      list = list.where((p) {
        return p.alias.toLowerCase().contains(q) ||
            p.hostname.toLowerCase().contains(q) ||
            p.username.toLowerCase().contains(q) ||
            p.id.toLowerCase().contains(qCompact);
      }).toList();
    }

    // Sort: LAN reachable first, then online, then favorites.
    list.sort((a, b) {
      final aLan = _spaceSvc.isLanReachable(a.id) ? 1 : 0;
      final bLan = _spaceSvc.isLanReachable(b.id) ? 1 : 0;
      if (aLan != bLan) return bLan.compareTo(aLan);
      final aOn = (_onlineMap[a.id] == true || aLan == 1) ? 1 : 0;
      final bOn = (_onlineMap[b.id] == true || bLan == 1) ? 1 : 0;
      if (aOn != bOn) return bOn.compareTo(aOn);
      final aFav = _favIds.contains(a.id) ? 1 : 0;
      final bFav = _favIds.contains(b.id) ? 1 : 0;
      return bFav.compareTo(aFav);
    });

    return list;
  }

  Future<void> _toggleFav(String id) async {
    final next = Set<String>.from(_favIds);
    final added = !next.contains(id);
    if (added) {
      next.add(id);
    } else {
      next.remove(id);
    }
    await bind.mainStoreFav(favs: next.toList());
    if (mounted) {
      setState(() => _favIds = next);
    }
    showToast(added ? '已添加到收藏' : '已取消收藏');
  }

  Future<void> _showRenameDialog(Peer peer) async {
    final p = ModernPalette.resolve(
      context,
      ModernUiController.instance.accent.value,
    );
    final ctrl = TextEditingController(
      text: peer.alias.isNotEmpty ? peer.alias : peer.hostname,
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 360,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: p.bgSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.borderStrong),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '修改设备备注',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                style: TextStyle(fontSize: 13, color: p.textPrimary),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: p.bgInput,
                  hintText: '输入便于识别的名称',
                  hintStyle: TextStyle(fontSize: 12.5, color: p.textMuted),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(color: p.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(color: p.accentBorder),
                  ),
                ),
                onSubmitted: (_) async {
                  await bind.mainSetPeerAlias(id: peer.id, alias: ctrl.text.trim());
                  await _loadAllPeers();
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ModernGhostButton(
                    height: 32,
                    label: '取消',
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                  const SizedBox(width: 8),
                  ModernPrimaryButton(
                    height: 32,
                    label: '保存',
                    onPressed: () async {
                      await bind.mainSetPeerAlias(
                        id: peer.id,
                        alias: ctrl.text.trim(),
                      );
                      await _loadAllPeers();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      showToast('已更新设备备注');
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _handleQuickConnect({bool isFileTransfer = false}) async {
    final target = _quickConnectCtrl.text.trim();
    if (target.isEmpty) {
      showToast('请输入远程设备 ID 或局域网 IP');
      return;
    }
    await _spaceSvc.connectSmart(
      context,
      target,
      isFileTransfer: isFileTransfer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.resolve(
      context,
      ModernUiController.instance.accent.value,
    );
    return ChangeNotifierProvider.value(
      value: gFFI.serverModel,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMacOS && (!_macScreenOk || !_macAccOk || !_macInputOk)) ...[
              _buildMacPermissionBanner(p),
              const SizedBox(height: 12),
            ],
            _buildLocalDeviceBar(p),
            const SizedBox(height: 16),
            _buildQuickConnectRow(p),
            const SizedBox(height: 20),
            _buildFilterBar(p),
            const SizedBox(height: 14),
            Expanded(
              child: Obx(() {
                // Subscribe to reactive LAN peers & space state.
                final _ = _spaceSvc.lanPeersById.length;
                final __ = _spaceSvc.spaceName.value;
                final peers = _buildVisiblePeers();
                if (peers.isEmpty) {
                  return _buildEmptyState(p);
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 860
                        ? 3
                        : (constraints.maxWidth >= 520 ? 2 : 1);
                    return GridView.builder(
                      itemCount: peers.length,
                      padding: const EdgeInsets.only(bottom: 12),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        mainAxisExtent: 144,
                      ),
                      itemBuilder: (_, idx) => _buildDeviceCard(p, peers[idx]),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacPermissionBanner(ModernPalette p) {
    Widget chip(String label, bool ok, VoidCallback onTap) {
      if (ok) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: p.statusWarn.withAlpha(36),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.statusWarn.withAlpha(115)),
              ),
              child: Text(
                '去开启 $label',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.statusWarn,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ModernCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      backgroundColor: p.statusWarn.withAlpha(20),
      borderColor: p.statusWarn.withAlpha(90),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_outlined, size: 16, color: p.statusWarn),
                const SizedBox(width: 8),
                Text(
                  '缺少 macOS 被控权限（未开启会导致远控无画面或无法操作）',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.textPrimary,
                  ),
                ),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              children: [
                chip('屏幕录制', _macScreenOk, () {
                  bind.mainIsCanScreenRecording(prompt: true);
                  launchUrl(Uri.parse(
                    'x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture',
                  ));
                }),
                chip('辅助功能', _macAccOk, () {
                  bind.mainIsProcessTrusted(prompt: true);
                  launchUrl(Uri.parse(
                    'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility',
                  ));
                }),
                chip('输入监控', _macInputOk, () {
                  bind.mainIsCanInputMonitoring(prompt: true);
                  launchUrl(Uri.parse(
                    'x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent',
                  ));
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalDeviceBar(ModernPalette p) {
    return Consumer<ServerModel>(
      builder: (context, server, _) {
        return ModernCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: p.pillBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '本机',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: server.serverId,
                      builder: (_, idVal, __) {
                        final rawId = idVal.text;
                        return MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () {
                              final clean = rawId.replaceAll(' ', '');
                              if (clean.isNotEmpty) {
                                Clipboard.setData(ClipboardData(text: clean));
                                showToast('已复制本机 ID：$rawId');
                              }
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  rawId,
                                  style: modernTabularStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Icon(
                                  Icons.copy_rounded,
                                  size: 13.5,
                                  color: p.textMuted,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    Container(
                      width: 1,
                      height: 14,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      color: p.borderSubtle,
                    ),
                    Text(
                      '临时密码',
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: server.serverPasswd,
                      builder: (_, pwdVal, __) {
                        final rawPwd = pwdVal.text;
                        return ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 52,
                            maxWidth: 96,
                          ),
                          child: Text(
                            _pwdVisible ? rawPwd : '••••••',
                            overflow: TextOverflow.ellipsis,
                            style: modernTabularStyle(
                              fontSize: 13,
                              color: p.textPrimary,
                            ),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 24, minHeight: 24),
                      tooltip: _pwdVisible ? '隐藏密码' : '显示密码',
                      icon: Icon(
                        _pwdVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 15,
                        color: p.textSecondary,
                      ),
                      onPressed: () =>
                          setState(() => _pwdVisible = !_pwdVisible),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 24, minHeight: 24),
                      tooltip: '刷新临时密码',
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 15,
                        color: p.textSecondary,
                      ),
                      onPressed: () async {
                        await bind.mainUpdateTemporaryPassword();
                        showToast('已刷新一次性访问密码');
                      },
                    ),
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    Obx(() {
                      final inSpace = _spaceSvc.isInSpace;
                      final name = _spaceSvc.spaceName.value;
                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => showSpacePairingDialog(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: inSpace ? p.accentSoft : p.pillBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color:
                                    inSpace ? p.accentBorder : p.borderSubtle,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.hub_rounded,
                                  size: 13,
                                  color: inSpace ? p.accent : p.textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  inSpace ? '空间：$name' : '配置免密空间',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: inSpace ? p.accent : p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _svcStopped ? '已暂停被控' : '允许被控',
                          style:
                              TextStyle(fontSize: 12, color: p.textSecondary),
                        ),
                        const SizedBox(width: 8),
                        ModernToggle(
                          value: !_svcStopped,
                          onChanged: (allow) async {
                            setState(() => _svcStopped = !allow);
                            await start_service(allow);
                            showToast(allow ? '已允许远程访问本机' : '已暂停远程访问本机');
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickConnectRow(ModernPalette p) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: TextField(
              controller: _quickConnectCtrl,
              style: modernTabularStyle(fontSize: 13.5, color: p.textPrimary),
              onSubmitted: (_) => _handleQuickConnect(),
              decoration: InputDecoration(
                hintText: '输入远程设备 ID 或局域网 IP 快速连接...',
                hintStyle: TextStyle(fontSize: 13, color: p.textMuted),
                prefixIcon: Icon(
                  Icons.desktop_windows_outlined,
                  size: 17,
                  color: p.textMuted,
                ),
                filled: true,
                fillColor: p.bgInput,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: BorderSide(color: p.borderSubtle),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: BorderSide(color: p.accentBorder, width: 1.2),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        ModernPrimaryButton(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          icon: Icons.play_arrow_rounded,
          label: '远程控制',
          onPressed: () => _handleQuickConnect(),
        ),
        const SizedBox(width: 8),
        ModernGhostButton(
          height: 44,
          width: 44,
          icon: Icons.folder_outlined,
          tooltip: '直接发起文件传输',
          onPressed: () => _handleQuickConnect(isFileTransfer: true),
        ),
      ],
    );
  }

  Widget _buildFilterBar(ModernPalette p) {
    Widget tab(String label, _DeviceFilter kind) {
      final active = _filter == kind;
      return GestureDetector(
        onTap: () => setState(() => _filter = kind),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: active ? p.pillActiveBg : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? p.textPrimary : p.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                '我的设备',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: p.pillBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    tab('全部', _DeviceFilter.all),
                    tab('收藏', _DeviceFilter.fav),
                    tab('最近', _DeviceFilter.recent),
                    tab('局域网', _DeviceFilter.lan),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Obx(() => ModernGhostButton(
                    height: 32,
                    width: 32,
                    icon: _spaceSvc.discovering.value
                        ? Icons.sync_rounded
                        : Icons.radar_rounded,
                    tooltip: '扫描同局域网设备',
                    onPressed: () async {
                      await _spaceSvc.triggerDiscover();
                      await _loadAllPeers();
                      showToast('已刷新局域网与设备状态');
                    },
                  )),
              const SizedBox(width: 8),
              SizedBox(
                width: 175,
                height: 32,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchText = v),
                  style: TextStyle(fontSize: 12, color: p.textPrimary),
                  decoration: InputDecoration(
                    hintText: '搜索设备或 ID...',
                    hintStyle: TextStyle(fontSize: 12, color: p.textMuted),
                    prefixIcon:
                        Icon(Icons.search_rounded, size: 15, color: p.textMuted),
                    filled: true,
                    fillColor: p.bgInput,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: p.borderSubtle),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: p.accentBorder),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceCard(ModernPalette p, Peer peer) {
    final lanInfo = _spaceSvc.findLanInfo(peer.id);
    final isLanOnline = lanInfo != null && lanInfo.online && lanInfo.ip.isNotEmpty;
    final isOnline = isLanOnline || _onlineMap[peer.id] == true || peer.online;
    final isFav = _favIds.contains(peer.id);
    final displayTitle = peer.alias.isNotEmpty
        ? peer.alias
        : (peer.hostname.isNotEmpty ? peer.hostname : peer.id);
    final platformText =
        peer.platform.isNotEmpty ? peer.platform : 'Desktop';

    return ModernCard(
      interactive: true,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.pillBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  modernPlatformIcon(peer.platform),
                  size: 20,
                  color: isOnline ? p.accent : p.textMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayTitle,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        if (isLanOnline) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: p.accentSoft,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '局域网直连',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: p.accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isLanOnline
                          ? '$platformText · ${lanInfo.ip}'
                          : '$platformText · ${formatID(peer.id)}',
                      overflow: TextOverflow.ellipsis,
                      style: modernTabularStyle(
                        fontSize: 11.5,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: p.pillBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isOnline ? p.statusOnline : p.statusOffline,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isOnline ? '在线' : '离线',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isOnline ? p.statusOnline : p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    tooltip: isFav ? '取消收藏' : '收藏设备',
                    icon: Icon(
                      isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 16,
                      color: isFav ? const Color(0xFFF59E0B) : p.textMuted,
                    ),
                    onPressed: () => _toggleFav(peer.id),
                  ),
                ],
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: isOnline
                    ? ModernPrimaryButton(
                        height: 32,
                        icon: Icons.play_arrow_rounded,
                        label: _spaceSvc.isInSpace ? '一键直连' : '远程控制',
                        onPressed: () => _spaceSvc.connectSmart(context, peer.id),
                      )
                    : ModernGhostButton(
                        height: 32,
                        icon: Icons.power_settings_new_rounded,
                        label: '尝试唤醒 (WOL)',
                        onPressed: () async {
                          await bind.mainWol(id: peer.id);
                          showToast('已向 $displayTitle 发送局域网唤醒包');
                        },
                      ),
              ),
              const SizedBox(width: 8),
              ModernGhostButton(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                icon: Icons.folder_outlined,
                label: '文件',
                onPressed: () => _spaceSvc.connectSmart(
                  context,
                  peer.id,
                  isFileTransfer: true,
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                tooltip: '更多操作',
                color: p.bgSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: p.borderStrong),
                ),
                onSelected: (action) async {
                  if (action == 'rename') {
                    await _showRenameDialog(peer);
                  } else if (action == 'connect_id') {
                    await connect(context, peer.id);
                  } else if (action == 'wol') {
                    await bind.mainWol(id: peer.id);
                    showToast('已发送 WOL 唤醒包');
                  } else if (action == 'remove') {
                    await bind.mainRemovePeer(id: peer.id);
                    await _loadAllPeers();
                    showToast('已移除设备记录');
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'rename',
                    child: Text('修改备注名', style: TextStyle(fontSize: 12.5, color: p.textPrimary)),
                  ),
                  PopupMenuItem(
                    value: 'connect_id',
                    child: Text('通过 ID 常规连接', style: TextStyle(fontSize: 12.5, color: p.textPrimary)),
                  ),
                  PopupMenuItem(
                    value: 'wol',
                    child: Text('局域网唤醒 (WOL)', style: TextStyle(fontSize: 12.5, color: p.textPrimary)),
                  ),
                  PopupMenuItem(
                    value: 'remove',
                    child: Text('删除记录', style: TextStyle(fontSize: 12.5, color: p.statusDanger)),
                  ),
                ],
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: p.pillBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: p.borderSubtle),
                  ),
                  child: Icon(Icons.more_horiz_rounded, size: 16, color: p.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ModernPalette p) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.devices_other_rounded, size: 42, color: p.textMuted),
          const SizedBox(height: 12),
          Text(
            '暂无匹配的设备',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '在上方输入设备 ID 连接，或开启「免密设备空间」自动发现同局域网设备',
            style: TextStyle(fontSize: 12, color: p.textMuted),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ModernPrimaryButton(
                height: 34,
                icon: Icons.hub_rounded,
                label: '配置局域网免密空间',
                onPressed: () => showSpacePairingDialog(context),
              ),
              const SizedBox(width: 10),
              ModernGhostButton(
                height: 34,
                icon: Icons.radar_rounded,
                label: '扫描局域网',
                onPressed: () async {
                  await _spaceSvc.triggerDiscover();
                  await _loadAllPeers();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
