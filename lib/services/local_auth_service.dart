import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crypto/crypto.dart';

class LocalAuthService {
  static const String _usersKey = 'local_users';
  static const String _currentUserKey = 'current_user';

  // Hash du mot de passe
  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Inscription
  Future<Map<String, dynamic>> register(String email, String password) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Récupérer les utilisateurs existants
      final usersJson = prefs.getString(_usersKey) ?? '{}';
      final Map<String, dynamic> users = json.decode(usersJson);

      // Vérifier si l'email existe déjà
      if (users.containsKey(email)) {
        return {
          'success': false,
          'error': 'email-already-in-use',
          'message': 'An account already exists for this email'
        };
      }

      // Créer le nouvel utilisateur
      final userId = DateTime.now().millisecondsSinceEpoch.toString();
      users[email] = {
        'uid': userId,
        'email': email,
        'password': _hashPassword(password),
        'createdAt': DateTime.now().toIso8601String(),
      };

      // Sauvegarder
      await prefs.setString(_usersKey, json.encode(users));
      
      return {
        'success': true,
        'user': {
          'uid': userId,
          'email': email,
          'createdAt': DateTime.now().toIso8601String(),
        }
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'unknown',
        'message': 'An error occurred: $e'
      };
    }
  }

  // Connexion
  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Récupérer les utilisateurs
      final usersJson = prefs.getString(_usersKey) ?? '{}';
      final Map<String, dynamic> users = json.decode(usersJson);

      // Vérifier si l'utilisateur existe
      if (!users.containsKey(email)) {
        return {
          'success': false,
          'error': 'user-not-found',
          'message': 'No user found with this email'
        };
      }

      // Vérifier le mot de passe
      final user = users[email];
      if (user['password'] != _hashPassword(password)) {
        return {
          'success': false,
          'error': 'wrong-password',
          'message': 'Wrong password'
        };
      }

      // Sauvegarder l'utilisateur connecté
      await prefs.setString(_currentUserKey, email);

      return {
        'success': true,
        'user': {
          'uid': user['uid'],
          'email': user['email'],
          'createdAt': user['createdAt'],
        }
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'unknown',
        'message': 'An error occurred: $e'
      };
    }
  }

  // Déconnexion
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_currentUserKey);
  }

  // Obtenir l'utilisateur connecté
  Future<Map<String, dynamic>?> getCurrentUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString(_currentUserKey);
      
      if (email == null) return null;

      final usersJson = prefs.getString(_usersKey) ?? '{}';
      final Map<String, dynamic> users = json.decode(usersJson);

      if (!users.containsKey(email)) return null;

      final user = users[email];
      return {
        'uid': user['uid'],
        'email': user['email'],
        'createdAt': user['createdAt'],
      };
    } catch (e) {
      if (kDebugMode) {
        print('Error getting current user: $e');
      }
      return null;
    }
  }

  // Obtenir tous les utilisateurs (pour debug)
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usersJson = prefs.getString(_usersKey) ?? '{}';
      final Map<String, dynamic> users = json.decode(usersJson);

      return users.entries.map((entry) {
        return {
          'email': entry.key,
          'uid': entry.value['uid'],
          'createdAt': entry.value['createdAt'],
        };
      }).toList();
    } catch (e) {
      return [];
    }
  }
}
