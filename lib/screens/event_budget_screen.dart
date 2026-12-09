import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/budget_model.dart';
import '../models/event_model.dart';
import '../models/expense_model.dart';
import '../services/budget_service.dart';
import '../theme/app_colors.dart';

class EventBudgetScreen extends StatefulWidget {
  final EventModel event;

  const EventBudgetScreen({super.key, required this.event});

  @override
  State<EventBudgetScreen> createState() => _EventBudgetScreenState();
}

class _EventBudgetScreenState extends State<EventBudgetScreen> {
  final BudgetService _budgetService = BudgetService();

  late Future<BudgetModel?> _budgetFuture;
  bool _creatingBudget = false;

  @override
  void initState() {
    super.initState();
    _loadBudget();
  }

  void _loadBudget() {
    _budgetFuture = _fetchBudget();
  }

  Future<BudgetModel?> _fetchBudget() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      throw Exception('يجب تسجيل الدخول أولًا');
    }

    final budgets = await _budgetService.getBudgets(userId);

    for (final budget in budgets) {
      if (budget.eventId == widget.event.id) {
        return budget;
      }
    }

    return null;
  }

  Future<void> _refresh() async {
    if (!mounted) return;

    setState(_loadBudget);

    try {
      await _budgetFuture;
    } catch (_) {
      // FutureBuilder يعرض الخطأ.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createBudget() async {
    if (_creatingBudget) return;

    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      _showMessage('يجب تسجيل الدخول أولًا');
      return;
    }

    setState(() {
      _creatingBudget = true;
    });

    try {
      final existing = await _fetchBudget();

      if (existing == null) {
        final now = DateTime.now();

        final budget = BudgetModel(
          id: '',
          eventId: widget.event.id,
          userId: userId,
          totalBudget: widget.event.budget,
          totalExpenses: 0,
          remainingBudget: widget.event.budget,
          createdAt: now,
          updatedAt: now,
        );

        await _budgetService.createBudget(budget);
        _showMessage('تم إنشاء ميزانية المناسبة بنجاح');
      }

      await _refresh();
    } catch (e) {
      _showMessage('تعذر إنشاء الميزانية: $e');
    } finally {
      if (mounted) {
        setState(() {
          _creatingBudget = false;
        });
      }
    }
  }

  // نافذة إضافة المصروف وتعديله
  Future<void> _showExpenseForm(
    BudgetModel budget, {
    ExpenseModel? existingExpense,
  }) async {
    final isEditing = existingExpense != null;

    final nameController = TextEditingController(
      text: existingExpense?.name ?? '',
    );

    final amountController = TextEditingController(
      text: existingExpense?.amount.toString() ?? '',
    );

    final categoryController = TextEditingController(
      text: existingExpense?.category ?? '',
    );

    final noteController = TextEditingController(
      text: existingExpense?.note ?? '',
    );

    final formKey = GlobalKey<FormState>();

    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          bool saving = false;

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return Directionality(
                textDirection: TextDirection.rtl,
                child: AlertDialog(
                  title: Text(isEditing ? 'تعديل المصروف' : 'إضافة مصروف جديد'),
                  content: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: nameController,
                            decoration: const InputDecoration(
                              labelText: 'اسم المصروف',
                              hintText: 'مثال: حجز القاعة',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'أدخلي اسم المصروف';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: amountController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'المبلغ بالريال',
                            ),
                            validator: (value) {
                              final amount = double.tryParse(
                                (value ?? '').trim(),
                              );

                              if (amount == null ||
                                  !amount.isFinite ||
                                  amount <= 0) {
                                return 'أدخلي مبلغًا صحيحًا';
                              }

                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: categoryController,
                            decoration: const InputDecoration(
                              labelText: 'التصنيف',
                              hintText: 'مثال: قاعات',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: noteController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'ملاحظات (اختياري)',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: saving
                          ? null
                          : () => Navigator.pop(dialogContext, false),
                      child: const Text('إلغاء'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: saving
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) {
                                return;
                              }

                              final userId =
                                  FirebaseAuth.instance.currentUser?.uid;

                              if (userId == null) {
                                ScaffoldMessenger.of(dialogContext)
                                    .showSnackBar(
                                      const SnackBar(
                                        content: Text('يجب تسجيل الدخول أولًا'),
                                      ),
                                    );
                                return;
                              }

                              setDialogState(() {
                                saving = true;
                              });

                              final amount = double.parse(
                                amountController.text.trim(),
                              );

                              final now = DateTime.now();

                              try {
                                if (isEditing) {
                                  final updatedExpense = existingExpense
                                      .copyWith(
                                        name: nameController.text.trim(),
                                        amount: amount,
                                        category: categoryController.text
                                            .trim(),
                                        note: noteController.text.trim(),
                                      );

                                  await _budgetService.updateExpense(
                                    updatedExpense,
                                  );
                                } else {
                                  final expense = ExpenseModel(
                                    id: '',
                                    userId: userId,
                                    budgetId: budget.id,
                                    eventId: widget.event.id,
                                    name: nameController.text.trim(),
                                    category: categoryController.text.trim(),
                                    amount: amount,
                                    date: now,
                                    note: noteController.text.trim(),
                                    createdAt: now,
                                  );

                                  await _budgetService.createExpense(expense);
                                }

                                if (!dialogContext.mounted) {
                                  return;
                                }

                                Navigator.pop(dialogContext, true);
                              } catch (e) {
                                if (!dialogContext.mounted) {
                                  return;
                                }

                                ScaffoldMessenger.of(dialogContext)
                                    .showSnackBar(
                                      SnackBar(
                                        content: Text('تعذر حفظ المصروف: $e'),
                                      ),
                                    );

                                setDialogState(() {
                                  saving = false;
                                });
                              }
                            },
                      child: Text(
                        saving
                            ? 'جارٍ الحفظ...'
                            : isEditing
                            ? 'حفظ التعديلات'
                            : 'حفظ المصروف',
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );

      if (saved == true && mounted) {
        _showMessage(
          isEditing ? 'تم تعديل المصروف بنجاح' : 'تمت إضافة المصروف بنجاح',
        );

        await _refresh();
      }
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 300));

      nameController.dispose();
      amountController.dispose();
      categoryController.dispose();
      noteController.dispose();
    }
  }

  // حذف المصروف بعد تأكيد المستخدم
  Future<void> _deleteExpense(ExpenseModel expense) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('حذف المصروف'),
            content: Text(
              'هل أنتِ متأكدة من حذف "${expense.name}"؟ '
              'سيتم تحديث الميزانية بعد الحذف.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('حذف'),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await _budgetService.deleteExpense(expense.id);

      if (!mounted) return;

      _showMessage('تم حذف المصروف بنجاح');
      await _refresh();
    } catch (e) {
      _showMessage('تعذر حذف المصروف: $e');
    }
  }

  String _money(double amount) {
    return '${amount.toStringAsFixed(2)} ر.س';
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('إدارة الميزانية'),
          centerTitle: true,
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: FutureBuilder<BudgetModel?>(
          future: _budgetFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (snapshot.hasError) {
              return _messageView(
                'تعذر تحميل الميزانية',
                Icons.error_outline,
                onPressed: _refresh,
              );
            }

            final budget = snapshot.data;

            if (budget == null) {
              return _messageView(
                'لم تُنشأ ميزانية لهذه المناسبة بعد',
                Icons.account_balance_wallet_outlined,
                onPressed: _creatingBudget ? null : _createBudget,
                buttonText: _creatingBudget
                    ? 'جارٍ الإنشاء...'
                    : 'إنشاء الميزانية',
              );
            }

            return _budgetContent(budget);
          },
        ),
      ),
    );
  }

  Widget _budgetContent(BudgetModel budget) {
    final spent = budget.totalExpenses;
    final total = budget.totalBudget;
    final remaining = budget.remainingBudget;

    final double progress = total > 0
        ? (spent / total).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.event.name,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 18),

          // ملخص الميزانية
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'الميزانية الإجمالية',
                  style: TextStyle(fontSize: 17, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  _money(total),
                  style: const TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 20),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 11,
                  borderRadius: BorderRadius.circular(12),
                  backgroundColor: AppColors.white,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(child: _amountInfo('المصروف', _money(spent))),
                    Expanded(child: _amountInfo('المتبقي', _money(remaining))),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'مصروفات المناسبة',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showExpenseForm(budget),
                icon: const Icon(Icons.add_rounded),
                label: const Text('إضافة مصروف'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          StreamBuilder<List<ExpenseModel>>(
            stream: _budgetService.getExpensesStream(budget.id),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('تعذر تحميل المصروفات'),
                );
              }

              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              final expenses = snapshot.data!
                  .where((expense) => expense.eventId == widget.event.id)
                  .toList();

              expenses.sort((a, b) => b.date.compareTo(a.date));

              if (expenses.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(
                    child: Text(
                      'ما أضفتِ أي مصروفات حتى الآن',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 16,
                      ),
                    ),
                  ),
                );
              }

              return Column(
                children: expenses
                    .map((expense) => _expenseCard(budget, expense))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _amountInfo(String title, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
        ),
        const SizedBox(height: 7),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ],
    );
  }

  // بطاقة المصروف مع زري التعديل والحذف
  Widget _expenseCard(BudgetModel budget, ExpenseModel expense) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            color: AppColors.primary,
            size: 28,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (expense.category.isNotEmpty)
                  Text(
                    expense.category,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                const SizedBox(height: 5),
                Text(
                  _money(expense.amount),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),

          // تعديل
          IconButton(
            tooltip: 'تعديل المصروف',
            onPressed: () => _showExpenseForm(budget, existingExpense: expense),
            icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
          ),

          // حذف
          IconButton(
            tooltip: 'حذف المصروف',
            onPressed: () => _deleteExpense(expense),
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
          ),
        ],
      ),
    );
  }

  Widget _messageView(
    String message,
    IconData icon, {
    VoidCallback? onPressed,
    String buttonText = 'إعادة المحاولة',
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 65, color: AppColors.primary),
            const SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: Text(buttonText),
            ),
          ],
        ),
      ),
    );
  }
}
