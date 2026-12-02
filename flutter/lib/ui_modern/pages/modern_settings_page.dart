import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';

import '../dialogs/space_pairing_dialog.dart';
import '../services/lan_space_service.dart';
import '../theme/modern_tokens.dart';
import '../widgets/modern_components.dart';

enum ModernSettingsSection { general, security, quality, network, advanced }

class ModernSettingsPage extends StatefulWidget {
  final ModernSettingsSection initialSection;

  const ModernSettingsPage({
    Key? key,
    this.initialSection = ModernSettingsSection.general,
  }) : super(key: key);

  @override
  State<ModernSettingsPage> createState() => _ModernSettingsPageState();
}

class _ModernSettingsPageState extends State<ModernSettingsPage> {
  final _uiCtrl = ModernUiController.instance;
  final _spaceSvc = LanSpaceService.instance;

  late ModernSettingsSection _section;
  final _idServerCtrl = TextEditingController();
  final _relayServerCtrl = TextEditingController();
  final _apiServerCtrl = TextEditingController();
  final _keyCtrl = TextEditingController();

  bool _directServer = true;
  bool _lanDiscovery = true;
  bool _hwCodec = true;
  bool _textureRender = true;
  bool _d3dRender = true;
  bool _enableClipboard = true;
  bool _enableAudio = true;
  bool _enableFileTransfer = true;
  bool _openInTabs = false;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    _loadOptions();
  }

  @override
  void dispose() {
    _idServerCtrl.dispose();
    _relayServerCtrl.dispose();
    _apiServerCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final rawOpts = await bind.mainGetOptions();
      final map = rawOpts.isNotEmpty
          ? jsonDecode(rawOpts) as Map<String, dynamic>
          : <String, dynamic>{};
      final sc = ServerConfig.fromOptions(map);

      final directServer = await mainGetBoolOption(kOptionDirectServer);
      final lanDisc = await mainGetBoolOption(kOptionEnableLanDiscovery);
      final hw = await mainGetBoolOption(kOptionEnableHwcodec);
      final texRender = bind.mainGetUseTextureRender();
      final d3dRender = bind.mainGetLocalOption(key: kOptionD3DRender) != 'N';
      final clip = await mainGetBoolOption(kOptionEnableClipboard);
      final audio = await mainGetBoolOption(kOptionEnableAudio);
      final file = await mainGetBoolOption(kOptionEnableFileTransfer);
      final tabs = mainGetLocalBoolOptionSync(kOptionOpenNewConnInTabs);

      if (!mounted) return;
      setState(() {
        _idServerCtrl.text = sc.idServer;
        _relayServerCtrl.text = sc.relayServer;
        _apiServerCtrl.text = sc.apiServer;
        _keyCtrl.text = sc.key;
        _directServer = directServer;
        _lanDiscovery = lanDisc;
        _hwCodec = hw;
        _textureRender = texRender;
        _d3dRender = d3dRender;
        _enableClipboard = clip;
        _enableAudio = audio;
        _enableFileTransfer = file;
        _openInTabs = tabs;
      });
    } catch (e) {
      debugPrint('ModernSettingsPage load error: $e');
    }
  }

  Future<void> _saveServerConfig() async {
    try {
      await bind.mainSetOption(
        key: 'custom-rendezvous-server',
        value: _idServerCtrl.text.trim(),
      );
      await bind.mainSetOption(
        key: 'relay-server',
        value: _relayServerCtrl.text.trim(),
      );
      await bind.mainSetOption(
        key: 'api-server',
        value: _apiServerCtrl.text.trim(),
      );
      await bind.mainSetOption(
        key: 'key',
        value: _keyCtrl.text.trim(),
      );
      showToast('服务器配置已保存并应用');
    } catch (e) {
      showToast('保存失败：$e');
    }
  }

  Future<void> _importServerFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final txt = data?.text?.trim() ?? '';
    if (txt.isEmpty) {
      showToast('剪贴板为空');
      return;
    }
    try {
      final sc = ServerConfig.decode(txt);
      setState(() {
        _idServerCtrl.text = sc.idServer;
        _relayServerCtrl.text = sc.relayServer;
        _apiServerCtrl.text = sc.apiServer;
        _keyCtrl.text = sc.key;
      });
      await _saveServerConfig();
    } catch (_) {
      showToast('无法识别剪贴板中的服务器配置串');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.resolve(context, _uiCtrl.accent.value);

    return Row(
      children: [
        Container(
          width: 176,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: p.borderSubtle)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Text(
                  '偏好设置',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.textMuted,
                  ),
                ),
              ),
              _subNav(p, '常规与外观', ModernSettingsSection.general),
              _subNav(p, '空间与安全', ModernSettingsSection.security),
              _subNav(p, '画质与性能', ModernSettingsSection.quality),
              _subNav(p, '网络与服务器', ModernSettingsSection.network),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1, color: p.borderSubtle),
              ),
              _subNav(p, '高级设置', ModernSettingsSection.advanced),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 14, 26, 28),
            child: _buildSectionBody(p),
          ),
        ),
      ],
    );
  }

  Widget _subNav(ModernPalette p, String label, ModernSettingsSection s) {
    final active = _section == s;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => setState(() => _section = s),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: active ? p.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? p.accent : p.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionBody(ModernPalette p) {
    switch (_section) {
      case ModernSettingsSection.general:
        return _buildGeneral(p);
      case ModernSettingsSection.security:
        return _buildSecurity(p);
      case ModernSettingsSection.quality:
        return _buildQuality(p);
      case ModernSettingsSection.network:
        return _buildNetwork(p);
      case ModernSettingsSection.advanced:
        return _buildAdvanced(p);
    }
  }

  Widget _sectionHeader(ModernPalette p, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(fontSize: 12, color: p.textMuted)),
        ],
      ),
    );
  }

  Widget _toggleRow({
    required ModernPalette p,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              ModernToggle(value: value, onChanged: onChanged),
            ],
          ),
        ),
        if (showDivider) Divider(height: 1, color: p.borderSubtle),
      ],
    );
  }

  Widget _buildGeneral(ModernPalette p) {
    return Obx(() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(p, '常规与外观', '自定义极简风格主色、深浅主题与远控窗口形态'),
            ModernCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '主题主色调',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _accentChoice(p, '科技青', const Color(0xFF00D2B4), ModernAccent.cyan),
                      const SizedBox(width: 10),
                      _accentChoice(p, '科技蓝', const Color(0xFF3B82F6), ModernAccent.blue),
                      const SizedBox(width: 10),
                      _accentChoice(p, '极简黑白', const Color(0xFFE2E8F0), ModernAccent.mono),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ModernCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Column(
                children: [
                  _toggleRow(
                    p: p,
                    title: '每个远程会话使用独立沉浸窗口',
                    subtitle: '类似 UU 远程，关闭后将合并在同一个多标签窗口中',
                    value: !_openInTabs,
                    onChanged: (independent) async {
                      setState(() => _openInTabs = !independent);
                      await mainSetLocalBoolOption(
                        kOptionOpenNewConnInTabs,
                        !independent,
                      );
                      showToast('已更新远控窗口模式');
                    },
                  ),
                  _toggleRow(
                    p: p,
                    title: '远控顶部悬浮胶囊默认自动贴边隐藏',
                    subtitle: '鼠标移至画面顶部居中时自动滑出控制条',
                    value: _uiCtrl.capsuleAutoHide.value,
                    onChanged: (v) => _uiCtrl.setCapsuleAutoHide(v),
                  ),
                  _toggleRow(
                    p: p,
                    title: '启用极简现代界面 (Modern UI)',
                    subtitle: '关闭后立即切回 RustDesk 原版经典界面',
                    value: _uiCtrl.enabled.value,
                    showDivider: false,
                    onChanged: (v) async {
                      await _uiCtrl.setEnabled(v);
                      showToast(v ? '已启用现代界面' : '已切回原版经典界面');
                    },
                  ),
                ],
              ),
            ),
          ],
        ));
  }

  Widget _accentChoice(
    ModernPalette p,
    String label,
    Color swatch,
    ModernAccent kind,
  ) {
    final active = _uiCtrl.accent.value == kind;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _uiCtrl.setAccent(kind),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: active ? p.accentSoft : p.pillBg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: active ? p.accentBorder : p.borderSubtle,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: swatch,
                  border: Border.all(color: p.borderStrong),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? p.textPrimary : p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSecurity(ModernPalette p) {
    return Obx(() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(p, '空间与安全', '管理个人设备免密直连空间与本机被控权限'),
            ModernCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.hub_rounded, color: p.accent, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _spaceSvc.isInSpace
                              ? '已加入：${_spaceSvc.spaceName.value} (#${_spaceSvc.spaceTag.value})'
                              : '尚未加入个人设备空间',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '多台个人设备绑定同一空间口令，自动启用局域网直连并跳过密码弹窗',
                          style: TextStyle(fontSize: 12, color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ModernPrimaryButton(
                    height: 34,
                    label: _spaceSvc.isInSpace ? '管理配对' : '立即配置',
                    onPressed: () => showSpacePairingDialog(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ModernCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Column(
                children: [
                  _toggleRow(
                    p: p,
                    title: '局域网直连优先',
                    subtitle: '设备同处内网时跳过公网服务器，直接连接内网 IP',
                    value: _spaceSvc.preferLanDirect.value,
                    onChanged: (v) => _spaceSvc.setPreferLanDirect(v),
                  ),
                  _toggleRow(
                    p: p,
                    title: '允许剪贴板双向同步',
                    subtitle: '远程控制时共享文本与图片剪贴板',
                    value: _enableClipboard,
                    onChanged: (v) async {
                      setState(() => _enableClipboard = v);
                      await mainSetBoolOption(kOptionEnableClipboard, v);
                    },
                  ),
                  _toggleRow(
                    p: p,
                    title: '允许远程文件传输',
                    subtitle: '支持主控端向本机收发文件',
                    value: _enableFileTransfer,
                    showDivider: false,
                    onChanged: (v) async {
                      setState(() => _enableFileTransfer = v);
                      await mainSetBoolOption(kOptionEnableFileTransfer, v);
                    },
                  ),
                ],
              ),
            ),
          ],
        ));
  }

  Widget _buildQuality(ModernPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(p, '画质与性能', '优化编解码器硬件加速与远程声音传输'),
        ModernCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              _toggleRow(
                p: p,
                title: '启用 GPU 硬件编解码加速',
                subtitle: '使用 NVENC / VideoToolbox / QSV 显著降低 CPU 占用与延迟',
                value: _hwCodec,
                onChanged: (v) async {
                  setState(() => _hwCodec = v);
                  await mainSetBoolOption(kOptionEnableHwcodec, v);
                  showToast('已更新硬件编解码设置');
                },
              ),
              _toggleRow(
                p: p,
                title: '启用 GPU 纹理直出渲染',
                subtitle: '绕过 Dart 软件像素拷贝，直接通过 Metal / D3D 纹理输出高刷画面',
                value: _textureRender,
                onChanged: (v) async {
                  setState(() => _textureRender = v);
                  await bind.mainSetLocalOption(
                    key: kOptionTextureRender,
                    value: v ? 'Y' : 'N',
                  );
                  showToast('已更新纹理直出渲染设置');
                },
              ),
              if (isWindows)
                _toggleRow(
                  p: p,
                  title: '启用 D3D11 显存零拷贝渲染',
                  subtitle: '4K/120FPS 必备：解码帧驻留 GPU 显存直出，若个别双显卡黑屏可关闭',
                  value: _d3dRender,
                  onChanged: (v) async {
                    setState(() => _d3dRender = v);
                    await bind.mainSetLocalOption(
                      key: kOptionD3DRender,
                      value: v ? 'Y' : 'N',
                    );
                    showToast('已更新 D3D11 零拷贝渲染设置');
                  },
                ),
              _toggleRow(
                p: p,
                title: '允许远程音频传输',
                subtitle: '将被控电脑的声音实时同步到主控端',
                value: _enableAudio,
                showDivider: false,
                onChanged: (v) async {
                  setState(() => _enableAudio = v);
                  await mainSetBoolOption(kOptionEnableAudio, v);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNetwork(ModernPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(p, '网络与服务器', '配置自建 ID / 中继服务器，以及局域网发现与直连监听'),
        ModernCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '自建服务器配置（留空则使用默认公共节点）',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              _field(p, 'ID 服务器 (hbbs)', _idServerCtrl, '例如：rs.yourdomain.com'),
              const SizedBox(height: 12),
              _field(p, '中继服务器 (hbbr)', _relayServerCtrl, '例如：rs.yourdomain.com'),
              const SizedBox(height: 12),
              _field(p, 'API 服务器（可选）', _apiServerCtrl, '例如：https://api.yourdomain.com'),
              const SizedBox(height: 12),
              _field(p, 'Key 公钥', _keyCtrl, '输入自建服务器的 id_ed25519.pub 内容'),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ModernGhostButton(
                    height: 34,
                    icon: Icons.content_paste_rounded,
                    label: '一键粘贴加密配置串',
                    onPressed: _importServerFromClipboard,
                  ),
                  const SizedBox(width: 10),
                  ModernPrimaryButton(
                    height: 34,
                    label: '保存并应用',
                    onPressed: _saveServerConfig,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ModernCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              _toggleRow(
                p: p,
                title: '启用局域网直接 IP 访问 (端口 21118)',
                subtitle: '允许同局域网设备绕过公网服务器毫秒级直连本机',
                value: _directServer,
                onChanged: (v) async {
                  setState(() => _directServer = v);
                  await mainSetBoolOption(kOptionDirectServer, v);
                },
              ),
              _toggleRow(
                p: p,
                title: '启用局域网设备自动发现',
                subtitle: '在同局域网内自动广播发现其他 RustDesk 设备',
                value: _lanDiscovery,
                showDivider: false,
                onChanged: (v) async {
                  setState(() => _lanDiscovery = v);
                  await mainSetBoolOption(kOptionEnableLanDiscovery, v);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdvanced(ModernPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(p, '高级设置', '需要调整极客参数或插件选项时，可随时切换原版完整设置页'),
        ModernCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '切回原版完整设置界面',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '包含代理、黑白名单、快捷键映射、虚拟显示器等全部底层开关（随时可切回现代 UI）',
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              ModernGhostButton(
                height: 34,
                label: '切换到原版界面',
                onPressed: () async {
                  await _uiCtrl.setEnabled(false);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _field(
    ModernPalette p,
    String label,
    TextEditingController ctrl,
    String hint,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: p.textSecondary)),
        const SizedBox(height: 6),
        SizedBox(
          height: 38,
          child: TextField(
            controller: ctrl,
            style: modernTabularStyle(fontSize: 12.5, color: p.textPrimary),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(fontSize: 12, color: p.textMuted),
              filled: true,
              fillColor: p.bgInput,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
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
    );
  }
}
