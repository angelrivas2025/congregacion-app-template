/// Configuración de identidad de la congregación.
///
/// PLANTILLA: reemplaza los valores PLACEHOLDER con los de la nueva
/// congregación. Este es el ÚNICO archivo de identidad que debe editarse
/// para adaptar la app; no toques servicios ni lógica de negocio.
class CongregacionConfig {
  CongregacionConfig._();

  /// Nombre visible de la congregación (app title, PDFs, notificaciones).
  static const String nombre = 'PLACEHOLDER_CONGREGACION';

  /// Slug para paquete Android/iOS (sin espacios ni acentos).
  /// Ej: 'congregacion_ejemplo'
  static const String slug = 'PLACEHOLDER_SLUG';

  /// Package name completo.
  /// Ej: 'com.congregacion.PLACEHOLDER_SLUG'
  static const String packageName = 'com.congregacion.PLACEHOLDER_SLUG';

  /// Coordenadas iniciales del mapa (lat, lng).
  static const double latInicial = 0.0;
  static const double lngInicial = 0.0;

  /// Bounding box para geocodificación/Mapbox (min_lng, min_lat, max_lng, max_lat).
  static const List<double> bboxMapbox = [0.0, 0.0, 0.0, 0.0];

  /// Ciudad/estado/país usados en prompts y geocodificación.
  static const String ciudad = 'PLACEHOLDER_CIUDAD';
  static const String estado = 'PLACEHOLDER_ESTADO';
  static const String pais = 'PLACEHOLDER_PAIS';

  /// Región para POI (Mapbox).
  static const String regionPoi = 'PLACEHOLDER_REGION';
}