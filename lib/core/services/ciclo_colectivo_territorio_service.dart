import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'package:araucaria_sur/core/utils/progreso_territorios.dart';

class EstadoCicloColectivo {
  final String estado;
  final DateTime? inicio;
  final DateTime? cierre;

  const EstadoCicloColectivo({
    required this.estado,
    required this.inicio,
    required this.cierre,
  });

  bool get reiniciado => estado == 'completado';
}

class CicloColectivoTerritorio {
  final String id;
  final DateTime? inicio;
  final DateTime? cierre;
  final String estado;
  final int totalDirecciones;
  final int completadas;

  const CicloColectivoTerritorio({
    required this.id,
    required this.inicio,
    required this.cierre,
    required this.estado,
    required this.totalDirecciones,
    required this.completadas,
  });

  bool intersectaPeriodo({
    required DateTime desde,
    required DateTime hasta,
    DateTime? ahora,
  }) {
    final fechaInicio = inicio;
    final finEfectivo = cierre ?? ahora ?? DateTime.now();
    return (fechaInicio == null || !fechaInicio.isAfter(hasta)) &&
        !finEfectivo.isBefore(desde);
  }
}

class CicloColectivoTerritorioService {
  CicloColectivoTerritorioService._();

  static const _coleccionArchivo = 'ciclos_colectivos_territorios';
  static const _documentoEstado = 'ciclo_global_territorios';
  static const _loteMaximo = 400;
  static DocumentReference<Map<String, dynamic>> get _estadoRef =>
      FirebaseFirestore.instance.collection('sistema').doc(_documentoEstado);

  static Future<void> iniciarSiCorresponde({
    required String territorioId,
    required DateTime enviadoEn,
  }) async {
    final db = FirebaseFirestore.instance;
    final territorio =
        await db.collection('territorios').doc(territorioId).get();
    if (!territorio.exists) return;
    final tipo = territorio.data()?['tipo']?.toString().trim().toLowerCase();
    if (tipo == 'base' ||
        tipo == 'comercial' ||
        territorioId.trim().toLowerCase() == 'base') {
      return;
    }

    final nuevoCicloId = db.collection(_coleccionArchivo).doc().id;
    await db.runTransaction((transaction) async {
      final snapshot = await transaction.get(_estadoRef);
      final data = snapshot.data() ?? const <String, dynamic>{};
      if (data['estado'] == 'cerrando') return;
      if (data['estado'] == 'en_curso') return;

      transaction.set(
        _estadoRef,
        {
          'estado': 'en_curso',
          'ciclo_id': nuevoCicloId,
          'inicio_en': Timestamp.fromDate(enviadoEn),
          'actualizado_en': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
  }

  static Future<void> evaluarYCerrarSiCompleto({
    required DateTime fechaEvento,
  }) async {

    final db = FirebaseFirestore.instance;
    final territoriosSnap =
        await db.collection('territorios').get(const GetOptions(source: Source.server));
    final direccionesSnap = await db
        .collection('direcciones_globales')
        .get(const GetOptions(source: Source.server));
    final estadoActual =
        await _estadoRef.get(const GetOptions(source: Source.server));
    final estadoData = estadoActual.data() ?? const <String, dynamic>{};
    final reanudando = estadoData['estado'] == 'cerrando';
    var fechaCierreEfectiva = reanudando
        ? (_leerFecha(estadoData['cierre_en']) ?? fechaEvento)
        : fechaEvento;

    final territorios = <String, Map<String, dynamic>>{};
    for (final doc in territoriosSnap.docs) {
      final data = doc.data();
      if (const {'removidas', 'estadisticas', 'campanas'}.contains(doc.id)) {
        continue;
      }
      territorios[doc.id] = data;
    }
    if (reanudando) {
      final idsPersistidos =
          (estadoData['territorios_ids'] as List?)?.whereType<String>().toSet();
      if (idsPersistidos != null && idsPersistidos.isNotEmpty) {
        territorios.removeWhere((id, _) => !idsPersistidos.contains(id));
      }
    }
    if (territorios.isEmpty) return;

    final direcciones = <String, Map<String, dynamic>>{
      for (final doc in direccionesSnap.docs) doc.id: doc.data(),
    };
    final progresoCampo = reanudando
        ? null
        : ProgresoTerritorios.calcular(
            territorios: territorios,
            direcciones: direcciones,
            comercial: false,
          );

    if (!reanudando &&
        (progresoCampo == null ||
            progresoCampo.total == 0 ||
            progresoCampo.completadas != progresoCampo.total)) {

      return;
    }

    final idNuevo = db.collection(_coleccionArchivo).doc().id;
    final datosPorTerritorio = <String, Map<String, dynamic>>{};
    for (final entry in territorios.entries) {
      final tipoEntry = (entry.value['tipo'] ?? '').toString().trim().toLowerCase();
      if (tipoEntry == 'base' || tipoEntry == 'comercial') continue;
      final dirsTerritorio = direcciones.entries.where((direccion) {
        return _territorioDe(direccion.value, territorios) == entry.key &&
            ProgresoTerritorios.esDireccionActiva(direccion.value);
      }).toList();
      final completadas = dirsTerritorio
          .where((direccion) =>
              ProgresoTerritorios.estaCompletada(direccion.value))
          .length;
      datosPorTerritorio[entry.key] = {
        'nombre': (entry.value['nombre'] ?? entry.key).toString(),
        'total_direcciones': dirsTerritorio.length,
        'completadas': completadas,
      };
    }

    final progreso = progresoCampo;
    String? cicloId;
    DateTime? inicioCiclo;
    var debeContinuar = reanudando;
    if (reanudando) {
      cicloId = estadoData['ciclo_id']?.toString();
      inicioCiclo = _leerFecha(estadoData['inicio_en']);
    } else {
      await db.runTransaction((transaction) async {
        final actual = await transaction.get(_estadoRef);
        final data = actual.data() ?? const <String, dynamic>{};
        final estado = data['estado']?.toString();
        if (estado == 'cerrando') {
          cicloId = data['ciclo_id']?.toString();
          inicioCiclo = _leerFecha(data['inicio_en']);
          fechaCierreEfectiva = _leerFecha(data['cierre_en']) ?? fechaEvento;
          debeContinuar = cicloId != null && cicloId!.isNotEmpty;
          return;
        }

        final cierreAnterior = _leerFecha(data['cierre_en']);
        if (estado == 'completado' &&
            cierreAnterior != null &&
            !fechaEvento.isAfter(cierreAnterior)) {
          return;
        }

        cicloId = estado == 'en_curso' ? data['ciclo_id']?.toString() : null;
        if (cicloId == null || cicloId!.isEmpty) cicloId = idNuevo;
        inicioCiclo = _leerFecha(data['inicio_en']);
        debeContinuar = true;
        transaction.set(
          db.collection(_coleccionArchivo).doc(cicloId),
          {
            'ciclo_id': cicloId,
            'inicio_en':
                inicioCiclo == null ? null : Timestamp.fromDate(inicioCiclo!),
            'cierre_en': Timestamp.fromDate(fechaCierreEfectiva),
            'territorios': datosPorTerritorio,
            'total_direcciones': progreso?.total,
            'completadas': progreso?.completadas,
            'territorios_ids': territorios.keys.toList(),
            'estado': 'cerrando',
            'creado_en': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        transaction.set(
          _estadoRef,
          {
            'estado': 'cerrando',
            'ciclo_id': cicloId,
            'inicio_en':
                inicioCiclo == null ? null : Timestamp.fromDate(inicioCiclo!),
            'cierre_en': Timestamp.fromDate(fechaEvento),
            'territorios_ids': territorios.keys.toList(),
            'actualizado_en': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      });
    }
    if (!debeContinuar || cicloId == null || cicloId!.isEmpty) return;


    final territorioIds = territorios.keys.where((id) {
      final tipo = (territorios[id]?['tipo'] ?? '').toString().trim().toLowerCase();
      return tipo != 'base' && tipo != 'comercial';
    }).toSet();
    final direccionesCampo = direccionesSnap.docs.where((doc) {
      return _territorioDe(doc.data(), territorios) != null &&
          territorioIds.contains(_territorioDe(doc.data(), territorios)) &&
          ProgresoTerritorios.esDireccionActiva(doc.data());
    });
    await _reiniciarDirecciones(direccionesCampo);

    for (final territorioId in territorioIds) {
      final tarjetasSnap = await db
          .collection('territorios')
          .doc(territorioId)
          .collection('tarjetas')
          .get();
      await _actualizarPorLotes(
        tarjetasSnap.docs.map((doc) => doc.reference),
        _camposTarjetaInicial,
      );
      await db.collection('territorios').doc(territorioId).set(
            _camposTerritorioInicial,
            SetOptions(merge: true),
          );
    }

    final archivo = db.collection(_coleccionArchivo).doc(cicloId);
    final cierre = Timestamp.fromDate(fechaCierreEfectiva);
    await archivo.set({
      'estado': 'completado',
      'reiniciado_en': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _estadoRef.set({
      'estado': 'completado',
      'ciclo_id': cicloId,
      'cierre_en': cierre,
      'completado_en': FieldValue.serverTimestamp(),
      'actualizado_en': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }



  static Future<void> reanudarCierrePendiente() async {
    final snapshot =
        await _estadoRef.get(const GetOptions(source: Source.server));
    if (snapshot.data()?['estado'] != 'cerrando') {
      return;
    }
    await evaluarYCerrarSiCompleto(
      fechaEvento: _leerFecha(snapshot.data()?['cierre_en']) ?? DateTime.now(),
    );
  }

  static Future<EstadoCicloColectivo> cargarEstado() async {
    final snapshot = await _estadoRef.get();
    final data = snapshot.data() ?? const <String, dynamic>{};
    return EstadoCicloColectivo(
      estado: data['estado']?.toString() ?? 'sin_registro',
      inicio: _leerFecha(data['inicio_en']),
      cierre: _leerFecha(data['cierre_en']),
    );
  }

  static Future<List<CicloColectivoTerritorio>> cargarCiclosDelPeriodo({
    required DateTime desde,
    required DateTime hasta,
  }) async {
    final db = FirebaseFirestore.instance;
    final archivos = await db.collection(_coleccionArchivo).get();
    final ahora = DateTime.now();
    final ciclos = archivos.docs.map((doc) {
      final data = doc.data();
      return CicloColectivoTerritorio(
        id: doc.id,
        inicio: _leerFecha(data['inicio_en']),
        cierre: _leerFecha(data['cierre_en']),
        estado: data['estado']?.toString() ?? 'sin_registro',
        totalDirecciones: (data['total_direcciones'] as num?)?.toInt() ?? 0,
        completadas: (data['completadas'] as num?)?.toInt() ?? 0,
      );
    }).where((ciclo) {
      return ciclo.intersectaPeriodo(
        desde: desde,
        hasta: hasta,
        ahora: ahora,
      );
    }).toList();

    final estado = await cargarEstado();
    if (estado.estado == 'en_curso' && estado.inicio != null) {
      final cicloId = (await _estadoRef.get()).data()?['ciclo_id']?.toString();
      if (cicloId != null && !ciclos.any((ciclo) => ciclo.id == cicloId)) {
        final cicloActual = CicloColectivoTerritorio(
          id: cicloId,
          inicio: estado.inicio,
          cierre: null,
          estado: 'en_curso',
          totalDirecciones: 0,
          completadas: 0,
        );
        if (cicloActual.intersectaPeriodo(
          desde: desde,
          hasta: hasta,
          ahora: ahora,
        )) {
          ciclos.add(cicloActual);
        }
      }
    }

    ciclos.sort((a, b) {
      final inicioA = a.inicio ?? a.cierre ?? DateTime(1);
      final inicioB = b.inicio ?? b.cierre ?? DateTime(1);
      return inicioA.compareTo(inicioB);
    });
    return ciclos;
  }

  static Future<void> _actualizarPorLotes(
    Iterable<DocumentReference<Map<String, dynamic>>> referencias,
    Map<String, dynamic> campos,
  ) async {
    final refs = referencias.toList();
    for (var inicio = 0; inicio < refs.length; inicio += _loteMaximo) {
      final fin = (inicio + _loteMaximo).clamp(0, refs.length).toInt();
      final batch = FirebaseFirestore.instance.batch();
      for (final referencia in refs.sublist(inicio, fin)) {
        batch.update(referencia, campos);
      }
      await batch.commit();
    }
  }

  static Future<void> _reiniciarDirecciones(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> documentos,
  ) async {
    final docs = documentos.toList();
    for (var inicio = 0; inicio < docs.length; inicio += _loteMaximo) {
      final fin = (inicio + _loteMaximo).clamp(0, docs.length).toInt();
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in docs.sublist(inicio, fin)) {
        final campos = Map<String, dynamic>.from(_camposDireccionInicial);
        // Conservar las marcas de campaña (`campana_invitacion_*`) para que
        // las estadísticas de campaña no se pierdan en el reinicio de ciclo.
        for (final key in doc.data().keys) {
          if (key.startsWith('campana_invitacion_') ||
              key.startsWith('campana_invitacion_fecha_') ||
              key == 'campana_estado' ||
              key == 'campana_nombre' ||
              key == 'campana_por' ||
              key == 'fecha_campana') {
            campos[key] = doc.data()[key];
          }
        }
        batch.update(doc.reference, campos);
      }
      await batch.commit();
    }
  }

  static Map<String, dynamic> get _camposDireccionInicial => {
        'predicado': false,
        'estado_predicacion': 'pendiente',
        'fecha_predicacion': null,
        'mes_predicacion': null,
        'resultado_predicacion': 'sin_marcar',
        'avance_direccion': 'pendiente',
        'campana_estado': 'no_entregada',
        'fecha_confirmacion': null,
        'resultado_por': null,
        'fecha_campana': null,
        'campana_por': null,
        'fecha_actualizacion': null,
        'perdona_mes': null,
        'prioridad_mes_anterior': false,
        'mes_pendiente': null,
        'asignado_a': null,
        'asignado_en': null,
      };

  static Map<String, dynamic> get _camposTarjetaInicial => {
        'asignado_a': null,
        'asignado_en': null,
        'mes_asignacion': null,
        'programado_para': null,
        'programado_tipo': null,
        'programado_nombre': null,
        'completada': false,
        'fecha_completada': null,
        'enviado_a': null,
        'enviado_nombre': null,
        'enviado_en': null,
        'enviado_on': null,
        'enviado_tipo': null,
        'publicador_email': null,
        'publicador_nombre': null,
        'conductor_email': null,
        'devuelta_por': null,
        'devuelta_en': null,
        'devuelta_auto': false,
        'devuelta_auto_en': null,
        'devuelta_auto_por': null,
        'devuelta_automaticamente': false,
        'tomado_en': null,
        'tomado_por': null,
        'estatus_envio': 'disponible',
        'bloqueado': false,
        'disponible_para_publicadores': true,
        'prioridad_admin': false,
        'mes_prioridad': null,
      };

  static const Map<String, dynamic> _camposTerritorioInicial = {
    'enviado_a': null,
    'enviado_nombre': null,
    'enviado_en': null,
    'enviado_on': null,
    'conductor_email': null,
    'estatus_envio': 'disponible',
    'disponible_para_publicadores': true,
    'programado_para': null,
    'programado_tipo': null,
    'programado_nombre': null,
  };

  static String? _territorioDe(
    Map<String, dynamic> direccion,
    Map<String, Map<String, dynamic>> territorios,
  ) {
    for (final field in const [
      'territorio_id',
      'barrio',
      'territorio_nombre',
    ]) {
      final value = _normalizar(direccion[field]?.toString());
      if (value.isEmpty) continue;
      for (final entry in territorios.entries) {
        final id = _normalizar(entry.key);
        final nombre = _normalizar(entry.value['nombre']?.toString());
        if (value == id || value == nombre) return entry.key;
      }
    }
    return null;
  }

  static String _normalizar(String? value) => (value ?? '')
      .trim()
      .replaceAll('_', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .toUpperCase();

  static DateTime? _leerFecha(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
