import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_error.dart';
import '../core/error_messages.dart';
import '../l10n/app_localizations.dart';

/// Yükleniyor / hata (+ tekrar dene) / veri durumlarını tek yerde ele alır.
/// Yüklenirken boş ekran yerine içeriğin iskeleti gösterilir.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.skeleton = const SkeletonList(),
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;

  /// Yüklenirken gösterilen yer tutucu (liste, kart ızgarası, tablo…).
  final Widget skeleton;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (value) {
      // T null olabilir (ör. aktif dönem yok) → `value?` deseni kullanılmaz.
      AsyncValue(hasValue: true, :final value) => data(value as T),
      AsyncError(:final error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error is ApiException ? l10n.apiError(error) : l10n.errorUnknown,
                textAlign: TextAlign.center,
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 12),
                OutlinedButton(onPressed: onRetry, child: Text(l10n.retry)),
              ],
            ],
          ),
        ),
      ),
      _ => skeleton,
    };
  }
}

/// Boş durum: ne olduğunu ve (varsa) ne yapılabileceğini söyler.
/// `action` genelde `EmptyState.button` ile verilen asıl iştir ("Ders ekle").
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message, this.hint, this.action});

  final IconData icon;
  final String message;

  /// Mesajın altında daha soluk açıklama (neden boş, nasıl dolar).
  final String? hint;
  final Widget? action;

  static Widget button({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) => FilledButton.tonalIcon(onPressed: onPressed, icon: Icon(icon), label: Text(label));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 40, color: theme.colorScheme.primary),
              ),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              if (hint != null) ...[
                const SizedBox(height: 6),
                Text(
                  hint!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 20), action!],
            ],
          ),
        ),
      ),
    );
  }
}

// --- Yükleme iskeleti ------------------------------------------------------------------

/// Hafifçe nabız gibi atan gri kutular: içerik gelmeden yerleşimi gösterir.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});

  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.45, end: 1.0).animate(_controller),
    child: Semantics(label: AppLocalizations.of(context).loading, child: widget.child),
  );
}

/// İskeletteki tek bir gri kutu.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 6});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Liste iskeleti: avatar + iki satır metin.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.items = 6, this.padding = const EdgeInsets.all(16)});

  final int items;
  final EdgeInsetsGeometry padding;

  // Kaydırılan bir sayfanın içinde de (sınırsız yükseklik) çalışsın diye liste değil.
  @override
  Widget build(BuildContext context) => Skeleton(
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      child: Column(
        children: [
          for (var i = 0; i < items; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const SkeletonBox(width: 40, height: 40, radius: 20),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(
                          widthFactor: i.isEven ? 0.55 : 0.4,
                          child: const SkeletonBox(height: 14),
                        ),
                        const SizedBox(height: 8),
                        FractionallySizedBox(
                          widthFactor: i.isEven ? 0.8 : 0.7,
                          child: const SkeletonBox(height: 10),
                        ),
                      ],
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

/// Kart iskeleti (ders kartları, pano kutuları).
class SkeletonCards extends StatelessWidget {
  const SkeletonCards({super.key, this.items = 3, this.height = 96});

  final int items;
  final double height;

  @override
  Widget build(BuildContext context) => Skeleton(
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          for (var i = 0; i < items; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            SkeletonBox(height: height, radius: 12),
          ],
        ],
      ),
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? body,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error)
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Yeni mesaj, ekrandakinin yerine geçer (art arda işlemlerde kuyrukta beklemez).
void showSnack(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));
