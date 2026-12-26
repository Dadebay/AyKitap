import 'package:dio/dio.dart';
import '../models/support_conversation.dart';
import '../network/api_exception.dart';
import '../network/dio_client.dart';

class SupportApiService {
  static const conversations = '/problems/my';
  static String conversation(int id) => '$conversations/$id';
  static String messages(int id) => '${conversation(id)}/messages';
  static String validatedText(String text) {
    final value = text.trim();
    if (value.isEmpty || value.length > 5000) {
      throw const FormatException(
          'Support messages must contain 1–5000 characters.');
    }
    return value;
  }

  static Future<Map<String, dynamic>> _get(String path) async {
    try {
      final response = await DioClient.instance.get(path);
      return Map<String, dynamic>.from(response.data['data'] as Map);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  static Future<List<SupportConversation>> list() async {
    final data = await _get(conversations);
    final items = (data['items'] as List? ?? const [])
        .map((e) =>
            SupportConversation.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    items.sort((a, b) => (b.lastMessageAt ?? b.createdAt)
        .compareTo(a.lastMessageAt ?? a.createdAt));
    return items;
  }

  static Future<int> unreadCount() async =>
      (await _get('$conversations/unread-count'))['unread_count'] as int? ?? 0;
  static Future<SupportConversation> get(int id) async =>
      SupportConversation.fromJson(await _get(conversation(id)));
  static Future<int> create(String text) async {
    try {
      final response = await DioClient.instance
          .post('/problems', data: {'problem': validatedText(text)});
      return (response.data['data'] as Map)['id'] as int;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  static Future<SupportConversation> send(int id, String text) async {
    try {
      final response = await DioClient.instance
          .post(messages(id), data: {'body': validatedText(text)});
      return SupportConversation.fromJson(
          Map<String, dynamic>.from(response.data['data'] as Map));
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
