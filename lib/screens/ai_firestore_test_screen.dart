import 'package:flutter/material.dart';

import '../ai/models/ai_input_model.dart';
import '../ai/models/ai_recommendation_model.dart';
import '../ai/services/ai_recommendation_service.dart';

class AIFirestoreTestScreen extends StatefulWidget {
  const AIFirestoreTestScreen({super.key});

  @override
  State<AIFirestoreTestScreen> createState() => _AIFirestoreTestScreenState();
}

class _AIFirestoreTestScreenState extends State<AIFirestoreTestScreen> {
  final AIRecommendationService _aiService = AIRecommendationService();

  bool _isLoading = false;
  String? _error;
  List<AIRecommendationModel> _recommendations = [];

  Future<void> _testFirestore() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _recommendations = [];
    });

    try {
      final input = AIInputModel(
        eventType: 'Wedding',
        eventDate: DateTime(2026, 12, 15),
        location: 'Hail',
        guestCount: 100,
        budget: 10000,
        eventStyle: 'Elegant',
        venuePreference: 'Indoor',
        preferredServices: [],
      );

      final results = await _aiService.getRecommendationsFromFirestore(
        input: input,
      );

      if (!mounted) return;

      setState(() {
        _recommendations = results;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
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
      appBar: AppBar(title: const Text('Meeaad AI - Firestore Test')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
              onPressed: _isLoading ? null : _testFirestore,
              child: Text(_isLoading ? 'Loading...' : 'Test AI with Firestore'),
            ),
            const SizedBox(height: 16),
            if (_isLoading) const Center(child: CircularProgressIndicator()),
            if (_error != null)
              Text('Error: $_error', style: const TextStyle(color: Colors.red)),
            if (!_isLoading && _error == null)
              Text('Recommendations: ${_recommendations.length}'),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: _recommendations.length,
                itemBuilder: (context, index) {
                  final recommendation = _recommendations[index];

                  return Card(
                    child: ListTile(
                      title: Text(recommendation.service.serviceName),
                      subtitle: Text(
                        'Price: ${recommendation.service.price} SAR\n'
                        'Location: ${recommendation.service.location}\n'
                        'Reason: ${recommendation.recommendationReason}',
                      ),
                      trailing: Text(
                        '${recommendation.matchPercentage.toStringAsFixed(1)}%',
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
