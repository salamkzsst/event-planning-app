import '../models/user_model.dart';
import 'user_service.dart';

class ProfileService {
  final UserService _userService;

  ProfileService({UserService? userService})
    : _userService = userService ?? UserService();

  Future<UserModel?> getProfile(String userId) async {
    try {
      return await _userService.getUserById(userId);
    } catch (e) {
      throw Exception('Failed to get profile: $e');
    }
  }

  Stream<UserModel?> watchProfile(String userId) {
    try {
      return _userService.watchUser(userId);
    } catch (e) {
      throw Exception('Failed to watch profile: $e');
    }
  }

  Future<UserModel> updateProfile({
    required String userId,
    String? name,
    String? phone,
    String? profileImageUrl,
  }) async {
    try {
      final UserModel? currentUser = await _userService.getUserById(userId);

      if (currentUser == null) {
        throw Exception('User profile was not found.');
      }

      final UserModel updatedUser = currentUser.copyWith(
        name: name?.trim(),
        phone: phone?.trim(),
        profileImageUrl: profileImageUrl,
        updatedAt: DateTime.now().toUtc(),
      );

      await _userService.updateUser(updatedUser);

      return updatedUser;
    } catch (e) {
      throw Exception('Failed to update profile: $e');
    }
  }

  Future<void> updateProfileImageUrl({
    required String userId,
    required String imageUrl,
  }) async {
    try {
      final UserModel? currentUser = await _userService.getUserById(userId);

      if (currentUser == null) {
        throw Exception('User profile was not found.');
      }

      final UserModel updatedUser = currentUser.copyWith(
        profileImageUrl: imageUrl,
        updatedAt: DateTime.now().toUtc(),
      );

      await _userService.updateUser(updatedUser);
    } catch (e) {
      throw Exception('Failed to update profile image: $e');
    }
  }
}
