import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../domain/models/app_settings.dart';

class ConnectivityResult {
  const ConnectivityResult({required this.ok, required this.message});
  final bool ok;
  final String message;
}

/// Real live API connectivity tester so users know immediately in Settings
/// whether their Doubao / OpenAI / LLM keys and base URLs are reachable & valid.
class ApiConnectivityService {
  ApiConnectivityService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  Future<ConnectivityResult> testDoubaoAsr(String apiKey) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      return const ConnectivityResult(ok: false, message: '请先填写豆包 API Key');
    }
    try {
      // Query a random UUID: valid key returns API status code (e.g. 20000001/45000001/etc.)
      // while invalid auth returns 401/403 or auth error header.
      final resp = await _client
          .post(
            Uri.parse('https://openspeech.bytedance.com/api/v3/auc/bigmodel/query'),
            headers: {
              'Content-Type': 'application/json',
              'X-Api-Key': key,
              'X-Api-Resource-Id': 'volc.seedasr.auc',
              'X-Api-Request-Id': const Uuid().v4(),
              'X-Api-Sequence': '-1',
            },
            body: '{}',
          )
          .timeout(const Duration(seconds: 15));

      final apiCode = resp.headers['x-api-status-code'] ?? '';
      final apiMsg = resp.headers['x-api-message'] ?? '';

      if (resp.statusCode == 401 ||
          resp.statusCode == 403 ||
          apiCode.startsWith('45000010') ||
          apiMsg.toLowerCase().contains('auth') ||
          apiMsg.toLowerCase().contains('unauthorized') ||
          apiMsg.toLowerCase().contains('invalid key')) {
        return ConnectivityResult(
          ok: false,
          message: '鉴权失败（HTTP ${resp.statusCode} ${apiCode.isNotEmpty ? "[$apiCode]" : ""}）：请检查豆包 Key 是否正确',
        );
      }

      if (resp.statusCode < 500) {
        return const ConnectivityResult(
          ok: true,
          message: '豆包 2.0 接口连通且鉴权正常',
        );
      }
      return ConnectivityResult(
        ok: false,
        message: '豆包服务异常（HTTP ${resp.statusCode}）',
      );
    } catch (e) {
      return ConnectivityResult(ok: false, message: '网络请求失败：$e');
    }
  }

  Future<ConnectivityResult> testOpenAiCompatible({
    required String baseUrl,
    required String apiKey,
    required String label,
  }) async {
    final cleanUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final key = apiKey.trim();
    if (cleanUrl.isEmpty || key.isEmpty) {
      return ConnectivityResult(ok: false, message: '请先填写 $label 的地址与 API Key');
    }
    try {
      final resp = await _client
          .get(
            Uri.parse('$cleanUrl/models'),
            headers: {
              'Authorization': 'Bearer $key',
              if (cleanUrl.contains('xiaomimimo')) 'api-key': key,
            },
          )
          .timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        var countHint = '';
        try {
          final parsed = jsonDecode(resp.body);
          if (parsed is Map && parsed['data'] is List) {
            countHint = '（可用模型 ${(parsed['data'] as List).length} 个）';
          }
        } catch (_) {}
        return ConnectivityResult(ok: true, message: '$label 连接成功$countHint');
      }
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        return ConnectivityResult(
          ok: false,
          message: '$label API Key 无效或无权限（HTTP ${resp.statusCode}）',
        );
      }
      return ConnectivityResult(
        ok: false,
        message: '$label 返回 HTTP ${resp.statusCode}，请核对 Base URL',
      );
    } catch (e) {
      return ConnectivityResult(ok: false, message: '网络请求失败：$e');
    }
  }

  Future<ConnectivityResult> testActiveAsr(AppSettings settings) async {
    if (settings.transcriptionMode == TranscriptionMode.localModel) {
      return const ConnectivityResult(
        ok: false,
        message: '本机离线模型将在下个版本开放下载，当前请先使用外部云端 API',
      );
    }
    return switch (settings.asrProvider) {
      AsrProviderType.doubao => testDoubaoAsr(settings.doubaoApiKey),
      AsrProviderType.mimo => testOpenAiCompatible(
        baseUrl: settings.mimoBaseUrl,
        apiKey: settings.mimoApiKey,
        label: '小米 MiMo',
      ),
      AsrProviderType.openaiCompatible => testOpenAiCompatible(
        baseUrl: settings.openaiAsrBaseUrl,
        apiKey: settings.openaiAsrApiKey,
        label: 'OpenAI 兼容接口',
      ),
    };
  }
}
