typedef Json = Map<String, dynamic>;

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

List<Json> records(dynamic value) => (value as List).cast<Json>();
