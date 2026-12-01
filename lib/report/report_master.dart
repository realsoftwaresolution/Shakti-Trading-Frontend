import 'dart:developer';

import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';

/// Report Type (ReportTypeMst): All, Confirm, Issue, PacketTracking, Pending, Stock
class ReportTypeItem {
  final int code;
  final String name;
  final int sortId;

  ReportTypeItem({required this.code, required this.name, required this.sortId});

  factory ReportTypeItem.fromJson(Map<String, dynamic> j) => ReportTypeItem(
        code: int.tryParse('${j['ReportTypeCode']}') ?? 0,
        name: (j['ReportTypeName'] ?? '').toString(),
        sortId: int.tryParse('${j['SortID']}') ?? 0,
      );
}

/// Report (ReportMst) the logged-in user may open.
class ReportItem {
  final int code;
  final String name;
  final String heading;
  final int typeCode;
  final int sortId;

  /// Which report screen of the web app opens it (null = not built in web yet).
  final String? webKey;

  ReportItem({
    required this.code,
    required this.name,
    required this.heading,
    required this.typeCode,
    required this.sortId,
    required this.webKey,
  });

  bool get isAvailable => webKey != null && webKey!.trim().isNotEmpty;

  /// Key used by the report screen, e.g. PARTY_PAYABLE -> 'PARTY PAYABLE'.
  String get screenKey => isAvailable ? webKey!.trim().toUpperCase().replaceAll('_', ' ') : '';

  String get title => heading.trim().isNotEmpty ? heading : name;

  factory ReportItem.fromJson(Map<String, dynamic> j) {
    final key = j['WebKey']?.toString();
    return ReportItem(
      code: int.tryParse('${j['ReportCode']}') ?? 0,
      name: (j['ReportName'] ?? '').toString().trim(),
      heading: (j['ReportHeading'] ?? '').toString().trim(),
      typeCode: int.tryParse('${j['ReportTypeCode']}') ?? 0,
      sortId: int.tryParse('${j['SortID']}') ?? 0,
      webKey: (key == null || key.trim().isEmpty) ? null : key.trim(),
    );
  }
}

/// Loads report types + reports from GET rough-entry/report-master.
/// Admin gets every active report; other users the ones in their Report Rights.
class ReportMasterApi {
  ReportMasterApi._();
  static final ReportMasterApi to = ReportMasterApi._();

  final RxList<ReportTypeItem> types = <ReportTypeItem>[].obs;
  final RxList<ReportItem> reports = <ReportItem>[].obs;
  final RxBool isLoading = false.obs;
  final RxString error = ''.obs;

  List<ReportItem> reportsOfType(int? typeCode) =>
      typeCode == null ? const [] : reports.where((r) => r.typeCode == typeCode).toList();

  Future<void> load() async {
    isLoading.value = true;
    error.value = '';
    try {
      final res = await ApiService.to.dio.get('${ApiService.to.baseUrl}rough-entry/report-master');
      final data = res.data is Map ? res.data as Map : const {};
      types.assignAll(((data['types'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ReportTypeItem.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => a.sortId.compareTo(b.sortId)));
      reports.assignAll(((data['reports'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ReportItem.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => a.sortId != b.sortId ? a.sortId.compareTo(b.sortId) : a.code.compareTo(b.code)));
    } catch (e) {
      log('ReportMasterApi.load error: $e');
      error.value = 'Could not load the report list. Please check the API server and try again.';
    } finally {
      isLoading.value = false;
    }
  }
}
