import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/pages/connection_page.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:flutter_hbb/rdesk/rdesk_brand.dart';
import 'package:flutter_hbb/rdesk/session_history.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

/// Tarjeta compacta de Soporte Rápido MiApp para el panel lateral (desktop) y móvil.
class RDeskQuickSupportCard extends StatelessWidget {
  final bool showModeToggle;

  const RDeskQuickSupportCard({
    Key? key,
    this.showModeToggle = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final modeCtrl = RDeskModeController.ensure();
    final borderColor = RDeskBrand.accent.withOpacity(isDark ? 0.35 : 0.45);
    final cardBg = isDark
        ? RDeskBrand.surfaceDark
        : RDeskBrand.accent.withOpacity(0.06);

    return ChangeNotifierProvider.value(
      value: gFFI.serverModel,
      child: Consumer<ServerModel>(
        builder: (context, model, _) {
          final deviceId = model.serverId.text.trim();
          final password = model.serverPasswd.text.trim();
          final usesPassword = model.approveMode != 'click' &&
              model.verificationMethod != kUsePermanentPassword &&
              password.isNotEmpty;
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.support_agent_rounded,
                      size: 16,
                      color: isDark ? RDeskBrand.accent : RDeskBrand.accentDark,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Soporte MiApp.cl',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : RDeskBrand.bgDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () =>
                      RDeskBrand.openWhatsAppSupport(deviceId: deviceId),
                  icon: const Icon(Icons.chat_rounded, size: 15),
                  label: const Text(
                    'Enviar ID por WhatsApp',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RDeskBrand.accent,
                    foregroundColor: RDeskBrand.bgDark,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    minimumSize: const Size(0, 32),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () => RDeskBrand.copySupportDetails(
                    deviceId: deviceId,
                    password: password,
                    includePassword: false,
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 14),
                  label: const Text(
                    'Copiar ID rápido',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark ? Colors.white : RDeskBrand.bgDark,
                    side: BorderSide(color: borderColor),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 7),
                    minimumSize: const Size(0, 30),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                ),
                if (showModeToggle) ...[
                  const SizedBox(height: 8),
                  Obx(() {
                    final simplified = modeCtrl.simplifiedClientMode.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          onTap: () => modeCtrl.toggleModeWithPin(context),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 4, horizontal: 2),
                            child: Row(
                              children: [
                                Icon(
                                  simplified
                                      ? Icons.lock_open_outlined
                                      : Icons.volunteer_activism_outlined,
                                  size: 14,
                                  color: isDark
                                      ? RDeskBrand.mutedText
                                      : Colors.black54,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    simplified
                                        ? 'Modo Técnico (PIN)'
                                        : 'Volver a Modo Cliente',
                                    style: TextStyle(
                                      fontSize: 11,
                                      decoration: TextDecoration.underline,
                                      color: isDark
                                          ? RDeskBrand.mutedText
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!simplified) ...[
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => showRDeskHistoryDialog(context),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 4, horizontal: 2),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.history_rounded,
                                    size: 14,
                                    color: isDark
                                        ? RDeskBrand.accent
                                        : RDeskBrand.accentDark,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Historial de atenciones (CSV)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? Colors.white
                                            : RDeskBrand.bgDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => modeCtrl.showChangePinDialog(context),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 3, horizontal: 2),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.pin_outlined,
                                    size: 14,
                                    color: isDark
                                        ? RDeskBrand.mutedText
                                        : Colors.black54,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Cambiar PIN técnico',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isDark
                                            ? RDeskBrand.mutedText
                                            : Colors.black54,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  }),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Vista principal simplificada para clientes finales ("Recibir Soporte en 1 clic").
/// Oculta controles técnicos avanzados (conexiones salientes, terminal, túnel TCP, cámara)
/// manteniendo un acceso en 1 clic al Modo Técnico para el personal de MiApp.cl.
class RDeskClientWelcomePane extends StatelessWidget {
  const RDeskClientWelcomePane({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final modeCtrl = RDeskModeController.ensure();
    final surface = isDark ? RDeskBrand.surfaceDark : Colors.white;
    final primaryText = isDark ? Colors.white : RDeskBrand.bgDark;
    final secondaryText = isDark ? RDeskBrand.mutedText : Colors.black54;

    return ChangeNotifierProvider.value(
      value: gFFI.serverModel,
      child: Consumer<ServerModel>(
        builder: (context, model, _) {
          final deviceId = model.serverId.text.trim();
          final password = model.serverPasswd.text.trim();
          final usesPassword = model.approveMode != 'click' &&
              model.verificationMethod != kUsePermanentPassword &&
              password.isNotEmpty;

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: RDeskBrand.bgDark,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: RDeskBrand.accent.withOpacity(0.4),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color:
                                            RDeskBrand.accent.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: const Text(
                                        'MODO SOPORTE RÁPIDO',
                                        style: TextStyle(
                                          color: RDeskBrand.accent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Image.asset(
                                      'assets/icon.png',
                                      width: 28,
                                      height: 28,
                                      errorBuilder: (_, __, ___) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Recibe asistencia remota segura de MiApp.cl',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Comparte tu ID con nuestro equipo técnico. Ninguna conexión inicia sin tu autorización.',
                                  style: TextStyle(
                                    color: RDeskBrand.mutedText,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: () =>
                                          RDeskBrand.openWhatsAppSupport(
                                        deviceId: deviceId,
                                      ),
                                      icon: const Icon(Icons.chat_rounded,
                                          size: 18),
                                      label: const Text(
                                        'Enviar mi ID por WhatsApp',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: RDeskBrand.accent,
                                        foregroundColor: RDeskBrand.bgDark,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          RDeskBrand.copySupportDetails(
                                        deviceId: deviceId,
                                        password: password,
                                        includePassword: usesPassword,
                                      ),
                                      icon: const Icon(Icons.copy_all_rounded,
                                          size: 18),
                                      label: Text(usesPassword
                                          ? 'Copiar ID y clave'
                                          : 'Copiar mi ID'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: BorderSide(
                                          color: Colors.white.withOpacity(0.28),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withOpacity(0.08)
                                    : Colors.black.withOpacity(0.08),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '¿Cómo funciona?',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _StepRow(
                                  number: '1',
                                  title: 'Envía tu ID a MiApp.cl',
                                  subtitle:
                                      'Usa el botón de WhatsApp o dicta el ID que aparece a la izquierda.',
                                  primaryText: primaryText,
                                  secondaryText: secondaryText,
                                ),
                                const SizedBox(height: 10),
                                _StepRow(
                                  number: '2',
                                  title: 'Autoriza el acceso',
                                  subtitle:
                                      'Cuando el técnico se conecte, presiona Aceptar en la ventana de confirmación.',
                                  primaryText: primaryText,
                                  secondaryText: secondaryText,
                                ),
                                const SizedBox(height: 10),
                                _StepRow(
                                  number: '3',
                                  title: 'Control total en todo momento',
                                  subtitle:
                                      'Puedes ver todo lo que hace el técnico y cerrar la sesión cuando quieras.',
                                  primaryText: primaryText,
                                  secondaryText: secondaryText,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              Wrap(
                                spacing: 14,
                                runSpacing: 6,
                                children: [
                                  _ContactChip(
                                    icon: Icons.language_rounded,
                                    label: RDeskBrand.websiteDisplay,
                                    onTap: RDeskBrand.openWebsite,
                                  ),
                                  _ContactChip(
                                    icon: Icons.phone_rounded,
                                    label: RDeskBrand.supportPhoneDisplay,
                                    onTap: () => RDeskBrand.openWhatsAppSupport(
                                      deviceId: deviceId,
                                    ),
                                  ),
                                  _ContactChip(
                                    icon: Icons.email_outlined,
                                    label: RDeskBrand.supportEmail,
                                    onTap: RDeskBrand.openSupportEmail,
                                  ),
                                ],
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    modeCtrl.requestTechModeWithPin(context),
                                icon: const Icon(Icons.lock_open_outlined,
                                    size: 16),
                                label: const Text('Modo Técnico (PIN)'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              const OnlineStatusWidget(),
            ],
          );
        },
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final String number;
  final String title;
  final String subtitle;
  final Color primaryText;
  final Color secondaryText;

  const _StepRow({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.primaryText,
    required this.secondaryText,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: RDeskBrand.accent.withOpacity(0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: RDeskBrand.accentDark,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: secondaryText),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContactChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ContactChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: RDeskBrand.accentDark),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                decoration: TextDecoration.underline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
