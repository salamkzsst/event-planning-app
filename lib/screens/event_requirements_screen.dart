import 'package:flutter/material.dart';

import '../models/event_model.dart';
import '../models/requirement_model.dart';
import '../services/requirement_service.dart';
import '../theme/app_colors.dart';

class EventRequirementsScreen extends StatefulWidget {
  final EventModel event;

  const EventRequirementsScreen({super.key, required this.event});

  @override
  State<EventRequirementsScreen> createState() =>
      _EventRequirementsScreenState();
}

class _EventRequirementsScreenState extends State<EventRequirementsScreen> {
  final RequirementService _service = RequirementService();

  late Future<List<RequirementModel>> _requirementsFuture;

  @override
  void initState() {
    super.initState();
    _loadRequirements();
  }

  void _loadRequirements() {
    _requirementsFuture = _service.getRequirements(widget.event.id);
  }

  Future<void> _refresh() async {
    setState(_loadRequirements);

    try {
      await _requirementsFuture;
    } catch (_) {
      // The error is displayed by FutureBuilder.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showRequirementDialog({RequirementModel? requirement}) async {
    final nameController = TextEditingController(text: requirement?.name ?? '');

    final descriptionController = TextEditingController(
      text: requirement?.description ?? '',
    );

    final categoryController = TextEditingController(
      text: requirement?.category ?? '',
    );

    final formKey = GlobalKey<FormState>();
    bool saving = false;

    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return Directionality(
                textDirection: TextDirection.rtl,
                child: AlertDialog(
                  backgroundColor: AppColors.background,
                  title: Text(
                    requirement == null ? 'إضافة متطلب جديد' : 'تعديل المتطلب',
                  ),
                  content: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: nameController,
                            decoration: const InputDecoration(
                              labelText: 'اسم المتطلب',
                              hintText: 'مثال: تجهيز القاعة',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'أدخلي اسم المتطلب';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: categoryController,
                            decoration: const InputDecoration(
                              labelText: 'التصنيف',
                              hintText: 'مثال: القاعات',
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: descriptionController,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'الوصف (اختياري)',
                              hintText: 'تفاصيل المتطلب',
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

                              setDialogState(() {
                                saving = true;
                              });

                              final now = DateTime.now();

                              try {
                                if (requirement == null) {
                                  final newRequirement = RequirementModel(
                                    id: '',
                                    eventId: widget.event.id,
                                    name: nameController.text.trim(),
                                    description: descriptionController.text
                                        .trim(),
                                    category: categoryController.text.trim(),
                                    isCompleted: false,
                                    createdAt: now,
                                    updatedAt: now,
                                  );

                                  await _service.createRequirement(
                                    newRequirement,
                                  );
                                } else {
                                  final updatedRequirement = requirement
                                      .copyWith(
                                        name: nameController.text.trim(),
                                        description: descriptionController.text
                                            .trim(),
                                        category: categoryController.text
                                            .trim(),
                                      );

                                  await _service.updateRequirement(
                                    updatedRequirement,
                                  );
                                }

                                if (!dialogContext.mounted) return;

                                Navigator.pop(dialogContext, true);
                              } catch (e) {
                                if (!dialogContext.mounted) return;

                                ScaffoldMessenger.of(dialogContext)
                                    .showSnackBar(
                                      SnackBar(
                                        content: Text('تعذر حفظ المتطلب: $e'),
                                      ),
                                    );

                                setDialogState(() {
                                  saving = false;
                                });
                              }
                            },
                      child: Text(saving ? 'جارٍ الحفظ...' : 'حفظ'),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );

      if (saved == true && mounted) {
        _showMessage('تم حفظ المتطلب بنجاح');
        await _refresh();
      }
    } finally {
      nameController.dispose();
      descriptionController.dispose();
      categoryController.dispose();
    }
  }

  Future<void> _toggleCompleted(RequirementModel requirement) async {
    try {
      await _service.updateRequirement(
        requirement.copyWith(isCompleted: !requirement.isCompleted),
      );

      await _refresh();
    } catch (e) {
      _showMessage('تعذر تحديث حالة المتطلب: $e');
    }
  }

  Future<void> _deleteRequirement(RequirementModel requirement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('حذف المتطلب'),
            content: Text('هل تريدين حذف "${requirement.name}"؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('حذف', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true) return;

    try {
      await _service.deleteRequirement(requirement.id);

      _showMessage('تم حذف المتطلب');
      await _refresh();
    } catch (e) {
      _showMessage('تعذر حذف المتطلب: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('متطلبات المناسبة'),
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
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showRequirementDialog(),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('إضافة متطلب'),
        ),
        body: FutureBuilder<List<RequirementModel>>(
          future: _requirementsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (snapshot.hasError) {
              return _emptyView('تعذر تحميل المتطلبات', Icons.error_outline);
            }

            final requirements = snapshot.data ?? [];

            requirements.sort((a, b) {
              if (a.isCompleted != b.isCompleted) {
                return a.isCompleted ? 1 : -1;
              }

              return b.createdAt.compareTo(a.createdAt);
            });

            final completed = requirements
                .where((item) => item.isCompleted)
                .length;

            final total = requirements.length;

            if (requirements.isEmpty) {
              return _emptyView(
                'ما أضفتِ أي متطلبات لهذه المناسبة بعد',
                Icons.checklist_rounded,
              );
            }

            return RefreshIndicator(
              onRefresh: _refresh,
              color: AppColors.primary,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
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
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'إنجاز متطلبات المناسبة',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '$completed من $total مكتمل',
                          style: const TextStyle(
                            fontSize: 17,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                          value: total == 0 ? 0 : completed / total,
                          minHeight: 10,
                          borderRadius: BorderRadius.circular(12),
                          backgroundColor: Colors.white,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'قائمة المتطلبات',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...requirements.map(_requirementCard),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _requirementCard(RequirementModel requirement) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: requirement.isCompleted,
            activeColor: AppColors.primary,
            onChanged: (_) => _toggleCompleted(requirement),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    requirement.name,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                      decoration: requirement.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  if (requirement.category.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      requirement.category,
                      style: const TextStyle(color: AppColors.primary),
                    ),
                  ],
                  if (requirement.description.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      requirement.description,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Text(
                    requirement.isCompleted ? 'مكتمل' : 'قيد التنفيذ',
                    style: TextStyle(
                      color: requirement.isCompleted
                          ? Colors.green
                          : AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Column(
            children: [
              IconButton(
                tooltip: 'تعديل',
                onPressed: () =>
                    _showRequirementDialog(requirement: requirement),
                icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
              ),
              IconButton(
                tooltip: 'حذف',
                onPressed: () => _deleteRequirement(requirement),
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyView(String message, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 70, color: AppColors.primary),
            const SizedBox(height: 18),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
