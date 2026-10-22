import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../sync/remote_store.dart';
import '../sync/sync_service.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Estado de sincronización y cuenta en Perfil.
class SyncSection extends StatelessWidget {
  const SyncSection({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final sync = controller.sync;
    final state = controller.syncState ?? const SyncState(phase: SyncPhase.localOnly);

    final (icon, color, title, subtitle) = switch (state.phase) {
      SyncPhase.localOnly => (
        Icons.phone_android_rounded,
        AppColors.cyan,
        'Solo en este dispositivo',
        'Firebase no está configurado. Tus datos se guardan localmente.',
      ),
      SyncPhase.signedOut => (
        Icons.cloud_off_rounded,
        AppColors.moodNeutral,
        'Respaldo desactivado',
        'Tus datos siguen en este dispositivo.',
      ),
      SyncPhase.syncing => (
        Icons.cloud_sync_rounded,
        AppColors.blue,
        'Sincronizando…',
        state.isAnonymous ? 'Respaldo anónimo' : (state.email ?? 'Cuenta vinculada'),
      ),
      SyncPhase.synced => (
        Icons.cloud_done_rounded,
        AppColors.leaf,
        state.isAnonymous ? 'Respaldo anónimo activo' : 'Sincronizado',
        state.isAnonymous
            ? 'Vincula un correo para usar tus datos en otro dispositivo.'
            : (state.email ?? 'Cuenta vinculada'),
      ),
      SyncPhase.offline || SyncPhase.error => (
        Icons.cloud_queue_rounded,
        AppColors.amber,
        'Pendiente de sincronizar',
        state.message ?? 'Se reintentará automáticamente.',
      ),
    };

    return MoodyCard(
      key: const ValueKey('sync-section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBubble(icon: icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppText.caption.copyWith(color: moody.textSecondary)),
                    if (state.pending > 0)
                      Text(
                        '${state.pending} cambio${state.pending == 1 ? '' : 's'} en cola',
                        style: AppText.caption.copyWith(color: AppColors.amber),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (sync != null && sync.isConfigured) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (state.phase == SyncPhase.signedOut)
                  FilledButton(onPressed: sync.resume, child: const Text('Activar respaldo'))
                else ...[
                  OutlinedButton.icon(
                    onPressed: state.phase == SyncPhase.syncing ? null : sync.syncNow,
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Sincronizar ahora'),
                  ),
                  if (state.isAnonymous) ...[
                    FilledButton(
                      onPressed: () => _account(context, sync, link: true),
                      child: const Text('Vincular correo'),
                    ),
                    TextButton(
                      onPressed: () => _account(context, sync, link: false),
                      child: const Text('Entrar a mi cuenta'),
                    ),
                  ] else
                    TextButton(
                      onPressed: () => _confirmSignOut(context, sync),
                      child: const Text('Cerrar sesión'),
                    ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> _account(BuildContext context, SyncService sync, {required bool link}) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _CredentialsDialog(link: link),
    );
    if (result == null) return;
    try {
      if (link) {
        await sync.linkEmail(result.$1, result.$2);
      } else {
        await sync.signInWithEmail(result.$1, result.$2);
      }
      messenger.showSnackBar(SnackBar(
        content: Text(link ? 'Cuenta vinculada. Tus datos se conservan.' : 'Sesión iniciada y datos unidos.'),
      ));
    } on IdentityException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('No se pudo completar la operación.')));
    }
  }

  static Future<void> _confirmSignOut(BuildContext context, SyncService sync) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Tus datos se quedan en este dispositivo y en tu cuenta. La sincronización se detiene hasta que vuelvas a activarla.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (confirmed == true) await sync.signOut();
  }
}

class _CredentialsDialog extends StatefulWidget {
  const _CredentialsDialog({required this.link});

  final bool link;

  @override
  State<_CredentialsDialog> createState() => _CredentialsDialogState();
}

class _CredentialsDialogState extends State<_CredentialsDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _valid => _email.text.contains('@') && _password.text.length >= 6;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.link ? 'Vincular correo' : 'Entrar a mi cuenta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.link
                ? 'Tu respaldo anónimo se convierte en una cuenta con el mismo contenido.'
                : 'Los datos de este dispositivo se unirán a los de tu cuenta.',
            style: AppText.caption.copyWith(color: context.moody.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Correo'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Contraseña (mín. 6)'),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _valid ? () => Navigator.pop(context, (_email.text, _password.text)) : null,
          child: Text(widget.link ? 'Vincular' : 'Entrar'),
        ),
      ],
    );
  }
}
