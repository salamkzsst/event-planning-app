import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/favorite_service.dart';
import '../services/service_service.dart';

class FavoriteTestScreen extends StatefulWidget {
  const FavoriteTestScreen({super.key});

  @override
  State<FavoriteTestScreen> createState() => _FavoriteTestScreenState();
}

class _FavoriteTestScreenState extends State<FavoriteTestScreen> {
  final FavoriteService _favoriteService = FavoriteService();
  final ServiceService _serviceService = ServiceService();

  bool _isLoading = false;
  String _result = '';

  Future<void> _testFavorite() async {
    setState(() {
      _isLoading = true;
      _result = '';
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in first.');
      }

      // Get an existing service.
      final services = await _serviceService.getServices();

      if (services.isEmpty) {
        throw Exception('No service found. Create a test service first.');
      }

      final service = services.first;
      final userId = user.uid;
      final serviceId = service.id;

      // Step 1: Add service to favorites.
      await _favoriteService.addToFavorites(userId, serviceId, 'service');

      // Step 2: Verify favorite status.
      final isAdded = await _favoriteService.isFavorite(userId, serviceId);

      if (!isAdded) {
        throw Exception('Service was not added to favorites.');
      }

      // Step 3: Retrieve the user's favorites.
      final favorites = await _favoriteService.getUserFavorites(userId);

      final savedFavorite = favorites.where((favorite) {
        return favorite['itemId'] == serviceId &&
            favorite['userId'] == userId &&
            favorite['itemType'] == 'service';
      }).toList();

      if (savedFavorite.isEmpty) {
        throw Exception('Favorite could not be retrieved.');
      }

      // Step 4: Remove service from favorites.
      await _favoriteService.removeFromFavorites(userId, serviceId);

      // Step 5: Verify removal.
      final isStillFavorite = await _favoriteService.isFavorite(
        userId,
        serviceId,
      );

      if (isStillFavorite) {
        throw Exception('Favorite was not removed successfully.');
      }

      // Step 6: Confirm the item is no longer in the list.
      final favoritesAfterRemoval = await _favoriteService.getUserFavorites(
        userId,
      );

      final stillInList = favoritesAfterRemoval.any(
        (favorite) => favorite['itemId'] == serviceId,
      );

      if (stillInList) {
        throw Exception('Removed favorite still appears in the list.');
      }

      if (!mounted) return;

      setState(() {
        _result =
            '''
SUCCESS!

Favorite Backend Test completed successfully.

Service: ${service.name}

1. Service added to favorites.
2. Favorite status verified.
3. Favorite retrieved from Firestore.
4. Service removed from favorites.
5. Removal verified successfully.

Service ID: $serviceId
User ID: $userId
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
        title: const Text('Favorite Backend Test'),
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
                  Icons.favorite_border,
                  size: 90,
                  color: Color(0xFF767F9E),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Favorite & Firestore Test',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Add a service to favorites, verify it, '
                  'then remove it.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _testFavorite,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF767F9E),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      _isLoading ? 'Testing...' : 'Test Favorite Backend',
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
