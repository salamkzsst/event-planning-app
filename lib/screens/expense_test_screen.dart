import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/budget_model.dart';
import '../models/expense_model.dart';
import '../services/budget_service.dart';

class ExpenseTestScreen extends StatefulWidget {
  const ExpenseTestScreen({super.key});

  @override
  State<ExpenseTestScreen> createState() => _ExpenseTestScreenState();
}

class _ExpenseTestScreenState extends State<ExpenseTestScreen> {
  final BudgetService _budgetService = BudgetService();

  bool _isLoading = false;
  String _result = '';

  Future<void> _testExpense() async {
    setState(() {
      _isLoading = true;
      _result = '';
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in first.');
      }

      // Get budgets belonging to the current user.
      final budgets = await _budgetService.getBudgets(user.uid);

      if (budgets.isEmpty) {
        throw Exception('No budget found. Create a test budget first.');
      }

      // Use a budget without existing expenses.
      BudgetModel? selectedBudget;

      for (final budget in budgets) {
        if (budget.totalBudget == 10000.0 && budget.totalExpenses == 0.0) {
          selectedBudget = budget;
          break;
        }
      }

      if (selectedBudget == null) {
        throw Exception(
          'No unused test budget found. '
          'Create a new test budget first.',
        );
      }

      final budget = selectedBudget;
      final now = DateTime.now();

      // Create a test expense.
      final expense = ExpenseModel(
        id: '',
        userId: user.uid,
        budgetId: budget.id,
        eventId: budget.eventId,
        name: 'Event Decoration',
        category: 'Decoration',
        amount: 1500.0,
        date: now,
        note: 'Test expense for graduation event.',
        createdAt: now,
      );

      // Save expense and update the budget.
      final expenseId = await _budgetService.createExpense(expense);

      // Retrieve the saved expense.
      final savedExpense = await _budgetService.getExpenseById(expenseId);

      // Retrieve the updated budget.
      final updatedBudget = await _budgetService.getBudgetById(budget.id);

      if (savedExpense == null || updatedBudget == null) {
        throw Exception('Expense or updated budget could not be retrieved.');
      }

      // Verify expense details and ownership.
      if (savedExpense.userId != user.uid ||
          savedExpense.budgetId != budget.id ||
          savedExpense.eventId != budget.eventId ||
          savedExpense.amount != 1500.0) {
        throw Exception('Expense verification failed.');
      }

      // Verify budget calculations.
      if (updatedBudget.totalExpenses != 1500.0 ||
          updatedBudget.remainingBudget != 8500.0) {
        throw Exception(
          'Budget calculation verification failed. '
          'Expenses: ${updatedBudget.totalExpenses}, '
          'Remaining: ${updatedBudget.remainingBudget}',
        );
      }

      if (!mounted) return;

      setState(() {
        _result =
            '''
SUCCESS!

Expense created and retrieved successfully.

Expense Name: ${savedExpense.name}
Category: ${savedExpense.category}
Expense Amount: ${savedExpense.amount} SAR

Total Budget: ${updatedBudget.totalBudget} SAR
Total Expenses: ${updatedBudget.totalExpenses} SAR
Remaining Budget: ${updatedBudget.remainingBudget} SAR

Expense ID: ${savedExpense.id}
Budget ID: ${updatedBudget.id}
User ID: ${savedExpense.userId}
''';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _result = 'FAILED!\n\n$e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE8DDB4),
      appBar: AppBar(
        title: const Text('Expense Backend Test'),
        backgroundColor: const Color(0xFFDEC384),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.receipt_long,
                  size: 90,
                  color: Color(0xFF767F9E),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Expense & Budget Test',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Add a 1,500 SAR expense and verify '
                  'the remaining budget.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _testExpense,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF767F9E),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      _isLoading ? 'Testing...' : 'Create Test Expense',
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                if (_isLoading) const CircularProgressIndicator(),
                if (_result.isNotEmpty)
                  SelectableText(
                    _result,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
