/// Écran « Supervision » pour l'administrateur : toutes les demandes.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import '../widgets/ui_kit.dart';
import 'request_details_screen.dart';

/// Vue d'ensemble de toutes les demandes (admin).
class SupervisionScreen extends StatefulWidget {
  const SupervisionScreen({super.key});

  @override
  State<SupervisionScreen> createState() => _SupervisionScreenState();
}

class _SupervisionScreenState extends State<SupervisionScreen> {
  final AuthService _auth = AuthService.instance;
  List<AdminRequest> _requests = [];
  bool _isLoading = true;
  String? _errorMessage;
  StreamSubscription<Event>? _eventSub;

  @override
  void initState() {
    super.initState();
    _fetch();
    // Rafraîchissement temps réel sur événement serveur
    _eventSub = AuthService.instance.eventStream.listen((event) {
      if (event.event == 'NOTIFICATION' ||
          event.event == 'REQUEST_SUBMITTED') {
        _fetch(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final requests = await _auth.getServiceRequests();
      if (!mounted) return;
      setState(() {
        _requests = requests;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _errorMessage = 'Erreur: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const PageHeader(title: 'Supervision des demandes'),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _fetch, child: const Text('Réessayer')),
          ],
        ),
      );
    }
    if (_requests.isEmpty) {
      return const Center(
        child: Text('Aucune demande',
            style: TextStyle(color: Colors.grey)),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetch,
      child: ListView.builder(
        itemCount: _requests.length,
        itemBuilder: (context, index) {
          final request = _requests[index];
          return RequestCard(
            request: request,
            subtitle: [
              if (request.username != null) request.username!,
              if (request.serviceName != null) request.serviceName!,
            ].join(' • '),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      RequestDetailsScreen(requestId: request.id),
                ),
              );
              _fetch();
            },
          );
        },
      ),
    );
  }
}
