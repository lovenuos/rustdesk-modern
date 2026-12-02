import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:get/get.dart';

const String kModernOptionSpaceName = 'modern-space-name';
const String kModernOptionSpaceSecret = 'modern-space-secret';
const String kModernOptionSpacePreferLan = 'modern-space-prefer-lan';
const String kModernOptionSpaceAutoAuth = 'modern-space-auto-auth';

class LanPeerInfo {
  final String id;
  final String ip;
  final String hostname;
  final String username;
  final String platform;
  final bool online;

  const LanPeerInfo({
    required this.id,
    required this.ip,
    required this.hostname,
    required this.username,
    required this.platform,
    required this.online,
  });

  factory LanPeerInfo.fromJson(Map<String, dynamic> json) {
    final onlineRaw = json['online'];
    final isOnline = onlineRaw == true || onlineRaw == 'true';
    return LanPeerInfo(
      id: (json['id'] ?? '').toString().trim(),
      ip: (json['ip'] ?? '').toString().trim(),
      hostname: (json['hostname'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      platform: (json['platform'] ?? '').toString(),
      online: isOnline,
    );
  }
}

/// Pure-Dart SHA-256 for zero-dependency key derivation (keeps pubspec.lock intact).
class _PureSha256 {
  static const List<int> _k = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static int _rotr(int x, int n) => ((x >>> n) | (x << (32 - n))) & 0xffffffff;

  static Uint8List digest(List<int> input) {
    final bitLen = input.length * 8;
    final padLen = ((input.length + 9 + 63) ~/ 64) * 64;
    final msg = Uint8List(padLen);
    msg.setRange(0, input.length, input);
    msg[input.length] = 0x80;
    final bd = ByteData.view(msg.buffer);
    bd.setUint32(padLen - 8, (bitLen ~/ 0x100000000) & 0xffffffff, Endian.big);
    bd.setUint32(padLen - 4, bitLen & 0xffffffff, Endian.big);

    var h0 = 0x6a09e667;
    var h1 = 0xbb67ae85;
    var h2 = 0x3c6ef372;
    var h3 = 0xa54ff53a;
    var h4 = 0x510e527f;
    var h5 = 0x9b05688c;
    var h6 = 0x1f83d9ab;
    var h7 = 0x5be0cd19;

    final w = Uint32List(64);
    for (var offset = 0; offset < padLen; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
      for (var i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final out = Uint8List(32);
    final outBd = ByteData.view(out.buffer);
    final hs = [h0, h1, h2, h3, h4, h5, h6, h7];
    for (var i = 0; i < 8; i++) {
      outBd.setUint32(i * 4, hs[i], Endian.big);
    }
    return out;
  }

  static Uint8List stretch(String passphrase, String domain, {int rounds = 4096}) {
    var acc = digest(utf8.encode('$domain::$passphrase'));
    final salt = utf8.encode(domain);
    for (var i = 0; i < rounds; i++) {
      final buf = Uint8List(acc.length + salt.length + 4);
      buf.setRange(0, acc.length, acc);
      buf.setRange(acc.length, acc.length + salt.length, salt);
      buf[acc.length + salt.length] = (i >> 24) & 0xff;
      buf[acc.length + salt.length + 1] = (i >> 16) & 0xff;
      buf[acc.length + salt.length + 2] = (i >> 8) & 0xff;
      buf[acc.length + salt.length + 3] = i & 0xff;
      acc = digest(buf);
    }
    return acc;
  }
}

/// Decentralized Personal Space (Shared Space Passphrase) & LAN Auto-Direct service.
///
/// Reuses RustDesk's existing permanent password & direct-IP access channels so
/// devices in the same Personal Space connect in 1 click without password prompts,
/// while keeping zero protocol/codegen changes.
class LanSpaceService extends GetxController {
  static LanSpaceService get instance {
    if (!Get.isRegistered<LanSpaceService>()) {
      Get.put(LanSpaceService(), permanent: true);
    }
    return Get.find<LanSpaceService>();
  }

  final RxString spaceName = ''.obs;
  final RxString spaceTag = ''.obs;
  final RxBool inSpace = false.obs;
  final RxBool preferLanDirect = true.obs;
  final RxBool autoAuthEnabled = true.obs;
  final RxBool discovering = false.obs;
  final RxMap<String, LanPeerInfo> lanPeersById = <String, LanPeerInfo>{}.obs;

  String _derivedPassword = '';
  String _rawPassphrase = '';
  Timer? _discoveryTimer;
  bool _initialized = false;

  bool get isInSpace => inSpace.value;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _loadFromLocalOptions();
    await refreshLanPeers();
    startPeriodicDiscovery();
  }

  @override
  void onClose() {
    _discoveryTimer?.cancel();
    super.onClose();
  }

  Future<void> _loadFromLocalOptions() async {
    try {
      final savedName = bind.mainGetLocalOption(key: kModernOptionSpaceName);
      final savedSecret = bind.mainGetLocalOption(key: kModernOptionSpaceSecret);
      final preferLan = bind.mainGetLocalOption(key: kModernOptionSpacePreferLan);
      final autoAuth = bind.mainGetLocalOption(key: kModernOptionSpaceAutoAuth);

      preferLanDirect.value = preferLan != 'N';
      autoAuthEnabled.value = autoAuth != 'N';

      if (savedName.isNotEmpty && savedSecret.isNotEmpty) {
        final decoded = _decodeStoredPassphrase(savedSecret);
        if (decoded.isNotEmpty) {
          spaceName.value = savedName;
          _rawPassphrase = decoded;
          _computeDerived(savedName, decoded);
          inSpace.value = _derivedPassword.isNotEmpty;
        }
      }
    } catch (e) {
      debugPrint('LanSpaceService load error: $e');
    }
  }

  void _computeDerived(String name, String passphrase) {
    final keyMaterial = _PureSha256.stretch(
      passphrase,
      'rustdesk.modern.space.v1:$name',
      rounds: 2048,
    );
    final b64 = base64UrlEncode(keyMaterial).replaceAll('=', '');
    _derivedPassword = b64.substring(0, 24);
    final tagBytes = _PureSha256.digest(utf8.encode('tag:$name:$_derivedPassword'));
    spaceTag.value = tagBytes
        .take(4)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
  }

  String _encodeStoredPassphrase(String raw) {
    final bytes = utf8.encode(raw);
    final masked = Uint8List(bytes.length);
    for (var i = 0; i < bytes.length; i++) {
      masked[i] = bytes[i] ^ ((0x5A + i * 17) & 0xff);
    }
    return base64UrlEncode(masked);
  }

  String _decodeStoredPassphrase(String encoded) {
    try {
      final masked = base64Url.decode(encoded);
      final bytes = Uint8List(masked.length);
      for (var i = 0; i < masked.length; i++) {
        bytes[i] = masked[i] ^ ((0x5A + i * 17) & 0xff);
      }
      return utf8.decode(bytes);
    } catch (_) {
      return '';
    }
  }

  /// Create or join a Personal Space. Automatically configures permanent password,
  /// LAN discovery, and direct IP access so peer devices connect seamlessly.
  Future<bool> joinOrCreateSpace({
    required String name,
    required String passphrase,
  }) async {
    final cleanName = name.trim().isEmpty ? '我的设备空间' : name.trim();
    final cleanPass = passphrase.trim();
    if (cleanPass.length < 4) {
      return false;
    }

    _computeDerived(cleanName, cleanPass);

    final ok = await bind.mainSetPermanentPasswordWithResult(
      password: _derivedPassword,
    );
    if (!ok) {
      _derivedPassword = '';
      spaceTag.value = '';
      inSpace.value = false;
      return false;
    }

    // Ensure permanent password works without manual click confirmation and LAN direct access is ready.
    await bind.mainSetOption(
      key: kOptionVerificationMethod,
      value: kUseBothPasswords,
    );
    await bind.mainSetOption(key: kOptionApproveMode, value: '');
    await bind.mainSetOption(key: kOptionDirectServer, value: 'Y');
    await bind.mainSetOption(key: kOptionEnableLanDiscovery, value: 'Y');

    await bind.mainSetLocalOption(key: kModernOptionSpaceName, value: cleanName);
    await bind.mainSetLocalOption(
      key: kModernOptionSpaceSecret,
      value: _encodeStoredPassphrase(cleanPass),
    );
    await bind.mainSetLocalOption(
      key: kModernOptionSpacePreferLan,
      value: preferLanDirect.value ? 'Y' : 'N',
    );
    await bind.mainSetLocalOption(
      key: kModernOptionSpaceAutoAuth,
      value: autoAuthEnabled.value ? 'Y' : 'N',
    );

    spaceName.value = cleanName;
    _rawPassphrase = cleanPass;
    inSpace.value = true;
    await triggerDiscover();
    return true;
  }

  Future<void> leaveSpace() async {
    spaceName.value = '';
    spaceTag.value = '';
    _derivedPassword = '';
    _rawPassphrase = '';
    inSpace.value = false;
    await bind.mainSetLocalOption(key: kModernOptionSpaceName, value: '');
    await bind.mainSetLocalOption(key: kModernOptionSpaceSecret, value: '');
  }

  Future<void> setPreferLanDirect(bool v) async {
    preferLanDirect.value = v;
    await bind.mainSetLocalOption(
      key: kModernOptionSpacePreferLan,
      value: v ? 'Y' : 'N',
    );
  }

  Future<void> setAutoAuthEnabled(bool v) async {
    autoAuthEnabled.value = v;
    await bind.mainSetLocalOption(
      key: kModernOptionSpaceAutoAuth,
      value: v ? 'Y' : 'N',
    );
  }

  /// Pairing string for QR code or one-click copy/paste across personal devices.
  String encodePairingCode() {
    if (!isInSpace) return '';
    final payload = jsonEncode({
      'n': spaceName.value,
      'p': _rawPassphrase,
    });
    return 'rdspace://v1/${base64UrlEncode(utf8.encode(payload))}';
  }

  Future<bool> joinFromPairingCode(String rawCode) async {
    try {
      final trimmed = rawCode.trim();
      final body = trimmed.startsWith('rdspace://v1/')
          ? trimmed.substring('rdspace://v1/'.length)
          : trimmed;
      final normalized = base64Url.normalize(body);
      final map = jsonDecode(utf8.decode(base64Url.decode(normalized)))
          as Map<String, dynamic>;
      final n = (map['n'] ?? '我的设备空间').toString();
      final p = (map['p'] ?? '').toString();
      if (p.length < 4) return false;
      return joinOrCreateSpace(name: n, passphrase: p);
    } catch (_) {
      return false;
    }
  }

  void startPeriodicDiscovery() {
    _discoveryTimer?.cancel();
    if (!isDesktop || desktopType != DesktopType.main) return;
    _discoveryTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (discovering.value) return;
      triggerDiscover();
    });
  }

  Future<void> triggerDiscover() async {
    if (isWeb || discovering.value) return;
    discovering.value = true;
    try {
      await bind.mainDiscover();
      await Future.delayed(const Duration(milliseconds: 800));
      await refreshLanPeers();
    } catch (e) {
      debugPrint('LanSpaceService discover error: $e');
    } finally {
      discovering.value = false;
    }
  }

  Future<void> refreshLanPeers() async {
    if (isWeb) return;
    try {
      final raw = await bind.mainGetLanPeers();
      if (raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final next = <String, LanPeerInfo>{};
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final info = LanPeerInfo.fromJson(item);
          if (info.id.isNotEmpty) {
            next[info.id] = info;
          }
        }
      }
      lanPeersById.assignAll(next);
    } catch (e) {
      debugPrint('LanSpaceService refreshLanPeers error: $e');
    }
  }

  LanPeerInfo? findLanInfo(String id) {
    final cleanId = id.replaceAll(' ', '');
    return lanPeersById[cleanId];
  }

  bool isLanReachable(String id) {
    final info = findLanInfo(id);
    return info != null && info.ip.isNotEmpty && info.online;
  }

  /// Smart connect: prefers LAN direct IP when reachable and automatically injects
  /// the Personal Space derived secret so zero password prompts interrupt the user.
  Future<void> connectSmart(
    BuildContext context,
    String peerId, {
    bool isFileTransfer = false,
    bool isViewCamera = false,
    bool isTerminal = false,
    String? manualPassword,
  }) async {
    final cleanId = peerId.replaceAll(' ', '');
    if (cleanId.isEmpty) return;

    var target = cleanId;
    final lanInfo = findLanInfo(cleanId);
    final useLan = preferLanDirect.value &&
        lanInfo != null &&
        lanInfo.ip.isNotEmpty &&
        lanInfo.online;

    if (useLan) {
      final customPort = await bind.mainGetOption(key: kOptionDirectAccessPort);
      final trimmedPort = customPort.trim();
      if (trimmedPort.isNotEmpty && trimmedPort != '21118') {
        target = lanInfo.ip.contains(':')
            ? '[${lanInfo.ip}]:$trimmedPort'
            : '${lanInfo.ip}:$trimmedPort';
      } else {
        target = lanInfo.ip;
      }
    }

    String? effectivePassword = manualPassword;
    if ((effectivePassword == null || effectivePassword.isEmpty) &&
        isInSpace &&
        autoAuthEnabled.value) {
      effectivePassword = _derivedPassword;
    }

    await connect(
      context,
      target,
      isFileTransfer: isFileTransfer,
      isViewCamera: isViewCamera,
      isTerminal: isTerminal,
      password: effectivePassword,
    );
  }
}
