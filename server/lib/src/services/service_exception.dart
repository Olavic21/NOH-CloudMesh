/// Erreur métier. Le code et le message sont renvoyés tels quels au client.
class ServiceException implements Exception {
  const ServiceException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'ServiceException($code) : $message';
}
