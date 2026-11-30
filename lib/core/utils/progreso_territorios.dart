class ResumenProgreso {
  final int total;
  final int completadas;

  const ResumenProgreso({
    required this.total,
    required this.completadas,
  });

  int get pendientes => (total - completadas).clamp(0, total);

  double get porcentaje =>
      total == 0 ? 0 : (completadas / total).clamp(0.0, 1.0);
}

class ProgresoTerritorios {
  static const _estadosExcluidos = {'REMOVIDA', 'COMERCIO CERRADO'};

  static ResumenProgreso calcular({
    required Map<String, Map<String, dynamic>> territorios,
    required Map<String, Map<String, dynamic>> direcciones,
    required bool comercial,
  }) {
    final incluidos = idsDireccionesActivas(
      territorios: territorios,
      direcciones: direcciones,
      comercial: comercial,
    );

    var completadas = 0;
    for (final id in incluidos) {
      if (estaCompletada(direcciones[id]!)) completadas++;
    }
    return ResumenProgreso(total: incluidos.length, completadas: completadas);
  }

  static Set<String> idsDireccionesActivas({
    required Map<String, Map<String, dynamic>> territorios,
    required Map<String, Map<String, dynamic>> direcciones,
    required bool comercial,
  }) {
    final idPorNombre = <String, String>{};
    final tiposPorId = <String, String>{};
    for (final entry in territorios.entries) {
      final data = entry.value;
      final nombre = _normalizar(data['nombre']?.toString());
      final id = _normalizar(entry.key);
      if (id.isEmpty) continue;
      tiposPorId[entry.key] = _normalizar(data['tipo']?.toString());
      idPorNombre[id] = entry.key;
      if (nombre.isNotEmpty) idPorNombre[nombre] = entry.key;
    }

    final idsIncluidos = <String>{};
    for (final entry in direcciones.entries) {
      if (idsIncluidos.contains(entry.key)) continue;
      final data = entry.value;
      if (_estadoExcluido(data['estado']) ||
          _estadoExcluido(data['estado_predicacion'])) {
        continue;
      }

      final territorioId = resolverTerritorioId(data, idPorNombre);
      final tipo = territorioId == null ? null : tiposPorId[territorioId];
      if (territorioId == null ||
          esTerritorioBase(tipo) ||
          esTerritorioComercial(tipo) != comercial) {
        continue;
      }

      idsIncluidos.add(entry.key);
    }
    return idsIncluidos;
  }

  static bool esDireccionActiva(Map<String, dynamic> data) =>
      !_estadoExcluido(data['estado']) &&
      !_estadoExcluido(data['estado_predicacion']);

  static bool estaCompletada(Map<String, dynamic> data) =>
      data['predicado'] == true || data['estado_predicacion'] == 'completada';

  static bool esTerritorioComercial(String? tipo) =>
      _normalizar(tipo) == 'COMERCIAL';

  static bool esTerritorioBase(String? tipo) => _normalizar(tipo) == 'BASE';

  static String? resolverTerritorioId(
    Map<String, dynamic> data,
    Map<String, String> idPorNombre,
  ) {
    for (final field in const [
      'territorio_id',
      'barrio',
      'territorio_nombre',
    ]) {
      final key = _normalizar(data[field]?.toString());
      final id = idPorNombre[key];
      if (id != null) return id;
    }
    return null;
  }

  static bool _estadoExcluido(dynamic value) =>
      _estadosExcluidos.contains(_normalizar(value?.toString()));

  static String _normalizar(String? value) => (value ?? '')
      .trim()
      .replaceAll('_', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .toUpperCase();
}
