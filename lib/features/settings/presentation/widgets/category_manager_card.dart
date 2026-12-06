import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/desktop/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../expenses/presentation/providers.dart';
import '../settings_screen.dart' show SettingsCardTitle;
import 'category_editor_form.dart';

/// Lists categories and lets the user create, edit, or delete them.
///
/// All persistence goes through [categoryControllerProvider]; the widget only
/// collects input and renders the resulting list.
class CategoryManagerCard extends ConsumerWidget {
  const CategoryManagerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final categories = ref.watch(expenseCategoriesProvider);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SettingsCardTitle(
                  icon: Icons.category_outlined,
                  title: 'Categories',
                  background: theme.colorScheme.secondaryContainer,
                  foreground: theme.colorScheme.onSecondaryContainer,
                ),
              ),
              AppButton(
                label: 'Add',
                icon: Icons.add,
                variant: AppButtonVariant.tertiary,
                onPressed: () => _openEditor(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Budgets and expenses are grouped by these categories.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          categories.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: AppLoadingIndicator(),
            ),
            error: (error, __) => AppEmptyState(
              title: 'Could not load categories',
              message: error.toString(),
              icon: Icons.error_outline,
            ),
            data: (items) {
              if (items.isEmpty) {
                return AppEmptyState(
                  title: 'No categories yet',
                  message: 'Add a category to organize your spending.',
                  icon: Icons.category_outlined,
                  action: AppButton(
                    label: 'Add category',
                    icon: Icons.add,
                    onPressed: () => _openEditor(context, ref),
                  ),
                );
              }

              return Column(
                children: [
                  for (final category in items)
                    _CategoryTile(
                      category: category,
                      onTap: () => _openEditor(context, ref, initial: category),
                      onDelete: () => _delete(context, ref, category),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    Category? initial,
  }) {
    final controller = ref.read(categoryControllerProvider);

    // Desktop opens a centered, width-constrained dialog; mobile keeps the
    // scroll-controlled bottom sheet. Validation and persistence stay in the
    // shared form and controller.
    return showAdaptiveFormModal<void>(
      context: context,
      builder: (modalContext) => CategoryEditorForm(
        initial: initial,
        onCancel: () => Navigator.of(modalContext).pop(),
        onSubmit: (result) async {
          if (initial == null) {
            await controller.create(
              name: result.name,
              icon: result.icon,
              colorValue: result.colorValue,
            );
          } else {
            await controller.update(
              initial,
              name: result.name,
              icon: result.icon,
              colorValue: result.colorValue,
            );
          }
          if (modalContext.mounted) {
            Navigator.of(modalContext).pop();
          }
        },
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Category category,
  ) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete category?',
      message:
          'Delete "${category.name}"? Budgets and expenses using it will show '
          'as uncategorized.',
      confirmLabel: 'Delete',
    );
    if (confirmed ?? false) {
      await ref.read(categoryControllerProvider).delete(category.id);
    }
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.onTap,
    required this.onDelete,
  });

  final Category category;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = CategoryIcons.colorFor(category.colorValue);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: CircleAvatar(
        backgroundColor: color,
        child: Icon(
          CategoryIcons.iconFor(category.icon),
          size: 20,
          color: CategoryIcons.onColor(color),
        ),
      ),
      title: Text(category.name),
      trailing: IconButton(
        tooltip: 'Delete ${category.name}',
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
      onTap: onTap,
    );
  }
}
