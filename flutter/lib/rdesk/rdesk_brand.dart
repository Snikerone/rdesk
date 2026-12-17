import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' hide Dialog;
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Identidad, paleta y datos de soporte técnico de RDesk (MiApp.cl).
class RDeskBrand {
  RDeskBrand._();

  static const String appName = 'RDesk';
  static const String companyName = 'MiApp.cl';
  static const String tagline = 'Soporte y Control Remoto · MiApp.cl';
  static const String websiteUrl = 'https://www.miapp.cl/';
  static const String websiteDisplay = 'www.miapp.cl';
  static const String supportPageUrl = 'https://www.miapp.cl/soporte';
  static const String privacyUrl = 'https://www.miapp.cl/privacidad.html';
  static const String supportEmail = 'contacto@miapp.cl';
  static const String supportPhoneDisplay = '+56 9 3421 4650';
  static const String supportPhoneDigits = '56934214650';

  /// PIN por defecto para desbloquear Modo Técnico (personalizable vía
  /// `--dart-define=RDESK_TECH_PIN=...` o desde la propia app en Modo Técnico).
  static const String defaultTechPin = String.fromEnvironment(
    'RDESK_TECH_PIN',
    defaultValue: '2026',
  );

  // Paleta oficial de MiApp.cl
  static const Color bgDark = Color(0xFF16191D);
  static const Color surfaceDark = Color(0xFF1E2329);
  static const Color accent = Color(0xFF00D094);
  static const Color accentDark = Color(0xFF00A876);
  static const Color accent50 = Color(0x7700D094);
  static const Color accent80 = Color(0xAA00D094);
  static const Color mutedText = Color(0xFFA1A1AA);

  static String buildWhatsAppSupportUrl({
    required String deviceId,
    String? deviceName,
  }) {
    final cleanId = deviceId.trim();
    final namePart = (deviceName != null && deviceName.trim().isNotEmpty)
        ? ' (${deviceName.trim()})'
        : '';
    final msg = cleanId.isNotEmpty
        ? 'Hola MiApp.cl, necesito soporte remoto en RDesk. Mi ID es: $cleanId$namePart'
        : 'Hola MiApp.cl, necesito soporte remoto con RDesk.';
    return 'https://wa.me/$supportPhoneDigits?text=${Uri.encodeComponent(msg)}';
  }

  static Future<void> openWhatsAppSupport({
    required String deviceId,
    String? deviceName,
  }) async {
    final url = buildWhatsAppSupportUrl(
      deviceId: deviceId,
      deviceName: deviceName,
    );
    await launchUrlString(url);
  }

  static Future<void> openWebsite() async {
    await launchUrlString(websiteUrl);
  }

  static Future<void> openPrivacy() async {
    await launchUrlString(privacyUrl);
  }

  static Future<void> openSupportEmail() async {
    await launchUrlString(
        'mailto:$supportEmail?subject=${Uri.encodeComponent('Soporte Remoto RDesk')}');
  }

  static Future<void> copySupportDetails({
    required String deviceId,
    String? password,
    bool includePassword = false,
  }) async {
    final buffer = StringBuffer()
      ..writeln('Soporte Remoto RDesk ($companyName)')
      ..writeln('ID de equipo: ${deviceId.trim()}');
    if (includePassword && password != null && password.trim().isNotEmpty) {
      buffer.writeln('Clave temporal: ${password.trim()}');
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    showToast('Datos de soporte copiados');
  }
}

/// Controlador de modo de interfaz de RDesk:
/// - Modo Soporte Rápido (Cliente): interfaz limpia en 1 clic, oculta controles técnicos avanzados.
/// - Modo Técnico (protegido por PIN): acceso completo a conexiones salientes, historial y diagnóstico.
class RDeskModeController extends GetxController {
  static const String kLocalOptionKey = 'rdesk-simplified-client-mode';
  static const String kTechPinOptionKey = 'rdesk-tech-pin';

  /// Por defecto inicia en Modo Soporte Rápido (simplificado).
  final RxBool simplifiedClientMode = true.obs;

  @override
  void onInit() {
    super.onInit();
    _loadSavedMode();
  }

  void _loadSavedMode() {
    try {
      final stored = bind.getLocalFlutterOption(k: kLocalOptionKey);
      if (stored == 'N') {
        simplifiedClientMode.value = false;
      } else if (stored == 'Y') {
        simplifiedClientMode.value = true;
      }
    } catch (_) {
      // Mantiene el valor por defecto si aún no está inicializado el almacenamiento local.
    }
  }

  String get techPin {
    try {
      final saved = bind.getLocalFlutterOption(k: kTechPinOptionKey).trim();
      if (saved.isNotEmpty) return saved;
    } catch (_) {}
    return RDeskBrand.defaultTechPin;
  }

  Future<void> updateTechPin(String newPin) async {
    final clean = newPin.trim();
    if (clean.length < 4) return;
    try {
      await bind.setLocalFlutterOption(k: kTechPinOptionKey, v: clean);
      showToast('PIN de Modo Técnico actualizado');
    } catch (_) {}
  }

  Future<void> setSimplifiedMode(bool simplified) async {
    simplifiedClientMode.value = simplified;
    try {
      await bind.setLocalFlutterOption(
        k: kLocalOptionKey,
        v: simplified ? 'Y' : 'N',
      );
    } catch (_) {}
  }

  /// Cambia entre Modo Cliente y Modo Técnico.
  /// Para pasar a Modo Técnico solicita PIN; para volver a Modo Cliente es inmediato.
  Future<bool> toggleModeWithPin(BuildContext context) async {
    if (!simplifiedClientMode.value) {
      await setSimplifiedMode(true);
      showToast('Modo Cliente activado');
      return true;
    }
    return requestTechModeWithPin(context);
  }

  Future<bool> requestTechModeWithPin(BuildContext context) async {
    if (!simplifiedClientMode.value) return true;
    final pinCtrl = TextEditingController();
    String? errorText;

    final unlocked = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          void submit() {
            if (pinCtrl.text.trim() == techPin) {
              Navigator.of(ctx).pop(true);
            } else {
              setState(() {
                errorText = 'PIN incorrecto. Inténtalo nuevamente.';
              });
            }
          }

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            title: const Row(
              children: [
                Icon(Icons.lock_outline_rounded, color: RDeskBrand.accentDark),
                SizedBox(width: 8),
                Text('Desbloquear Modo Técnico',
                    style: TextStyle(fontSize: 16)),
              ],
            ),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ingresa el PIN del equipo técnico de MiApp.cl para acceder a conexiones salientes y herramientas avanzadas.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pinCtrl,
                    obscureText: true,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => submit(),
                    decoration: InputDecoration(
                      labelText: 'PIN Técnico',
                      hintText: 'Ingresa el PIN',
                      errorText: errorText,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: RDeskBrand.accent,
                  foregroundColor: RDeskBrand.bgDark,
                ),
                child: const Text('Desbloquear'),
              ),
            ],
          );
        },
      ),
    );
    pinCtrl.dispose();

    if (unlocked == true) {
      await setSimplifiedMode(false);
      showToast('Modo Técnico activado');
      return true;
    }
    return false;
  }

  Future<void> showChangePinDialog(BuildContext context) async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> save() async {
            if (currentCtrl.text.trim() != techPin) {
              setState(() => errorText = 'El PIN actual no coincide.');
              return;
            }
            final next = newCtrl.text.trim();
            if (next.length < 4) {
              setState(
                  () => errorText = 'El nuevo PIN debe tener al menos 4 dígitos.');
              return;
            }
            if (next != confirmCtrl.text.trim()) {
              setState(() => errorText = 'La confirmación del PIN no coincide.');
              return;
            }
            await updateTechPin(next);
            if (ctx.mounted) Navigator.of(ctx).pop();
          }

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            title: const Text('Cambiar PIN de Modo Técnico',
                style: TextStyle(fontSize: 16)),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: currentCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'PIN actual',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: newCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Nuevo PIN (mín. 4 caracteres)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => save(),
                    decoration: InputDecoration(
                      labelText: 'Confirmar nuevo PIN',
                      errorText: errorText,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: RDeskBrand.accent,
                  foregroundColor: RDeskBrand.bgDark,
                ),
                child: const Text('Guardar PIN'),
              ),
            ],
          );
        },
      ),
    );

    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  static RDeskModeController ensure() {
    if (Get.isRegistered<RDeskModeController>()) {
      return Get.find<RDeskModeController>();
    }
    return Get.put(RDeskModeController(), permanent: true);
  }
}
