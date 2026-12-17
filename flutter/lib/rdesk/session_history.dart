import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' hide Dialog;
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/rdesk/rdesk_brand.dart';

/// Registro persistente de una atención de soporte técnico en RDesk (MiApp.cl).
class RDeskSessionRecord {
  final String id;
  final String startedAt;
  final String savedAt;
  final int durationSeconds;
  final String peerId;
  final String hostname;
  final String username;
  final String platform;
  final String ticketNumber;
  final String clientName;
  final String problem;
  final String resolution;

  const RDeskSessionRecord({
    required this.id,
    required this.startedAt,
    required this.savedAt,
    required this.durationSeconds,
    required this.peerId,
    required this.hostname,
    required this.username,
    required this.platform,
    required this.ticketNumber,
    required this.clientName,
    required this.problem,
    required this.resolution,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'started_at': startedAt,
        'saved_at': savedAt,
        'duration_seconds': durationSeconds,
        'peer_id': peerId,
        'hostname': hostname,
        'username': username,
        'platform': platform,
        'ticket_number': ticketNumber,
        'client_name': clientName,
        'problem': problem,
        'resolution': resolution,
      };

  static RDeskSessionRecord fromJson(Map<String, dynamic> map) {
    return RDeskSessionRecord(
      id: (map['id'] ?? '').toString(),
      startedAt: (map['started_at'] ?? '').toString(),
      savedAt: (map['saved_at'] ?? '').toString(),
      durationSeconds: (map['duration_seconds'] as num?)?.toInt() ?? 0,
      peerId: (map['peer_id'] ?? '').toString(),
      hostname: (map['hostname'] ?? '').toString(),
      username: (map['username'] ?? '').toString(),
      platform: (map['platform'] ?? '').toString(),
      ticketNumber: (map['ticket_number'] ?? '').toString(),
      clientName: (map['client_name'] ?? '').toString(),
      problem: (map['problem'] ?? '').toString(),
      resolution: (map['resolution'] ?? '').toString(),
    );
  }
}

/// Almacén local de historial de atenciones con exportación CSV (UTF-8 con BOM para Excel).
class RDeskHistoryStore {
  RDeskHistoryStore._();

  static const String _storageKey = 'rdesk-support-history';
  static const int _maxRecords = 500;

  static List<RDeskSessionRecord> loadAll() {
    try {
      final raw = bind.getLocalFlutterOption(k: _storageKey).trim();
      if (raw.isEmpty) return [];
      final decoded = json.decode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => RDeskSessionRecord.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v))))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _saveAll(List<RDeskSessionRecord> records) async {
    final trimmed = records.length > _maxRecords
        ? records.sublist(0, _maxRecords)
        : records;
    final payload = json.encode(trimmed.map((e) => e.toJson()).toList());
    await bind.setLocalFlutterOption(k: _storageKey, v: payload);
  }

  static Future<void> upsert(RDeskSessionRecord record) async {
    final list = loadAll();
    final idx = list.indexWhere((r) => r.id == record.id);
    if (idx >= 0) {
      list[idx] = record;
    } else {
      list.insert(0, record);
    }
    await _saveAll(list);
  }

  static Future<void> deleteById(String id) async {
    final list = loadAll()..removeWhere((r) => r.id == id);
    await _saveAll(list);
  }

  static Future<void> clearAll() async {
    await _saveAll([]);
  }

  static String _csvCell(String value) {
    final normalized = value.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final escaped = normalized.replaceAll('"', '""');
    return '"$escaped"';
  }

  static String formatDuration(int seconds) {
    final d = Duration(seconds: seconds < 0 ? 0 : seconds);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) return '${h}h ${m}m ${s}s';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }

  /// Genera CSV compatible con Excel en español (BOM UTF-8 + columnas claras).
  static String toCsv(List<RDeskSessionRecord> records) {
    final buffer = StringBuffer('\uFEFF');
    buffer.writeln([
      'Fecha Inicio',
      'Fecha Guardado',
      'Ticket',
      'Cliente / Empresa',
      'Peer ID',
      'Equipo (Hostname)',
      'Usuario',
      'Sistema Operativo',
      'Duración (min)',
      'Duración (texto)',
      'Problema reportado',
      'Acciones / Solución',
    ].map(_csvCell).join(','));

    for (final r in records) {
      final mins = (r.durationSeconds / 60.0).toStringAsFixed(1);
      buffer.writeln([
        r.startedAt,
        r.savedAt,
        r.ticketNumber,
        r.clientName,
        r.peerId,
        r.hostname,
        r.username,
        r.platform,
        mins,
        formatDuration(r.durationSeconds),
        r.problem,
        r.resolution,
      ].map(_csvCell).join(','));
    }
    return buffer.toString();
  }
}

/// Muestra el diálogo del historial de atenciones de MiApp.cl con búsqueda y exportación CSV.
Future<void> showRDeskHistoryDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => const _RDeskHistoryDialog(),
  );
}

class _RDeskHistoryDialog extends StatefulWidget {
  const _RDeskHistoryDialog();

  @override
  State<_RDeskHistoryDialog> createState() => _RDeskHistoryDialogState();
}

class _RDeskHistoryDialogState extends State<_RDeskHistoryDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<RDeskSessionRecord> _records = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _records = RDeskHistoryStore.loadAll();
    });
  }

  List<RDeskSessionRecord> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _records;
    return _records.where((r) {
      return r.ticketNumber.toLowerCase().contains(q) ||
          r.clientName.toLowerCase().contains(q) ||
          r.hostname.toLowerCase().contains(q) ||
          r.peerId.toLowerCase().contains(q) ||
          r.problem.toLowerCase().contains(q) ||
          r.resolution.toLowerCase().contains(q);
    }).toList();
  }

  int get _totalSeconds =>
      _filtered.fold<int>(0, (acc, item) => acc + item.durationSeconds);

  Future<void> _exportCsvToFile() async {
    final items = _filtered;
    if (items.isEmpty) {
      showToast('No hay atenciones para exportar');
      return;
    }
    final csv = RDeskHistoryStore.toCsv(items);
    if (isWeb || isMobile) {
      await Clipboard.setData(ClipboardData(text: csv));
      showToast('CSV copiado al portapapeles');
      return;
    }
    try {
      final stamp = DateTime.now().toIso8601String().substring(0, 10);
      final outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Exportar historial de atenciones RDesk (CSV)',
        fileName: 'rdesk-atenciones-$stamp.csv',
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (outputPath == null || outputPath.trim().isEmpty) return;
      final finalPath =
          outputPath.toLowerCase().endsWith('.csv') ? outputPath : '$outputPath.csv';
      await File(finalPath).writeAsString(csv, encoding: utf8);
      showToast('Historial exportado correctamente (.csv)');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: csv));
      showToast('No se pudo guardar archivo; CSV copiado al portapapeles');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = _filtered;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: SizedBox(
        width: 680,
        height: 560,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
              decoration: const BoxDecoration(
                color: RDeskBrand.bgDark,
                borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.history_rounded,
                      color: RDeskBrand.accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Historial de Atenciones · RDesk (MiApp.cl)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${items.length} registro(s) · Tiempo acumulado: ${RDeskHistoryStore.formatDuration(_totalSeconds)}',
                          style: const TextStyle(
                            color: RDeskBrand.mutedText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70),
                    tooltip: 'Cerrar',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: 'Buscar por ticket, cliente, equipo o ID...',
                  isDense: true,
                  border: const OutlineInputBorder(),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        ),
                ),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Aún no hay atenciones guardadas.\nDurante una sesión remota, abre el Panel de Soporte Técnico y presiona "Guardar en historial".',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color:
                                isDark ? RDeskBrand.mutedText : Colors.black54,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final r = items[index];
                        final dateShort = r.startedAt.length >= 16
                            ? r.startedAt.substring(0, 16).replaceAll('T', ' ')
                            : r.startedAt;
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? RDeskBrand.surfaceDark
                                : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withOpacity(0.08)
                                  : Colors.black.withOpacity(0.08),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color:
                                          RDeskBrand.accent.withOpacity(0.16),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      r.ticketNumber.isEmpty
                                          ? 'Sin ticket'
                                          : r.ticketNumber,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: RDeskBrand.accentDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      r.clientName.isEmpty
                                          ? '${r.hostname} (ID ${r.peerId})'
                                          : '${r.clientName} · ${r.hostname}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '$dateShort · ${RDeskHistoryStore.formatDuration(r.durationSeconds)}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? RDeskBrand.mutedText
                                          : Colors.black54,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18),
                                    tooltip: 'Eliminar registro',
                                    onPressed: () async {
                                      await RDeskHistoryStore.deleteById(r.id);
                                      _reload();
                                    },
                                  ),
                                ],
                              ),
                              if (r.problem.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Problema: ${r.problem}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                              if (r.resolution.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'Solución: ${r.resolution}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.black87,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  if (_records.isNotEmpty)
                    TextButton.icon(
                      onPressed: () async {
                        await RDeskHistoryStore.clearAll();
                        _reload();
                        showToast('Historial limpiado');
                      },
                      icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                      label: const Text('Limpiar todo'),
                    ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: items.isEmpty
                        ? null
                        : () async {
                            await Clipboard.setData(ClipboardData(
                                text: RDeskHistoryStore.toCsv(items)));
                            showToast('CSV copiado al portapapeles');
                          },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copiar CSV'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: items.isEmpty ? null : _exportCsvToFile,
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('Exportar .csv'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RDeskBrand.accent,
                      foregroundColor: RDeskBrand.bgDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
