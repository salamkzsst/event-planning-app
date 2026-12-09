import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_model.dart';
import '../services/service_service.dart';

class ServiceTestScreen extends StatefulWidget {
  const ServiceTestScreen({super.key});

  @override
  State<ServiceTestScreen> createState() => _ServiceTestScreenState();
}

class _ServiceTestScreenState extends State<ServiceTestScreen> {
  final ServiceService _serviceService = ServiceService();

  bool _isLoading = false;
  String _result = 'No test has been run yet.';

  Future<void> _testService() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() {
        _result = 'Please log in first.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _result = 'Testing service creation...';
    });

    try {
      // Find the test vendor belonging to this user.
      final vendorSnapshot = await FirebaseFirestore.instance
          .collection('vendors')
          .where('userId', isEqualTo: user.uid)
          .where('businessName', isEqualTo: 'Test Event Vendor')
          .limit(1)
          .get();

      if (vendorSnapshot.docs.isEmpty) {
        throw Exception('Test vendor not found. Run the vendor test first.');
      }

      final vendorId = vendorSnapshot.docs.first.id;

      final serviceId = FirebaseFirestore.instance
          .collection('services')
          .doc()
          .id;

      final now = DateTime.now();

      final service = ServiceModel(
        id: serviceId,
        vendorId: vendorId,
        name: 'Event Decoration Package',
        description: 'Decoration service for event testing.',
        category: 'Decoration',
        price: 1500.0,
        location: 'Hail',
        imageUrl: '',
        isAvailable: true,
        createdAt: now,
        updatedAt: now,
      );

      await _serviceService.createService(service);

      final savedService = await _serviceService.getServiceById(serviceId);

      if (!mounted) return;

      setState(() {
        if (savedService != null &&
            savedService.vendorId == vendorId &&
            savedService.name == service.name) {
          _result =
              'SUCCESS!\n\n'
              'Service created and retrieved successfully.\n\n'
              'Service: ${savedService.name}\n'
              'Price: ${savedService.price} SAR\n'
              'Vendor ID: ${savedService.vendorId}';
        } else {
          _result = 'Service verification failed.';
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
        title: const Text('Service Backend Test'),
        backgroundColor: const Color(0xFFDEC384),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.design_services,
                size: 80,
                color: Color(0xFF767F9E),
              ),
              const SizedBox(height: 24),
              const Text(
                'Service & Firestore Test',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _testService,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF767F9E),
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    _isLoading ? 'Testing...' : 'Create Test Service',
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
