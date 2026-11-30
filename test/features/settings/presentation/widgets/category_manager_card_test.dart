import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/data/category_repository.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/widgets/category_manager_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCategoryRepository implements CategoryRepository {
  _FakeCategoryRepository({List<Category>? categories})
      : categories = [...?categories];

  final List<Category> categories;

  @override
  Future<List<Category>> fetchCategories() async => List.of(categories);

  @override
  Future<void> saveCategory(Category category) async {
    final index = categories.indexWhere((item) => item.id == category.id);
    if (index == -1) {
      categories.add(category);
    } else {
      categories[index] = category;
    }
  }

  @override
  Future<void> deleteCategory(String id) async {
    categories.removeWhere((category) => category.id == id);
  }
}

void main() {
  Category buildCategory({String id = 'cat-1', String name = 'Groceries'}) {
    return Category(
      id: id,
      name: name,
      icon: 'groceries',
      colorValue: 0xFF2A6E47,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
  }

  Future<_FakeCategoryRepository> pumpCard(
    WidgetTester tester, {
    List<Category> categories = const [],
  }) async {
    final repository = _FakeCategoryRepository(categories: categories);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoryRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: CategoryManagerCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('lists existing categories', (tester) async {
    await pumpCard(
      tester,
      categories: [buildCategory(), buildCategory(id: 'cat-2', name: 'Dining')],
    );

    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Dining'), findsOneWidget);
  });

  testWidgets('shows an empty state when there are no categories',
      (tester) async {
    await pumpCard(tester);

    expect(find.text('No categories yet'), findsOneWidget);
  });

  testWidgets('creates a category through the editor', (tester) async {
    final repository = await pumpCard(tester);

    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Travel');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(repository.categories, hasLength(1));
    expect(repository.categories.single.name, 'Travel');
    expect(find.text('Travel'), findsOneWidget);
  });

  testWidgets('edits an existing category', (tester) async {
    final repository = await pumpCard(tester, categories: [buildCategory()]);

    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Food');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.categories.single.name, 'Food');
    expect(find.text('Food'), findsOneWidget);
  });

  testWidgets('deletes a category after confirmation', (tester) async {
    final repository = await pumpCard(tester, categories: [buildCategory()]);

    await tester.tap(find.byTooltip('Delete Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repository.categories, isEmpty);
    expect(find.text('No categories yet'), findsOneWidget);
  });
}
