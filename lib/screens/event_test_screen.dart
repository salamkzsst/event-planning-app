import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/event_model.dart';
import '../services/event_service.dart';

class EventTestScreen extends StatefulWidget {
  const EventTestScreen({super.key});

  @override
  State<EventTestScreen> createState() => _EventTestScreenState();
}

class _EventTestScreenState extends State<EventTestScreen> {
  final EventService _eventService = EventService();

  bool _isLoading = false;
  String _result = 'No test has been run yet.';

  Future<void> _testEvent() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() {
        _result = 'Please log in first.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _result = 'Testing event creation...';
    });

    try {
      final now = DateTime.now();

      final event = EventModel(
        id: '',
        userId: user.uid,
        name: 'Graduation Party Test',
        eventType: 'Graduation',
        date: now.add(const Duration(days: 30)),
        location: 'Hail',
        budget: 10000.0,
        guestCount: 100,
        status: 'planning',
        createdAt: now,
        updatedAt: now,
      );

      // Create event using EventService.
      final eventId = await _eventService.createEvent(event);

      // Retrieve the event from Firestore.
      final savedEvent = await _eventService.getEventById(eventId);

      if (!mounted) return;

      setState(() {
        if (savedEvent != null &&
            savedEvent.id == eventId &&
            savedEvent.userId == user.uid &&
            savedEvent.name == event.name &&
            savedEvent.budget == event.budget &&
            savedEvent.guestCount == event.guestCount) {
          _result =
              'SUCCESS!\n\n'
              'Event created and retrieved successfully.\n\n'
              'Event: ${savedEvent.name}\n'
              'Type: ${savedEvent.eventType}\n'
              'Location: ${savedEvent.location}\n'
              'Budget: ${savedEvent.budget} SAR\n'
              'Guests: ${savedEvent.guestCount}\n'
              'Status: ${savedEvent.status}\n'
              'Event ID: $eventId';
        } else {
          _result = 'Event verification failed. Check Firestore.';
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
        title: const Text('Event Backend Test'),
        backgroundColor: const Color(0xFFDEC384),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.celebration, size: 80, color: Color(0xFF767F9E)),
              const SizedBox(height: 24),
              const Text(
                'Event & Firestore Test',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _testEvent,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF767F9E),
                    foregroundColor: Colors.white,
                  ),
                  child: Text(_isLoading ? 'Testing...' : 'Create Test Event'),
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
