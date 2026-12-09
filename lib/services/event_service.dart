import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/event_model.dart';

class EventService {
  final FirebaseFirestore _firestore;

  EventService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _eventsCollection =>
      _firestore.collection('events');

  Future<String> createEvent(EventModel event) async {
    try {
      final DocumentReference<Map<String, dynamic>> document = _eventsCollection
          .doc();

      final EventModel eventToSave = event.copyWith(
        id: document.id,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await document.set(eventToSave.toMap());

      return document.id;
    } catch (e) {
      throw Exception('Failed to create event: $e');
    }
  }

  Future<List<EventModel>> getEvents(String userId) async {
    try {
      final QuerySnapshot<Map<String, dynamic>> snapshot =
          await _eventsCollection.where('userId', isEqualTo: userId).get();

      return snapshot.docs
          .map((doc) => EventModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw Exception('Failed to get events: $e');
    }
  }

  Future<EventModel?> getEventById(String eventId) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> document =
          await _eventsCollection.doc(eventId).get();

      if (!document.exists || document.data() == null) {
        return null;
      }

      return EventModel.fromMap(document.data()!, document.id);
    } catch (e) {
      throw Exception('Failed to get event: $e');
    }
  }

  Future<void> updateEvent(EventModel event) async {
    try {
      final EventModel eventToUpdate = event.copyWith(
        updatedAt: DateTime.now(),
      );

      await _eventsCollection.doc(event.id).update(eventToUpdate.toMap());
    } catch (e) {
      throw Exception('Failed to update event: $e');
    }
  }

  Future<void> deleteEvent(String eventId) async {
    try {
      await _eventsCollection.doc(eventId).delete();
    } catch (e) {
      throw Exception('Failed to delete event: $e');
    }
  }
}
