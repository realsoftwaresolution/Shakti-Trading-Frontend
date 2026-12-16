import 'dart:developer';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';

/// API calls of the Reassortment screen (Transaction menu):
///   GET    rough-entry/reassort?companyCode=            -> list (masters)
///   GET    rough-entry/reassort/stock?companyCode=&managerId=&excludeId=
///                                                       -> { data: [stock rows] }
///   GET    rough-entry/reassort/:id                     -> { master, issues, items }
///   POST   rough-entry/reassort/save                    -> body { master, issues, items }
///   PUT    rough-entry/reassort/save/:id                -> body { master, issues, items }
///   DELETE rough-entry/reassort/full/:id
class ReassortmentApi {
  ReassortmentApi._();
  static final ReassortmentApi to = ReassortmentApi._();

  final RxList<Map<String, dynamic>> list = <Map<String, dynamic>>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isDeleteLoading = false.obs;

  DefaultController get _dc => Get.find<DefaultController>();
  String get _base => '${ApiService.to.baseUrl}rough-entry/reassort';

  String _errorMessage(Object error, String fallback) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) return data['message'].toString();
      if (data is String && data.trim().isNotEmpty) return data;
      if (error.response?.statusCode == 404) {
        return '$fallback (Reassortment API not found - please restart the API)';
      }
    }
    return fallback;
  }

  List<Map<String, dynamic>> _maps(dynamic data) {
    final raw = data is List ? data : (data is Map && data['data'] is List ? data['data'] as List : const []);
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Reassortment list of the selected company (Search screen).
  Future<void> getList({bool force = false}) async {
    if (!force && list.isNotEmpty) return;
    try {
      final res = await ApiService.to.dio.get(_base, queryParameters: {'companyCode': _dc.companyCode.value});
      list.assignAll(_maps(res.data));
    } catch (e) {
      log('Reassortment getList error: $e');
      list.clear();
    }
  }

  /// Polish stock of a manager (one row per stock group).
  Future<List<Map<String, dynamic>>?> getStock({required int managerId, int? excludeId}) async {
    try {
      final res = await ApiService.to.dio.get('$_base/stock', queryParameters: {
        'companyCode': _dc.companyCode.value,
        'managerId': managerId,
        if (excludeId != null && excludeId > 0) 'excludeId': excludeId,
      });
      return _maps(res.data);
    } catch (e) {
      log('Reassortment getStock error: $e');
      await errorDialog(messageText: _errorMessage(e, 'Could not load Polish Stock'));
      return null;
    }
  }

  /// One Reassortment: { master, issues, items }, or null.
  Future<Map<String, dynamic>?> getById(int id) async {
    try {
      final res = await ApiService.to.dio.get('$_base/$id');
      return res.data is Map ? Map<String, dynamic>.from(res.data as Map) : null;
    } catch (e) {
      log('Reassortment getById error: $e');
      await errorDialog(messageText: _errorMessage(e, 'Could not load Reassortment $id'));
      return null;
    }
  }

  /// Save (id null = new). Returns true when saved.
  Future<bool> save({int? id, required Map<String, dynamic> body}) async {
    isLoading.value = true;
    try {
      final res = (id != null && id > 0)
          ? await ApiService.to.dio.put('$_base/save/$id', data: body)
          : await ApiService.to.dio.post('$_base/save', data: body);
      final msg = (res.data is Map && res.data['message'] != null)
          ? res.data['message'].toString()
          : 'Reassortment Saved Successfully';
      await successDialog(messageText: msg);
      await getList(force: true);
      return true;
    } catch (e) {
      log('Reassortment save error: $e');
      await errorDialog(messageText: _errorMessage(e, 'Failed to save Reassortment'));
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> delete(int id) async {
    isDeleteLoading.value = true;
    try {
      final res = await ApiService.to.dio.delete('$_base/full/$id');
      final msg = (res.data is Map && res.data['message'] != null)
          ? res.data['message'].toString()
          : 'Reassortment Deleted Successfully';
      await successDialog(messageText: msg);
      await getList(force: true);
      return true;
    } catch (e) {
      log('Reassortment delete error: $e');
      await errorDialog(messageText: _errorMessage(e, 'Failed to delete Reassortment'));
      return false;
    } finally {
      isDeleteLoading.value = false;
    }
  }
}
