import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/budget_model.dart';
import '../models/expense_model.dart';

class BudgetService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  BudgetService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _budgetsCollection =>
      _firestore.collection('budgets');

  CollectionReference<Map<String, dynamic>> get _expensesCollection =>
      _firestore.collection('expenses');

  String get _userId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('User is not authenticated.');
    }
    return uid;
  }

  void _checkBudgetOwner(BudgetModel budget) {
    if (budget.userId != _userId) {
      throw StateError('You do not own this budget.');
    }
  }

  void _checkExpenseOwner(ExpenseModel expense) {
    if (expense.userId != _userId) {
      throw StateError('You do not own this expense.');
    }
  }

  void _checkAmount(double amount) {
    if (!amount.isFinite || amount < 0) {
      throw ArgumentError('Amount must be non-negative.');
    }
  }

  Future<void> _verifyEvent(String eventId, String userId) async {
    final doc = await _firestore.collection('events').doc(eventId).get();

    if (!doc.exists || doc.data()?['userId'] != userId) {
      throw StateError('Event does not belong to user.');
    }
  }

  Future<String> createBudget(BudgetModel budget) async {
    _checkBudgetOwner(budget);
    _checkAmount(budget.totalBudget);

    await _verifyEvent(budget.eventId, _userId);

    final document = _budgetsCollection.doc();
    final now = DateTime.now();

    final budgetToSave = budget.copyWith(
      id: document.id,
      totalExpenses: 0,
      remainingBudget: budget.totalBudget,
      createdAt: now,
      updatedAt: now,
    );

    await document.set(budgetToSave.toMap());
    return document.id;
  }

  Future<List<BudgetModel>> getBudgets(String userId) async {
    if (userId != _userId) {
      throw StateError('Unauthorized budget request.');
    }

    final snapshot = await _budgetsCollection
        .where('userId', isEqualTo: userId)
        .get();

    return snapshot.docs
        .map((doc) => BudgetModel.fromMap(doc.data(), doc.id))
        .toList();
  }

  Future<BudgetModel?> getBudgetById(String budgetId) async {
    final document = await _budgetsCollection.doc(budgetId).get();

    if (!document.exists || document.data() == null) {
      return null;
    }

    final budget = BudgetModel.fromMap(document.data()!, document.id);

    _checkBudgetOwner(budget);
    return budget;
  }

  Stream<List<BudgetModel>> getBudgetsStream(String userId) {
    if (userId != _userId) {
      throw StateError('Unauthorized budget request.');
    }

    return _budgetsCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BudgetModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Future<void> updateBudget(BudgetModel budget) async {
    _checkBudgetOwner(budget);
    _checkAmount(budget.totalBudget);

    final ref = _budgetsCollection.doc(budget.id);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);

      if (!snapshot.exists || snapshot.data() == null) {
        throw StateError('Budget not found.');
      }

      final current = BudgetModel.fromMap(snapshot.data()!, snapshot.id);

      _checkBudgetOwner(current);

      if (budget.eventId != current.eventId) {
        throw StateError('Cannot change budget event.');
      }

      final updated = current.copyWith(
        totalBudget: budget.totalBudget,
        remainingBudget: budget.totalBudget - current.totalExpenses,
        updatedAt: DateTime.now(),
      );

      transaction.update(ref, updated.toMap());
    });
  }

  Future<void> deleteBudget(String budgetId) async {
    final budget = await getBudgetById(budgetId);

    if (budget == null) {
      throw StateError('Budget not found.');
    }

    final expenses = await _expensesCollection
        .where('budgetId', isEqualTo: budgetId)
        .get();

    // Keep this operation within Firestore batch limits.
    if (expenses.docs.length > 400) {
      throw StateError('Too many expenses. Use a server-side cleanup.');
    }

    final batch = _firestore.batch();

    for (final expenseDoc in expenses.docs) {
      final expense = ExpenseModel.fromMap(expenseDoc.data(), expenseDoc.id);

      _checkExpenseOwner(expense);
      batch.delete(expenseDoc.reference);
    }

    batch.delete(_budgetsCollection.doc(budgetId));
    await batch.commit();
  }

  Future<String> createExpense(ExpenseModel expense) async {
    _checkExpenseOwner(expense);
    _checkAmount(expense.amount);

    final expenseRef = _expensesCollection.doc();
    final budgetRef = _budgetsCollection.doc(expense.budgetId);

    await _firestore.runTransaction((transaction) async {
      final budgetSnapshot = await transaction.get(budgetRef);

      if (!budgetSnapshot.exists || budgetSnapshot.data() == null) {
        throw StateError('Budget not found.');
      }

      final budget = BudgetModel.fromMap(
        budgetSnapshot.data()!,
        budgetSnapshot.id,
      );

      _checkBudgetOwner(budget);

      if (expense.eventId != budget.eventId) {
        throw StateError('Expense event mismatch.');
      }

      final updatedTotal = budget.totalExpenses + expense.amount;

      final expenseToSave = expense.copyWith(
        id: expenseRef.id,
        userId: _userId,
        createdAt: DateTime.now(),
      );

      transaction.set(expenseRef, expenseToSave.toMap());

      transaction.update(budgetRef, {
        'totalExpenses': updatedTotal,
        'remainingBudget': budget.totalBudget - updatedTotal,
        'updatedAt': Timestamp.now(),
      });
    });

    return expenseRef.id;
  }

  Future<List<ExpenseModel>> getExpenses(String budgetId) async {
    final budget = await getBudgetById(budgetId);

    if (budget == null) {
      throw StateError('Budget not found.');
    }

    final snapshot = await _expensesCollection
        .where('budgetId', isEqualTo: budgetId)
        .where('userId', isEqualTo: _userId)
        .get();

    return snapshot.docs
        .map((doc) => ExpenseModel.fromMap(doc.data(), doc.id))
        .toList();
  }

  Future<ExpenseModel?> getExpenseById(String expenseId) async {
    final document = await _expensesCollection.doc(expenseId).get();

    if (!document.exists || document.data() == null) {
      return null;
    }

    final expense = ExpenseModel.fromMap(document.data()!, document.id);

    _checkExpenseOwner(expense);
    return expense;
  }

  Stream<List<ExpenseModel>> getExpensesStream(String budgetId) {
    return _expensesCollection
        .where('budgetId', isEqualTo: budgetId)
        .where('userId', isEqualTo: _userId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ExpenseModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Future<void> updateExpense(ExpenseModel expense) async {
    _checkExpenseOwner(expense);
    _checkAmount(expense.amount);

    final expenseRef = _expensesCollection.doc(expense.id);
    final budgetRef = _budgetsCollection.doc(expense.budgetId);

    await _firestore.runTransaction((transaction) async {
      final expenseSnapshot = await transaction.get(expenseRef);
      final budgetSnapshot = await transaction.get(budgetRef);

      if (!expenseSnapshot.exists ||
          expenseSnapshot.data() == null ||
          !budgetSnapshot.exists ||
          budgetSnapshot.data() == null) {
        throw StateError('Expense or budget not found.');
      }

      final currentExpense = ExpenseModel.fromMap(
        expenseSnapshot.data()!,
        expenseSnapshot.id,
      );

      final budget = BudgetModel.fromMap(
        budgetSnapshot.data()!,
        budgetSnapshot.id,
      );

      _checkExpenseOwner(currentExpense);
      _checkBudgetOwner(budget);

      if (expense.budgetId != currentExpense.budgetId ||
          expense.eventId != currentExpense.eventId ||
          expense.eventId != budget.eventId) {
        throw StateError('Cannot change expense ownership or event.');
      }

      final updatedTotal =
          budget.totalExpenses - currentExpense.amount + expense.amount;

      final updatedExpense = expense.copyWith(
        userId: currentExpense.userId,
        createdAt: currentExpense.createdAt,
      );

      transaction.update(expenseRef, updatedExpense.toMap());

      transaction.update(budgetRef, {
        'totalExpenses': updatedTotal,
        'remainingBudget': budget.totalBudget - updatedTotal,
        'updatedAt': Timestamp.now(),
      });
    });
  }

  Future<void> deleteExpense(String expenseId) async {
    final expenseRef = _expensesCollection.doc(expenseId);

    // Read first to determine the budget reference.
    final expense = await getExpenseById(expenseId);

    if (expense == null) {
      throw StateError('Expense not found.');
    }

    final budgetRef = _budgetsCollection.doc(expense.budgetId);

    await _firestore.runTransaction((transaction) async {
      final expenseSnapshot = await transaction.get(expenseRef);
      final budgetSnapshot = await transaction.get(budgetRef);

      if (!expenseSnapshot.exists ||
          expenseSnapshot.data() == null ||
          !budgetSnapshot.exists ||
          budgetSnapshot.data() == null) {
        throw StateError('Expense or budget not found.');
      }

      final currentExpense = ExpenseModel.fromMap(
        expenseSnapshot.data()!,
        expenseSnapshot.id,
      );

      final budget = BudgetModel.fromMap(
        budgetSnapshot.data()!,
        budgetSnapshot.id,
      );

      _checkExpenseOwner(currentExpense);
      _checkBudgetOwner(budget);

      if (currentExpense.budgetId != expense.budgetId ||
          currentExpense.eventId != budget.eventId) {
        throw StateError('Expense budget mismatch.');
      }

      final updatedTotal = budget.totalExpenses - currentExpense.amount;

      transaction.delete(expenseRef);

      transaction.update(budgetRef, {
        'totalExpenses': updatedTotal,
        'remainingBudget': budget.totalBudget - updatedTotal,
        'updatedAt': Timestamp.now(),
      });
    });
  }
}
