import '../models/finance.dart';

/// A category to create on first run. Timestamps are not part of a seed; the
/// database stamps them when the row is written.
typedef FinanceCategorySeed = ({
  String id,
  String name,
  FinanceDirection direction,
  String icon,
  int position,
});

/// The categories every new finance workspace starts with.
///
/// Ids are stable because transactions and future exports reference them. A user
/// may rename, reorder or archive a row, but the id never changes.
const List<FinanceCategorySeed> defaultFinanceCategories = [
  (
    id: 'finance-cat-salary',
    name: 'Salary',
    direction: FinanceDirection.income,
    icon: 'payments',
    position: 0,
  ),
  (
    id: 'finance-cat-housing',
    name: 'Housing',
    direction: FinanceDirection.expense,
    icon: 'home',
    position: 1,
  ),
  (
    id: 'finance-cat-utilities',
    name: 'Utilities',
    direction: FinanceDirection.expense,
    icon: 'bolt',
    position: 2,
  ),
  (
    id: 'finance-cat-food',
    name: 'Food',
    direction: FinanceDirection.expense,
    icon: 'shopping_basket',
    position: 3,
  ),
  (
    id: 'finance-cat-transport',
    name: 'Transport',
    direction: FinanceDirection.expense,
    icon: 'directions_bus',
    position: 4,
  ),
  (
    id: 'finance-cat-health',
    name: 'Health',
    direction: FinanceDirection.expense,
    icon: 'medical_services',
    position: 5,
  ),
  (
    id: 'finance-cat-subscriptions',
    name: 'Subscriptions',
    direction: FinanceDirection.expense,
    icon: 'subscriptions',
    position: 6,
  ),
  (
    id: 'finance-cat-other',
    name: 'Other',
    direction: FinanceDirection.expense,
    icon: 'more_horiz',
    position: 7,
  ),
];
