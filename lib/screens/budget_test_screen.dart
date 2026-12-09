import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class BudgetTestScreen extends StatefulWidget {
  const BudgetTestScreen({super.key});

  @override
  State<BudgetTestScreen> createState() => _BudgetTestScreenState();
}

class _BudgetTestScreenState extends State<BudgetTestScreen> {
  bool _isLoading = false;
  String _result = '';

  Future<void> _testBudget() async {
    setState(() {
      _isLoading = true;
      _result = '';
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in first.');
      }

      final eventSnapshot = await FirebaseFirestore.instance
          .collection('events')
          .where('userId', isEqualTo: user.uid)
          .limit(1)
          .get();

      if (eventSnapshot.docs.isEmpty) {
        throw Exception('No event found. Create a test event first.');
      }

      final eventDoc = eventSnapshot.docs.first;

      final budgetRef = FirebaseFirestore.instance.collection('budgets').doc();

      await budgetRef.set({
        'eventId': eventDoc.id,
        'userId': user.uid,
        'totalBudget': 10000.0,
        'totalExpenses': 0.0,
        'remainingBudget': 10000.0,
        'createdAt': Timestamp.now(),
        'updatedAt': Timestamp.now(),
      });

      final savedBudget = await budgetRef.get();

      if (!savedBudget.exists) {
        throw Exception('Budget could not be retrieved.');
      }

      final data = savedBudget.data()!;

      if (!mounted) return;

      setState(() {
        _result =
            '''
SUCCESS!

Budget created and retrieved successfully.

Total Budget: ${data['totalBudget']} SAR
Total Expenses: ${data['totalExpenses']} SAR
Remaining Budget: ${data['remainingBudget']} SAR

Budget ID: ${savedBudget.id}
Event ID: ${data['eventId']}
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
        title: const Text('Budget Backend Test'),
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
                  Icons.account_balance_wallet_outlined,
                  size: 90,
                  color: Color(0xFF767F9E),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Budget & Firestore Test',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _testBudget,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF767F9E),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      _isLoading ? 'Testing...' : 'Create Test Budget',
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
