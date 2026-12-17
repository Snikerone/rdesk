import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/rdesk/rdesk_brand.dart';
import 'package:flutter_hbb/rdesk/session_history.dart';

class _TicketNoteDraft {
  final String recordId;
  final DateTime startedAt;
  String ticketNumber = '';
  String clientName = '';
  String problem = '';
  String resolution = '';

  _TicketNoteDraft(String peerId)
      : startedAt = DateTime.now(),
        recordId =
            '${peerId}_${DateTime.now().millisecondsSinceEpoch}';
}

final Map<String, _TicketNoteDraft> _ticketDrafts = {};

_TicketNoteDraft _getOrCreateDraft(String peerId) {
  return _ticketDrafts.putIfAbsent(peerId, () => _TicketNoteDraft(peerId));
}

String _formatUptime(int seconds) {
  if (seconds <= 0) return 'No disponible';
  final d = Duration(seconds: seconds);
  final days = d.inDays;
  final hours = d.inHours.remainder(24);
  final mins = d.inMinutes.remainder(60);
  if (days > 0) return '${days}d ${hours}h ${mins}m';
  if (hours > 0) return '${hours}h ${mins}m';
  return '${mins}m';
}

String _formatDuration(Duration d) {
  final h = d.inHours.toString().padLeft(2, '0');
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

/// Abre el panel de Diagnóstico Remoto y Notas de Ticket para el técnico de MiApp.cl.
Future<void> showRDeskSupportDialog(
  BuildContext context, {
  required String peerId,
  required FFI ffi,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => _RDeskSupportDialog(peerId: peerId, ffi: ffi),
  );
}

class _RDeskSupportDialog extends StatefulWidget {
  final String peerId;
  final FFI ffi;

  const _RDeskSupportDialog({
    required this.peerId,
    required this.ffi,
  });

  @override
  State<_RDeskSupportDialog> createState() => _RDeskSupportDialogState();
}

class _RDeskSupportDialogState extends State<_RDeskSupportDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final _TicketNoteDraft _draft;
  late final TextEditingController _ticketCtrl;
  late final TextEditingController _clientCtrl;
  late final TextEditingController _problemCtrl;
  late final TextEditingController _resolutionCtrl;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _draft = _getOrCreateDraft(widget.peerId);
    _ticketCtrl = TextEditingController(text: _draft.ticketNumber);
    _clientCtrl = TextEditingController(text: _draft.clientName);
    _problemCtrl = TextEditingController(text: _draft.problem);
    _resolutionCtrl = TextEditingController(text: _draft.resolution);
  }

  @override
  void dispose() {
    _saveDraft();
    _tabController.dispose();
    _ticketCtrl.dispose();
    _clientCtrl.dispose();
    _problemCtrl.dispose();
    _resolutionCtrl.dispose();
    super.dispose();
  }

  void _saveDraft() {
    _draft.ticketNumber = _ticketCtrl.text.trim();
    _draft.clientName = _clientCtrl.text.trim();
    _draft.problem = _problemCtrl.text.trim();
    _draft.resolution = _resolutionCtrl.text.trim();
  }

  Map<String, dynamic> get _diag {
    final raw = widget.ffi.ffiModel.pi.platformAdditions['rdesk_diagnostics'];
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return const {};
  }

  String _buildDiagnosticsText() {
    final pi = widget.ffi.ffiModel.pi;
    final d = _diag;
    final b = StringBuffer()
      ..writeln('=== Diagnóstico RDesk (${RDeskBrand.companyName}) ===')
      ..writeln('Peer ID: ${widget.peerId}')
      ..writeln('Equipo (Hostname): ${pi.hostname}')
      ..writeln('Usuario: ${pi.username}')
      ..writeln(
          'Sistema Operativo: ${d['os_detail'] ?? pi.platform} (${d['arch'] ?? '-'})')
      ..writeln('Versión agente: ${pi.version}')
      ..writeln('Monitores: ${pi.displays.length}');
    if (d['cpu_cores'] != null) {
      b.writeln('CPU (núcleos lógicos): ${d['cpu_cores']}');
    }
    if (d['mem_total_mb'] != null) {
      final totalMb = (d['mem_total_mb'] as num).toInt();
      final availMb = (d['mem_avail_mb'] as num? ?? 0).toInt();
      b.writeln(
          'RAM: ${(totalMb / 1024).toStringAsFixed(1)} GB total (${(availMb / 1024).toStringAsFixed(1)} GB disponible)');
    }
    if (d['disk_total_gb'] != null) {
      b.writeln(
          'Disco (${d['disk_mount'] ?? '/'}): ${d['disk_free_gb']} GB libres de ${d['disk_total_gb']} GB');
    }
    if (d['uptime_secs'] != null) {
      b.writeln(
          'Tiempo encendido: ${_formatUptime((d['uptime_secs'] as num).toInt())}');
    }
    if (d['local_ips'] is List && (d['local_ips'] as List).isNotEmpty) {
      b.writeln('IPs locales: ${(d['local_ips'] as List).join(', ')}');
    }
    return b.toString().trim();
  }

  String _buildTicketMarkdown() {
    _saveDraft();
    final elapsed = DateTime.now().difference(_draft.startedAt);
    final pi = widget.ffi.ffiModel.pi;
    return [
      '# Resumen de Soporte — RDesk (${RDeskBrand.companyName})',
      '- **Ticket:** ${_draft.ticketNumber.isEmpty ? 'Sin número' : _draft.ticketNumber}',
      '- **Cliente:** ${_draft.clientName.isEmpty ? 'No indicado' : _draft.clientName}',
      '- **Equipo remoto:** ${pi.hostname} (ID: `${widget.peerId}`, Usuario: `${pi.username}`)',
      '- **Inicio sesión:** ${_draft.startedAt.toIso8601String()}',
      '- **Duración estimada:** ${_formatDuration(elapsed)}',
      '',
      '## Problema reportado',
      _draft.problem.isEmpty ? '_Sin detalles_' : _draft.problem,
      '',
      '## Acciones realizadas / Solución',
      _draft.resolution.isEmpty ? '_Sin detalles_' : _draft.resolution,
      '',
      '## Diagnóstico técnico',
      '```',
      _buildDiagnosticsText(),
      '```',
    ].join('\n');
  }

  String _buildTicketJson() {
    _saveDraft();
    final elapsed = DateTime.now().difference(_draft.startedAt);
    final pi = widget.ffi.ffiModel.pi;
    final payload = {
      'brand': '${RDeskBrand.appName} (${RDeskBrand.companyName})',
      'ticket_number': _draft.ticketNumber,
      'client_name': _draft.clientName,
      'peer_id': widget.peerId,
      'hostname': pi.hostname,
      'username': pi.username,
      'platform': pi.platform,
      'agent_version': pi.version,
      'started_at': _draft.startedAt.toIso8601String(),
      'duration_seconds': elapsed.inSeconds,
      'problem': _draft.problem,
      'resolution': _draft.resolution,
      'diagnostics': _diag,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> _saveToHistory() async {
    _saveDraft();
    final now = DateTime.now();
    final elapsed = now.difference(_draft.startedAt);
    final pi = widget.ffi.ffiModel.pi;
    final d = _diag;
    final record = RDeskSessionRecord(
      id: _draft.recordId,
      startedAt: _draft.startedAt.toIso8601String(),
      savedAt: now.toIso8601String(),
      durationSeconds: elapsed.inSeconds,
      peerId: widget.peerId,
      hostname: pi.hostname,
      username: pi.username,
      platform: (d['os_detail'] ?? pi.platform).toString(),
      ticketNumber: _draft.ticketNumber,
      clientName: _draft.clientName,
      problem: _draft.problem,
      resolution: _draft.resolution,
    );
    await RDeskHistoryStore.upsert(record);
    showToast('Atención guardada en el historial de MiApp.cl');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: SizedBox(
        width: 580,
        height: 540,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
              decoration: const BoxDecoration(
                color: RDeskBrand.bgDark,
                borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.monitor_heart_outlined,
                          color: RDeskBrand.accent, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Panel de Soporte Técnico · RDesk',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${widget.ffi.ffiModel.pi.hostname} · ID ${widget.peerId}',
                              style: const TextStyle(
                                color: RDeskBrand.mutedText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => showRDeskHistoryDialog(context),
                        icon: const Icon(Icons.history_rounded,
                            color: RDeskBrand.accent),
                        tooltip: 'Ver historial de atenciones (CSV)',
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, color: Colors.white70),
                        tooltip: 'Cerrar',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TabBar(
                    controller: _tabController,
                    indicatorColor: RDeskBrand.accent,
                    labelColor: RDeskBrand.accent,
                    unselectedLabelColor: Colors.white70,
                    tabs: const [
                      Tab(
                        icon: Icon(Icons.speed_rounded, size: 17),
                        text: 'Diagnóstico del equipo',
                      ),
                      Tab(
                        icon: Icon(Icons.assignment_outlined, size: 17),
                        text: 'Notas de ticket',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildDiagnosticsTab(isDark),
                  _buildTicketNotesTab(isDark),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosticsTab(bool isDark) {
    final pi = widget.ffi.ffiModel.pi;
    final d = _diag;
    final totalMb = (d['mem_total_mb'] as num?)?.toDouble();
    final availMb = (d['mem_avail_mb'] as num?)?.toDouble();
    final usedMb = (totalMb != null && availMb != null && availMb > 0)
        ? (totalMb - availMb).clamp(0.0, totalMb)
        : null;
    final diskTotal = (d['disk_total_gb'] as num?)?.toDouble();
    final diskFree = (d['disk_free_gb'] as num?)?.toDouble();
    final diskUsed = (diskTotal != null && diskFree != null && diskTotal > 0)
        ? (diskTotal - diskFree).clamp(0.0, diskTotal)
        : null;
    final ips = d['local_ips'] is List
        ? (d['local_ips'] as List).map((e) => e.toString()).join(', ')
        : 'No disponible';

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _InfoTile('Sistema Operativo',
                    '${d['os_detail'] ?? pi.platform} (${d['arch'] ?? '-'})'),
                _InfoTile('Equipo / Usuario', '${pi.hostname} · ${pi.username}'),
                _InfoTile('Versión agente', pi.version),
                _InfoTile('Monitores detectados', '${pi.displays.length}'),
                _InfoTile('Núcleos CPU',
                    d['cpu_cores']?.toString() ?? 'Solo equipos con RDesk'),
                _InfoTile(
                  'Tiempo encendido (Uptime)',
                  d['uptime_secs'] != null
                      ? _formatUptime((d['uptime_secs'] as num).toInt())
                      : 'No disponible',
                ),
                _InfoTile('IPs locales', ips),
                if (totalMb != null && totalMb > 0) ...[
                  const SizedBox(height: 12),
                  _UsageBar(
                    label: 'Memoria RAM',
                    detail: usedMb != null
                        ? '${(usedMb / 1024).toStringAsFixed(1)} GB usados / ${(totalMb / 1024).toStringAsFixed(1)} GB total'
                        : '${(totalMb / 1024).toStringAsFixed(1)} GB total',
                    ratio: usedMb != null ? (usedMb / totalMb) : 0.0,
                    isDark: isDark,
                  ),
                ],
                if (diskTotal != null && diskTotal > 0 && diskUsed != null) ...[
                  const SizedBox(height: 12),
                  _UsageBar(
                    label: 'Disco principal (${d['disk_mount'] ?? '/'})',
                    detail:
                        '${diskFree!.toStringAsFixed(0)} GB libres de ${diskTotal.toStringAsFixed(0)} GB',
                    ratio: diskUsed / diskTotal,
                    isDark: isDark,
                  ),
                ],
                if (d.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Nota: El equipo remoto está usando un cliente estándar sin telemetría extendida RDesk. Se muestran los datos base de la sesión.',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? RDeskBrand.mutedText : Colors.black54,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ElevatedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                      ClipboardData(text: _buildDiagnosticsText()));
                  showToast('Diagnóstico copiado al portapapeles');
                },
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copiar diagnóstico'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: RDeskBrand.accent,
                  foregroundColor: RDeskBrand.bgDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTicketNotesTab(bool isDark) {
    final elapsed = DateTime.now().difference(_draft.startedAt);
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.timer_outlined,
                        size: 16,
                        color:
                            isDark ? RDeskBrand.accent : RDeskBrand.accentDark),
                    const SizedBox(width: 6),
                    Text(
                      'Duración de sesión: ${_formatDuration(elapsed)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ticketCtrl,
                        onChanged: (_) => _saveDraft(),
                        decoration: const InputDecoration(
                          labelText: 'N° de Ticket',
                          hintText: 'Ej: MIAPP-1042',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _clientCtrl,
                        onChanged: (_) => _saveDraft(),
                        decoration: const InputDecoration(
                          labelText: 'Cliente / Empresa',
                          hintText: 'Ej: Juan Pérez',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _problemCtrl,
                  onChanged: (_) => _saveDraft(),
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Problema reportado',
                    hintText: 'Describe brevemente el incidente...',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _resolutionCtrl,
                  onChanged: (_) => _saveDraft(),
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Acciones realizadas / Solución',
                    hintText: 'Pasos aplicados, cambios y estado final...',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _saveToHistory,
                icon: const Icon(Icons.save_alt_rounded, size: 16),
                label: const Text('Guardar en historial'),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                      ClipboardData(text: _buildTicketJson()));
                  showToast('Ticket exportado en JSON al portapapeles');
                },
                icon: const Icon(Icons.data_object_rounded, size: 16),
                label: const Text('JSON'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                      ClipboardData(text: _buildTicketMarkdown()));
                  showToast('Resumen de ticket copiado (Markdown)');
                },
                icon: const Icon(Icons.description_outlined, size: 16),
                label: const Text('Copiar resumen'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: RDeskBrand.accent,
                  foregroundColor: RDeskBrand.bgDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;

  const _InfoTile(this.label, this.value);

  Future<void> _saveToHistory() async {
    _saveDraft();
    final now = DateTime.now();
    final elapsed = now.difference(_draft.startedAt);
    final pi = widget.ffi.ffiModel.pi;
    final d = _diag;
    final record = RDeskSessionRecord(
      id: _draft.recordId,
      startedAt: _draft.startedAt.toIso8601String(),
      savedAt: now.toIso8601String(),
      durationSeconds: elapsed.inSeconds,
      peerId: widget.peerId,
      hostname: pi.hostname,
      username: pi.username,
      platform: (d['os_detail'] ?? pi.platform).toString(),
      ticketNumber: _draft.ticketNumber,
      clientName: _draft.clientName,
      problem: _draft.problem,
      resolution: _draft.resolution,
    );
    await RDeskHistoryStore.upsert(record);
    showToast('Atención guardada en el historial de MiApp.cl');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 175,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.color
                    ?.withOpacity(0.8),
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value.isEmpty ? '-' : value,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _UsageBar extends StatelessWidget {
  final String label;
  final String detail;
  final double ratio;
  final bool isDark;

  const _UsageBar({
    required this.label,
    required this.detail,
    required this.ratio,
    required this.isDark,
  });

  Future<void> _saveToHistory() async {
    _saveDraft();
    final now = DateTime.now();
    final elapsed = now.difference(_draft.startedAt);
    final pi = widget.ffi.ffiModel.pi;
    final d = _diag;
    final record = RDeskSessionRecord(
      id: _draft.recordId,
      startedAt: _draft.startedAt.toIso8601String(),
      savedAt: now.toIso8601String(),
      durationSeconds: elapsed.inSeconds,
      peerId: widget.peerId,
      hostname: pi.hostname,
      username: pi.username,
      platform: (d['os_detail'] ?? pi.platform).toString(),
      ticketNumber: _draft.ticketNumber,
      clientName: _draft.clientName,
      problem: _draft.problem,
      resolution: _draft.resolution,
    );
    await RDeskHistoryStore.upsert(record);
    showToast('Atención guardada en el historial de MiApp.cl');
  }

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.clamp(0.0, 1.0);
    final barColor = clamped > 0.85
        ? Colors.redAccent
        : (clamped > 0.65 ? Colors.amber : RDeskBrand.accent);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600)),
            Text(detail, style: const TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: 8,
            backgroundColor:
                isDark ? Colors.white.withOpacity(0.1) : Colors.black12,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}
