import 'package:cloud_firestore/cloud_firestore.dart';

class InicioS13Pendiente {
  final DocumentReference<Map<String, dynamic>> referencia;
  final Map<String, dynamic> datos;

  const InicioS13Pendiente({
    required this.referencia,
    required this.datos,
  });
}

class CicloS13Territorio {
  final DateTime inicio;
  final DateTime? cierre;
  final bool enCurso;

  const CicloS13Territorio({
    required this.inicio,
    required this.cierre,
    required this.enCurso,
  });

  bool intersectaPeriodo({
    required DateTime desde,
    required DateTime hasta,
    DateTime? ahora,
  }) {
    final finEfectivo = cierre ?? ahora ?? DateTime.now();
    return !inicio.isAfter(hasta) && !finEfectivo.isBefore(desde);
  }
}

class RegistroS13TerritorioService {
  RegistroS13TerritorioService._();

  static CollectionReference<Map<String, dynamic>> get _registros =>
      FirebaseFirestore.instance.collection('registros_s13_territorio');

  static Future<InicioS13Pendiente?> prepararInicioSiEstaEnCero({
    required String territorioId,
    required String tarjetaId,
    required DateTime enviadoEn,
  }) async {
    final db = FirebaseFirestore.instance;
    final territorio = await _leerDocumento(
      db.collection('territorios').doc(territorioId),
    );
    if (!territorio.exists) return null;
    final territorioData = territorio.data() ?? {};
    if ((territorioData['tipo'] ?? '').toString().toLowerCase() ==
        'comercial') {
      return null;
    }
    final nombre = territorioData['nombre']?.toString() ?? territorioId;
    final base = db.collection('direcciones_globales');
    final consultas = [
      base.where('territorio_id', isEqualTo: territorioId),
      base.where('barrio', isEqualTo: territorioId),
      base.where('barrio', isEqualTo: nombre),
      base.where('territorio_nombre', isEqualTo: nombre),
    ];
    final snapshots = await Future.wait(consultas.map(_leer));
    if (snapshots.any((snapshot) => snapshot.metadata.isFromCache)) return null;
    final direcciones = <String, Map<String, dynamic>>{};
    for (final snapshot in snapshots) {
      for (final doc in snapshot.docs) {
        direcciones[doc.id] = doc.data();
      }
    }

    final activas = direcciones.values.where((d) {
      return d['estado'] != 'removida' &&
          d['estado'] != 'comercio_cerrado' &&
          d['estado_predicacion'] != 'comercio_cerrado';
    });
    if (activas.isEmpty ||
        activas.any((d) =>
            d['predicado'] == true ||
            d['estado_predicacion'] == 'completada')) {
      return null;
    }

    final referencia = _registros.doc(territorioId);
    final snapshot = await _leerDocumento(referencia);
    final datos = snapshot.data() ?? {};
    final inicios = _leerInicios(datos['inicios_en_cero']);
    final cierres = _leerCierres(datos['cierres_100']);
    final ultimoCierre = cierres.isEmpty
        ? DateTime.fromMillisecondsSinceEpoch(0)
        : cierres
            .map((c) => c.fecha ?? c.observadoEn)
            .reduce((a, b) => a.isAfter(b) ? a : b);
    if (inicios.any((inicio) => inicio.isAfter(ultimoCierre))) return null;

    return InicioS13Pendiente(
      referencia: referencia,
      datos: {
        'territorio_id': territorioId,
        'territorio_nombre': nombre,
        'inicios_en_cero': FieldValue.arrayUnion([
          {
            'fecha': Timestamp.fromDate(enviadoEn),
            'tarjeta_id': tarjetaId,
          },
        ]),
        'actualizado_en': FieldValue.serverTimestamp(),
      },
    );
  }

  static Future<InicioS13Pendiente?> prepararCierreSiCompleto({
    required String territorioId,
    required Set<String> direccionesCompletadas,
    required Set<String> direccionesRetiradas,
    required DateTime fechaCambio,
  }) async {
    if (direccionesCompletadas.isEmpty && direccionesRetiradas.isEmpty) {
      return null;
    }

    final db = FirebaseFirestore.instance;
    final territorio = await _leerDocumento(
      db.collection('territorios').doc(territorioId),
    );
    if (!territorio.exists) return null;
    final territorioData = territorio.data() ?? {};
    if ((territorioData['tipo'] ?? '').toString().toLowerCase() ==
        'comercial') {
      return null;
    }
    final nombre = territorioData['nombre']?.toString() ?? territorioId;
    final base = db.collection('direcciones_globales');
    final consultas = [
      base.where('territorio_id', isEqualTo: territorioId),
      base.where('barrio', isEqualTo: territorioId),
      base.where('barrio', isEqualTo: nombre),
      base.where('territorio_nombre', isEqualTo: nombre),
    ];
    final snapshots = await Future.wait(consultas.map(_leer));
    if (snapshots.any((snapshot) => snapshot.metadata.isFromCache)) return null;
    final direcciones = <String, Map<String, dynamic>>{};
    for (final snapshot in snapshots) {
      for (final doc in snapshot.docs) {
        direcciones[doc.id] = doc.data();
      }
    }

    final activas = direcciones.entries.where((entry) {
      final data = entry.value;
      return !direccionesRetiradas.contains(entry.key) &&
          data['estado'] != 'removida' &&
          data['estado'] != 'comercio_cerrado' &&
          data['estado_predicacion'] != 'comercio_cerrado';
    }).toList();
    if (activas.isEmpty ||
        activas.any((entry) {
          final data = entry.value;
          final yaCompletada = data['predicado'] == true ||
              data['estado_predicacion'] == 'completada';
          return !yaCompletada && !direccionesCompletadas.contains(entry.key);
        })) {
      return null;
    }

    final fechas = activas.map((entry) {
      if (direccionesCompletadas.contains(entry.key)) return fechaCambio;
      return _fecha(entry.value['fecha_predicacion']);
    }).toList();
    final fechaCierre = fechas.every((fecha) => fecha != null)
        ? fechas.whereType<DateTime>().reduce((a, b) => a.isAfter(b) ? a : b)
        : null;

    final referencia = _registros.doc(territorioId);
    final snapshot = await _leerDocumento(referencia);
    if (!snapshot.exists) return null;
    final datos = snapshot.data() ?? {};
    final inicios = _leerInicios(datos['inicios_en_cero']);
    final cierres = _leerCierres(datos['cierres_100']);
    final ultimoCierre = cierres.isEmpty
        ? DateTime.fromMillisecondsSinceEpoch(0)
        : cierres
            .map((c) => c.fecha ?? c.observadoEn)
            .reduce((a, b) => a.isAfter(b) ? a : b);
    final iniciosAbiertos = inicios.where((inicio) {
      return inicio.isAfter(ultimoCierre);
    }).toList()
      ..sort();
    if (iniciosAbiertos.isEmpty) return null;

    final inicio = iniciosAbiertos.first;
    final yaCerrado = cierres.any(
      (cierre) =>
          cierre.inicio.millisecondsSinceEpoch == inicio.millisecondsSinceEpoch,
    );
    if (yaCerrado) return null;

    return InicioS13Pendiente(
      referencia: referencia,
      datos: {
        'cierres_100': FieldValue.arrayUnion([
          {
            'inicio_ms': inicio.millisecondsSinceEpoch,
            'fecha':
                fechaCierre == null ? null : Timestamp.fromDate(fechaCierre),
            'observado_en': Timestamp.fromDate(fechaCambio),
          },
        ]),
        'actualizado_en': FieldValue.serverTimestamp(),
      },
    );
  }

  static Future<CicloS13Territorio?> sincronizarYCargarCiclo({
    required String territorioId,
    required bool completo,
    required DateTime? fechaCierre,
    bool permitirEscritura = true,
  }) async {
    final referencia = _registros.doc(territorioId);
    final snapshot = await _leerDocumento(referencia);
    if (!snapshot.exists) return null;
    final datos = snapshot.data() ?? {};
    final inicios = _leerInicios(datos['inicios_en_cero']);
    if (inicios.isEmpty) return null;
    final cierres = _leerCierres(datos['cierres_100']);

    final limite = cierres.isEmpty
        ? DateTime.fromMillisecondsSinceEpoch(0)
        : cierres
            .map((c) => c.fecha ?? c.observadoEn)
            .reduce((a, b) => a.isAfter(b) ? a : b);
    final iniciosAbiertos = inicios.where((i) => i.isAfter(limite)).toList()
      ..sort();
    final inicioAbierto =
        iniciosAbiertos.isEmpty ? null : iniciosAbiertos.first;

    if (completo && inicioAbierto != null) {
      final cierreExistente = cierres.any(
        (c) =>
            c.inicio.millisecondsSinceEpoch ==
            inicioAbierto.millisecondsSinceEpoch,
      );
      if (!cierreExistente && permitirEscritura) {
        final fechaExacta =
            fechaCierre != null && !fechaCierre.isBefore(inicioAbierto)
                ? Timestamp.fromDate(fechaCierre)
                : null;
        await referencia.set({
          'cierres_100': FieldValue.arrayUnion([
            {
              'inicio_ms': inicioAbierto.millisecondsSinceEpoch,
              'fecha': fechaExacta,
              'observado_en': Timestamp.now(),
            },
          ]),
          'actualizado_en': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        return CicloS13Territorio(
          inicio: inicioAbierto,
          cierre: fechaCierre != null && !fechaCierre.isBefore(inicioAbierto)
              ? fechaCierre
              : null,
          enCurso: false,
        );
      }

      if (!cierreExistente) {
        return CicloS13Territorio(
          inicio: inicioAbierto,
          cierre: fechaCierre != null && !fechaCierre.isBefore(inicioAbierto)
              ? fechaCierre
              : null,
          enCurso: false,
        );
      }
    }

    if (inicioAbierto != null) {
      return CicloS13Territorio(
        inicio: inicioAbierto,
        cierre: null,
        enCurso: true,
      );
    }

    if (cierres.isEmpty) return null;
    cierres.sort((a, b) {
      final fechaA = a.fecha ?? a.observadoEn;
      final fechaB = b.fecha ?? b.observadoEn;
      return fechaB.compareTo(fechaA);
    });
    final ultimoCierre = cierres.first;
    return CicloS13Territorio(
      inicio: ultimoCierre.inicio,
      cierre: ultimoCierre.fecha,
      enCurso: false,
    );
  }

  static Future<List<CicloS13Territorio>> cargarCiclosDelPeriodo({
    required String territorioId,
    required DateTime desde,
    required DateTime hasta,
  }) async {
    final snapshot = await _leerDocumento(_registros.doc(territorioId));
    if (!snapshot.exists) return [];
    final datos = snapshot.data() ?? {};
    final inicios = _leerInicios(datos['inicios_en_cero']);
    final cierres = _leerCierres(datos['cierres_100']);
    final ahora = DateTime.now();
    final porInicio = <int, _CierreS13>{
      for (final cierre in cierres)
        cierre.inicio.millisecondsSinceEpoch: cierre,
    };

    return inicios.map((inicio) {
      final cierre = porInicio[inicio.millisecondsSinceEpoch];
      return CicloS13Territorio(
        inicio: inicio,
        cierre: cierre?.fecha,
        enCurso: cierre == null,
      );
    }).where((ciclo) {
      return ciclo.intersectaPeriodo(
        desde: desde,
        hasta: hasta,
        ahora: ahora,
      );
    }).toList()
      ..sort((a, b) => a.inicio.compareTo(b.inicio));
  }

  /// Carga UNA sola vez en Firestore el historial de ciclos ya terminados
  /// (sep–nov 2026), que nunca se registraron en `registros_s13_territorio`.
  /// Es idempotente: no duplica ciclos y omite el territorio que ya tiene un
  /// cierre con fecha. Devuelve cuántos territorios cargó. Después de
  /// ejecutarla con éxito se puede borrar la llamada (y este método).
  static Future<int> sembrarHistorialInicial() async {
    final historial = <({String territorio, DateTime inicio, DateTime cierre})>[
      (
        territorio: 'CACHOEIRA',
        inicio: DateTime(2026, 9, 7),
        cierre: DateTime(2026, 10, 27)
      ),
      (
        territorio: 'CAMPINA DA BARRA',
        inicio: DateTime(2026, 9, 12),
        cierre: DateTime(2026, 11, 1)
      ),
      (
        territorio: 'CENTRO',
        inicio: DateTime(2026, 9, 19),
        cierre: DateTime(2026, 10, 29)
      ),
      (
        territorio: 'COSTEIRA',
        inicio: DateTime(2026, 9, 5),
        cierre: DateTime(2026, 11, 14)
      ),
      (
        territorio: 'IGUAÇU',
        inicio: DateTime(2026, 9, 5),
        cierre: DateTime(2026, 10, 25)
      ),
      (
        territorio: 'TINDIQUERA',
        inicio: DateTime(2026, 9, 7),
        cierre: DateTime(2026, 10, 17)
      ),
    ];

    String norm(String? v) => (v ?? '')
        .trim()
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .toUpperCase();

    final territorios = await FirebaseFirestore.instance
        .collection('territorios')
        .get(const GetOptions(source: Source.server));
    var sembrados = 0;
    for (final ciclo in historial) {
      final buscado = norm(ciclo.territorio);
      QueryDocumentSnapshot<Map<String, dynamic>>? doc;
      for (final t in territorios.docs) {
        if (norm(t.id) == buscado ||
            norm(t.data()['nombre']?.toString()) == buscado) {
          doc = t;
          break;
        }
      }
      if (doc == null) continue;

      final referencia = _registros.doc(doc.id);
      final snapshot = await referencia.get(
        const GetOptions(source: Source.server),
      );
      final datos = snapshot.data() ?? {};
      final inicios = _leerInicios(datos['inicios_en_cero']);
      final cierres = _leerCierres(datos['cierres_100']);
      if (cierres.any((c) => c.fecha != null)) continue;

      final ms = ciclo.inicio.millisecondsSinceEpoch;
      final tieneInicio = inicios.any((i) => i.millisecondsSinceEpoch == ms);
      final tieneCierre =
          cierres.any((c) => c.inicio.millisecondsSinceEpoch == ms);
      if (tieneInicio && tieneCierre) continue;

      await referencia.set({
        'territorio_id': doc.id,
        'territorio_nombre': doc.data()['nombre']?.toString() ?? doc.id,
        if (!tieneInicio)
          'inicios_en_cero': FieldValue.arrayUnion([
            {
              'fecha': Timestamp.fromDate(ciclo.inicio),
              'tarjeta_id': 'historial',
            },
          ]),
        if (!tieneCierre)
          'cierres_100': FieldValue.arrayUnion([
            {
              'inicio_ms': ms,
              'fecha': Timestamp.fromDate(ciclo.cierre),
              'observado_en': Timestamp.fromDate(ciclo.cierre),
            },
          ]),
        'actualizado_en': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      sembrados++;
    }
    return sembrados;
  }

  static Future<QuerySnapshot<Map<String, dynamic>>> _leer(
    Query<Map<String, dynamic>> consulta,
  ) async {
    try {
      return await consulta.get();
    } on FirebaseException catch (error) {
      if (error.code != 'unavailable' && error.code != 'deadline-exceeded') {
        rethrow;
      }
      return consulta.get(const GetOptions(source: Source.cache));
    }
  }

  static Future<DocumentSnapshot<Map<String, dynamic>>> _leerDocumento(
    DocumentReference<Map<String, dynamic>> referencia,
  ) async {
    try {
      return await referencia.get();
    } on FirebaseException catch (error) {
      if (error.code != 'unavailable' && error.code != 'deadline-exceeded') {
        rethrow;
      }
      return referencia.get(const GetOptions(source: Source.cache));
    }
  }

  static List<DateTime> _leerInicios(dynamic valor) {
    if (valor is! List) return [];
    return valor
        .whereType<Map>()
        .map((mapa) => _fecha(mapa['fecha']))
        .whereType<DateTime>()
        .toSet()
        .toList()
      ..sort();
  }

  static List<_CierreS13> _leerCierres(dynamic valor) {
    if (valor is! List) return [];
    return valor
        .whereType<Map>()
        .map((mapa) {
          final inicioMs = mapa['inicio_ms'];
          final inicio = inicioMs is num
              ? DateTime.fromMillisecondsSinceEpoch(inicioMs.toInt())
              : null;
          final observado = _fecha(mapa['observado_en']);
          if (inicio == null || observado == null) return null;
          return _CierreS13(
            inicio: inicio,
            fecha: _fecha(mapa['fecha']),
            observadoEn: observado,
          );
        })
        .whereType<_CierreS13>()
        .toList();
  }

  static DateTime? _fecha(dynamic valor) {
    if (valor is Timestamp) return valor.toDate();
    if (valor is DateTime) return valor;
    return null;
  }
}

class _CierreS13 {
  final DateTime inicio;
  final DateTime? fecha;
  final DateTime observadoEn;

  const _CierreS13({
    required this.inicio,
    required this.fecha,
    required this.observadoEn,
  });
}