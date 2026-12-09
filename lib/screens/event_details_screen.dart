import 'package:flutter/material.dart';

import '../models/event_model.dart';
import '../services/event_service.dart';
import '../theme/app_colors.dart';
import 'event_budget_screen.dart';
import 'event_requirements_screen.dart';

class EventDetailsScreen extends StatefulWidget {
  final EventModel event;

  const EventDetailsScreen({super.key, required this.event});

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  final EventService _eventService = EventService();

  late EventModel _event;

  bool _saving = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _event = widget.event;
  }

  String _formatDate(DateTime date) {
    return '${date.year}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'planning':
        return 'قيد التخطيط';
      case 'confirmed':
        return 'مؤكدة';
      case 'completed':
        return 'مكتملة';
      case 'cancelled':
        return 'ملغاة';
      default:
        return status.isEmpty ? 'غير محددة' : status;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _openBudget() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => EventBudgetScreen(event: _event)),
    );
  }

  void _openRequirements() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EventRequirementsScreen(event: _event),
      ),
    );
  }

  Future<void> _editEvent() async {
    if (_saving || _deleting) return;

    final formKey = GlobalKey<FormState>();

    final nameController = TextEditingController(text: _event.name);

    final typeController = TextEditingController(text: _event.eventType);

    final locationController = TextEditingController(text: _event.location);

    final guestsController = TextEditingController(
      text: _event.guestCount.toString(),
    );

    final budgetController = TextEditingController(
      text: _event.budget.toStringAsFixed(0),
    );

    DateTime selectedDate = _event.date;

    const statuses = ['planning', 'confirmed', 'completed', 'cancelled'];

    String selectedStatus = statuses.contains(_event.status)
        ? _event.status
        : 'planning';

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              return Directionality(
                textDirection: TextDirection.rtl,
                child: AlertDialog(
                  backgroundColor: AppColors.background,
                  title: const Text('تعديل المناسبة'),
                  content: SizedBox(
                    width: double.maxFinite,
                    child: SingleChildScrollView(
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextFormField(
                              controller: nameController,
                              decoration: const InputDecoration(
                                labelText: 'اسم المناسبة',
                                prefixIcon: Icon(Icons.celebration_outlined),
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'أدخلي اسم المناسبة';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: typeController,
                              decoration: const InputDecoration(
                                labelText: 'نوع المناسبة',
                                prefixIcon: Icon(Icons.category_outlined),
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'أدخلي نوع المناسبة';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: locationController,
                              decoration: const InputDecoration(
                                labelText: 'الموقع',
                                prefixIcon: Icon(Icons.location_on_outlined),
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'أدخلي موقع المناسبة';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: guestsController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'عدد الضيوف',
                                prefixIcon: Icon(Icons.groups_outlined),
                              ),
                              validator: (value) {
                                final count = int.tryParse(value?.trim() ?? '');

                                if (count == null || count < 0) {
                                  return 'أدخلي عددًا صحيحًا غير سالب';
                                }

                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: budgetController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'الميزانية بالريال',
                                prefixIcon: Icon(
                                  Icons.account_balance_wallet_outlined,
                                ),
                              ),
                              validator: (value) {
                                final amount = double.tryParse(
                                  value?.trim() ?? '',
                                );

                                if (amount == null ||
                                    !amount.isFinite ||
                                    amount < 0) {
                                  return 'أدخلي ميزانية صحيحة';
                                }

                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              onPressed: _saving
                                  ? null
                                  : () async {
                                      final picked = await showDatePicker(
                                        context: dialogContext,
                                        initialDate: selectedDate,
                                        firstDate: DateTime(2000),
                                        lastDate: DateTime(2100),
                                      );

                                      if (picked != null) {
                                        setDialogState(() {
                                          selectedDate = picked;
                                        });
                                      }
                                    },
                              icon: const Icon(Icons.calendar_month_outlined),
                              label: Text(
                                'التاريخ: ${_formatDate(selectedDate)}',
                              ),
                            ),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<String>(
                              initialValue: selectedStatus,
                              decoration: const InputDecoration(
                                labelText: 'حالة المناسبة',
                              ),
                              items: statuses.map((status) {
                                return DropdownMenuItem(
                                  value: status,
                                  child: Text(_statusLabel(status)),
                                );
                              }).toList(),
                              onChanged: _saving
                                  ? null
                                  : (value) {
                                      if (value != null) {
                                        setDialogState(() {
                                          selectedStatus = value;
                                        });
                                      }
                                    },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(dialogContext),
                      child: const Text('إلغاء'),
                    ),
                    ElevatedButton(
                      onPressed: _saving
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) {
                                return;
                              }

                              final updatedEvent = _event.copyWith(
                                name: nameController.text.trim(),
                                eventType: typeController.text.trim(),
                                location: locationController.text.trim(),
                                guestCount: int.parse(
                                  guestsController.text.trim(),
                                ),
                                budget: double.parse(
                                  budgetController.text.trim(),
                                ),
                                date: selectedDate,
                                status: selectedStatus,
                              );

                              setDialogState(() {
                                _saving = true;
                              });

                              setState(() {
                                _saving = true;
                              });

                              try {
                                await _eventService.updateEvent(updatedEvent);

                                if (!mounted) return;

                                setState(() {
                                  _event = updatedEvent;
                                });

                                if (dialogContext.mounted) {
                                  Navigator.pop(dialogContext);
                                }

                                _showMessage('تم تحديث المناسبة بنجاح');
                              } catch (e) {
                                if (!mounted) return;

                                _showMessage('تعذر تعديل المناسبة: $e');
                              } finally {
                                if (mounted) {
                                  setState(() {
                                    _saving = false;
                                  });
                                }

                                if (dialogContext.mounted) {
                                  setDialogState(() {
                                    _saving = false;
                                  });
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('حفظ التعديلات'),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    } finally {
      // ننتظر انتهاء انتقال نافذة الحوار قبل التخلص من المتحكمات.
      await Future<void>.delayed(const Duration(milliseconds: 300));

      nameController.dispose();
      typeController.dispose();
      locationController.dispose();
      guestsController.dispose();
      budgetController.dispose();
    }
  }

  Future<void> _deleteEvent() async {
    if (_saving || _deleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('حذف المناسبة'),
            content: const Text(
              'هل أنتِ متأكدة من حذف هذه المناسبة؟\n\n'
              'سيتم حذف سجل المناسبة، لكن البيانات المرتبطة '
              'بها مثل الميزانيات والمتطلبات والحجوزات '
              'لن تُحذف تلقائيًا في النسخة الحالية.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('تراجع'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text(
                  'حذف المناسبة',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _deleting = true;
    });

    try {
      await _eventService.deleteEvent(_event.id);

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (e) {
      _showMessage('تعذر حذف المناسبة: $e');
    } finally {
      if (mounted) {
        setState(() {
          _deleting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _deleting;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('تفاصيل المناسبة'),
          centerTitle: true,
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'تعديل المناسبة',
              onPressed: busy ? null : _editEvent,
              icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
            ),
          ],
        ),
        body: _deleting
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(26),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.celebration_outlined,
                            size: 54,
                            color: AppColors.primary,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _event.name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _statusLabel(_event.status),
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          _detailRow(
                            Icons.category_outlined,
                            'نوع المناسبة',
                            _event.eventType,
                          ),
                          const Divider(height: 28),
                          _detailRow(
                            Icons.calendar_month_outlined,
                            'التاريخ',
                            _formatDate(_event.date),
                          ),
                          const Divider(height: 28),
                          _detailRow(
                            Icons.location_on_outlined,
                            'الموقع',
                            _event.location,
                          ),
                          const Divider(height: 28),
                          _detailRow(
                            Icons.groups_outlined,
                            'عدد الضيوف',
                            '${_event.guestCount}',
                          ),
                          const Divider(height: 28),
                          _detailRow(
                            Icons.account_balance_wallet_outlined,
                            'الميزانية',
                            '${_event.budget.toStringAsFixed(0)} ر.س',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 55,
                      child: ElevatedButton.icon(
                        onPressed: busy ? null : _openBudget,
                        icon: const Icon(Icons.account_balance_wallet_outlined),
                        label: const Text(
                          'إدارة الميزانية',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(17),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 55,
                      child: OutlinedButton.icon(
                        onPressed: busy ? null : _openRequirements,
                        icon: const Icon(Icons.checklist_rtl_outlined),
                        label: const Text(
                          'إدارة المتطلبات',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(17),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      height: 54,
                      child: OutlinedButton.icon(
                        onPressed: busy ? null : _deleteEvent,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text(
                          'حذف المناسبة',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(17),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary, size: 25),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value.isEmpty ? 'غير محدد' : value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
