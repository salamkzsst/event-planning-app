import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/requirement_model.dart';
import '../services/event_service.dart';
import '../services/requirement_service.dart';

class RequirementTestScreen extends StatefulWidget {
  const RequirementTestScreen({super.key});

  @override
  State<RequirementTestScreen> createState() => _RequirementTestScreenState();
}

class _RequirementTestScreenState extends State<RequirementTestScreen> {
  final EventService _eventService = EventService();
  final RequirementService _requirementService = RequirementService();

  bool _isLoading = false;
  String _result = 'No test has been run yet.';

  Future<void> _testRequirement() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() {
        _result = 'Please log in first.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _result = 'Testing requirement creation...';
    });

    try {
      // Find an existing event owned by the current user.
      final events = await _eventService.getEvents(user.uid);

      if (events.isEmpty) {
        if (!mounted) return;

        setState(() {
          _result =
              'No events found.\n\n'
              'Please create a test event first.';
        });
        return;
      }

      final event = events.first;
      final now = DateTime.now();

      final requirement = RequirementModel(
        id: '',
        eventId: event.id,
        name: 'Event Decoration',
        description: 'Prepare decorations for the event.',
        category: 'Decoration',
        isCompleted: false,
        createdAt: now,
        updatedAt: now,
      );

      // Save the requirement in Firestore.
      final requirementId = await _requirementService.createRequirement(
        requirement,
      );

      // Retrieve the saved requirement.
      final savedRequirement = await _requirementService.getRequirementById(
        requirementId,
      );

      if (!mounted) return;

      setState(() {
        if (savedRequirement != null &&
            savedRequirement.id == requirementId &&
            savedRequirement.eventId == event.id &&
            savedRequirement.name == requirement.name &&
            savedRequirement.category == requirement.category &&
            savedRequirement.isCompleted == false) {
          _result =
              'SUCCESS!\n\n'
              'Requirement created and retrieved successfully.\n\n'
              'Event: ${event.name}\n'
              'Requirement: ${savedRequirement.name}\n'
              'Category: ${savedRequirement.category}\n'
              'Description: ${savedRequirement.description}\n'
              'Completed: ${savedRequirement.isCompleted}\n'
              'Requirement ID: $requirementId\n'
              'Event ID: ${savedRequirement.eventId}';
        } else {
          _result =
              'Requirement verification failed.\n'
              'Please check Firestore.';
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _result = 'TEST FAILED:\n$e';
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
        title: const Text('Requirement Backend Test'),
        backgroundColor: const Color(0xFFDEC384),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.checklist, size: 80, color: Color(0xFF767F9E)),
              const SizedBox(height: 24),
              const Text(
                'Requirements & Firestore Test',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _testRequirement,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF767F9E),
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    _isLoading ? 'Testing...' : 'Create Test Requirement',
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SelectableText(_result, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
