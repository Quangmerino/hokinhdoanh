import '../models/models.dart';
import 'csv_exporter_stub.dart' if (dart.library.js_interop) 'csv_exporter_web.dart' as impl;

class CsvExporter {
  static String _esc(String value) {
    final cleaned = value.replaceAll('"', '""').replaceAll('\n', ' ');
    return '"$cleaned"';
  }

  static Future<String> exportOrdersCsv(List<OrderRecordModel> orders, String periodLabel) {
    final buf = StringBuffer();
    buf.writeln('MaDon,NgayGio,LoaiDon,TongTien,GiaVon,LaiGop,DaThanhToan,ConNo,MoTa');
    for (final o in orders) {
      final profit = o.orderType == 'SALE' ? (o.totalAmount - o.cogs) : 0;
      buf.writeln(
        '${o.id},${_esc(o.dateStr)},${o.orderType},${o.totalAmount},${o.cogs},$profit,${o.paidAmount},${o.debtAmount},${_esc(o.description)}',
      );
    }
    final safePeriod = periodLabel.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return impl.saveOrDownloadCsv(
      filename: 'bao_cao_don_hang_$safePeriod.csv',
      csvContent: buf.toString(),
    );
  }

  static Future<String> exportCashflowCsv(List<CashTxModel> txs, String periodLabel) {
    final buf = StringBuffer();
    buf.writeln('MaPhieu,NgayGio,LoaiDongTien,Nhom,PhuongThuc,SoTien,DienGiai');
    for (final tx in txs) {
      buf.writeln(
        '${tx.id},${_esc(tx.dateStr)},${tx.flow},${_esc(tx.category)},${tx.method},${tx.amount},${_esc(tx.note)}',
      );
    }
    final safePeriod = periodLabel.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return impl.saveOrDownloadCsv(
      filename: 'so_quy_thu_chi_$safePeriod.csv',
      csvContent: buf.toString(),
    );
  }

  static Future<String> exportHouseholdsDebtCsv(List<HouseholdModel> households) {
    final buf = StringBuffer();
    buf.writeln('MaHo,TenHoGiaDinh,ChuHo,SoDienThoai,DiaChi,DuNoHienTai,VoDangGiu,HanMucNo');
    for (final h in households) {
      buf.writeln(
        '${h.id},${_esc(h.name)},${_esc(h.headName)},${_esc(h.phone)},${_esc(h.address)},${h.currentDebt},${h.containerOwed},${h.creditLimit}',
      );
    }
    return impl.saveOrDownloadCsv(
      filename: 'cong_no_ho_gia_dinh.csv',
      csvContent: buf.toString(),
    );
  }
}
