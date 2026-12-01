import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' hide Dialog;
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/lan_space_service.dart';
import '../theme/modern_tokens.dart';
import '../widgets/modern_components.dart';

Future<void> showSpacePairingDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => const _SpacePairingDialog(),
  );
}

class _SpacePairingDialog extends StatefulWidget {
  const _SpacePairingDialog();

  @override
  State<_SpacePairingDialog> createState() => _SpacePairingDialogState();
}

class _SpacePairingDialogState extends State<_SpacePairingDialog> {
  final _spaceSvc = LanSpaceService.instance;
  final _nameCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  bool _pasteMode = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl.text = _spaceSvc.spaceName.value.isNotEmpty
        ? _spaceSvc.spaceName.value
        : '我的设备空间';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _passCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitCreateOrJoin() async {
    if (_busy) return;
    final pass = _passCtrl.text.trim();
    if (pass.length < 4) {
      showToast('空间口令至少需要 4 位字符');
      return;
    }
    setState(() => _busy = true);
    final ok = await _spaceSvc.joinOrCreateSpace(
      name: _nameCtrl.text.trim(),
      passphrase: pass,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      showToast('已加入个人设备空间，同局域网设备现可一键免密直连');
      Navigator.of(context).pop();
    } else {
      showToast('设置空间口令失败，请确认后台服务已运行');
    }
  }

  Future<void> _submitPairingCode() async {
    if (_busy) return;
    final raw = _codeCtrl.text.trim();
    if (raw.isEmpty) {
      showToast('请先粘贴配对串');
      return;
    }
    setState(() => _busy = true);
    final ok = await _spaceSvc.joinFromPairingCode(raw);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      showToast('配对成功，已加入设备空间');
      Navigator.of(context).pop();
    } else {
      showToast('配对串格式无效，请检查后重试');
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final txt = data?.text?.trim() ?? '';
    if (txt.isEmpty) {
      showToast('剪贴板为空');
      return;
    }
    _codeCtrl.text = txt;
    await _submitPairingCode();
  }

  @override
  Widget build(BuildContext context) {
    final p = ModernPalette.resolve(
      context,
      ModernUiController.instance.accent.value,
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Obx(() {
        final joined = _spaceSvc.isInSpace;
        final pairingCode = _spaceSvc.encodePairingCode();

        return Container(
          width: 440,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: p.bgSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.borderStrong),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(110),
                blurRadius: 36,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.accentBorder),
                    ),
                    child: Icon(Icons.hub_rounded, size: 18, color: p.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          joined ? '我的设备空间' : '开启局域网免密设备空间',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '多台自己的设备使用同一空间口令，局域网自动直连免输密码',
                          style: TextStyle(fontSize: 12, color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 18, color: p.textMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (joined) ...[
                ModernCard(
                  padding: const EdgeInsets.all(14),
                  backgroundColor: p.bgInput,
                  child: Row(
                    children: [
                      if (pairingCode.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: QrImageView(
                            data: pairingCode,
                            version: QrVersions.auto,
                            size: 92,
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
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
                                Expanded(
                                  child: Text(
                                    _spaceSvc.spaceName.value,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '空间指纹：#${_spaceSvc.spaceTag.value}',
                              style: modernTabularStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ModernGhostButton(
                              height: 30,
                              icon: Icons.copy_rounded,
                              label: '复制配对串给其他设备',
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: pairingCode));
                                showToast('已复制空间配对串，在另一台设备点击「粘贴配对串」即可加入');
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildOptionRow(
                  p: p,
                  title: '同局域网设备自动走内网直连',
                  subtitle: '检测到同局域网在线时，优先直连内网 IP（1~3ms）',
                  value: _spaceSvc.preferLanDirect.value,
                  onChanged: (v) => _spaceSvc.setPreferLanDirect(v),
                ),
                const SizedBox(height: 10),
                _buildOptionRow(
                  p: p,
                  title: '自动使用空间口令免密连接',
                  subtitle: '点击设备卡片直接进入画面，跳过密码弹窗',
                  value: _spaceSvc.autoAuthEnabled.value,
                  onChanged: (v) => _spaceSvc.setAutoAuthEnabled(v),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ModernGhostButton(
                      height: 34,
                      label: '退出当前空间',
                      onPressed: () async {
                        await _spaceSvc.leaveSpace();
                        showToast('已退出设备空间');
                      },
                    ),
                    ModernPrimaryButton(
                      height: 34,
                      label: '完成',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    _modeChip(p, '输入空间口令', !_pasteMode, () {
                      setState(() => _pasteMode = false);
                    }),
                    const SizedBox(width: 8),
                    _modeChip(p, '粘贴配对串', _pasteMode, () {
                      setState(() => _pasteMode = true);
                    }),
                  ],
                ),
                const SizedBox(height: 14),
                if (!_pasteMode) ...[
                  Text('空间名称', style: TextStyle(fontSize: 12, color: p.textSecondary)),
                  const SizedBox(height: 6),
                  _buildInput(p, _nameCtrl, hint: '例如：家里与办公设备'),
                  const SizedBox(height: 12),
                  Text('空间口令（所有自己的设备填同一句）',
                      style: TextStyle(fontSize: 12, color: p.textSecondary)),
                  const SizedBox(height: 6),
                  _buildInput(
                    p,
                    _passCtrl,
                    hint: '输入至少 4 位口令，将自动派生 24 位加密密钥',
                    obscure: _obscure,
                    suffix: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 16,
                        color: p.textMuted,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                    onSubmitted: (_) => _submitCreateOrJoin(),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      ModernGhostButton(
                        height: 36,
                        label: '取消',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 10),
                      ModernPrimaryButton(
                        height: 36,
                        label: _busy ? '正在应用...' : '创建 / 加入空间',
                        onPressed: _busy ? null : _submitCreateOrJoin,
                      ),
                    ],
                  ),
                ] else ...[
                  Text('粘贴来自其他设备的 rdspace:// 配对串',
                      style: TextStyle(fontSize: 12, color: p.textSecondary)),
                  const SizedBox(height: 6),
                  _buildInput(
                    p,
                    _codeCtrl,
                    hint: 'rdspace://v1/...',
                    onSubmitted: (_) => _submitPairingCode(),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ModernGhostButton(
                        height: 36,
                        icon: Icons.content_paste_rounded,
                        label: '从剪贴板读取并加入',
                        onPressed: _busy ? null : _pasteFromClipboard,
                      ),
                      ModernPrimaryButton(
                        height: 36,
                        label: _busy ? '正在配对...' : '立即加入',
                        onPressed: _busy ? null : _submitPairingCode,
                      ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        );
      }),
    );
  }

  Widget _modeChip(ModernPalette p, String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active ? p.accentSoft : p.pillBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? p.accentBorder : p.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              color: active ? p.accent : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInput(
    ModernPalette p,
    TextEditingController ctrl, {
    required String hint,
    bool obscure = false,
    Widget? suffix,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      onSubmitted: onSubmitted,
      style: TextStyle(fontSize: 13, color: p.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 12.5, color: p.textMuted),
        filled: true,
        fillColor: p.bgInput,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: p.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: p.accentBorder),
        ),
      ),
    );
  }

  Widget _buildOptionRow({
    required ModernPalette p,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 13, color: p.textPrimary)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        ModernToggle(value: value, onChanged: onChanged),
      ],
    );
  }
}
