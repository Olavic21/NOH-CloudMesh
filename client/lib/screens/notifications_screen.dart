/// Écran « Alertes » (notifications).
///
/// Le module de notifications (Habiba) n'est pas encore implémenté :
/// cet écran affiche un état vide en attendant l'API dédiée.
library;

import 'package:flutter/material.dart';

/// Liste des notifications de l'utilisateur.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alertes')),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_none, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'Aucune notification',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
