import 'package:supabase_flutter/supabase_flutter.dart';

class TourRepository {
  // Accede perezosamente al cliente, asegurando que EnvLoader ya lo inicializó.
  SupabaseClient get _client => Supabase.instance.client;

  Future<List<Map<String, dynamic>>> loadPlaces() async {
    final data = await _client
        .from('places')
        .select('id, name, description, rating, latitude, longitude, created_at, photo_url');
    
    final places = (data as List).cast<Map<String, dynamic>>();
    
    // Si no hay datos, agregar algunos lugares de ejemplo
    if (places.isEmpty) {
      await _initializeSampleData();
      // Volver a cargar después de agregar datos de ejemplo
      final newData = await _client
          .from('places')
          .select('id, name, description, rating, latitude, longitude, created_at, photo_url');
      return (newData as List).cast<Map<String, dynamic>>();
    }
    
    return places;
  }

  Future<void> _initializeSampleData() async {
    final samplePlaces = [
      {
        'name': 'Plaza de Bolívar',
        'description': 'Plaza principal de Bogotá, corazón histórico de la ciudad',
        'rating': 4.5,
        'latitude': 4.5981,
        'longitude': -74.0758,
      },
      {
        'name': 'Monserrate',
        'description': 'Cerro emblemático con vista panorámica de Bogotá',
        'rating': 4.8,
        'latitude': 4.6056,
        'longitude': -74.0547,
      },
      {
        'name': 'Museo del Oro',
        'description': 'Museo con la colección de orfebrería prehispánica más importante del mundo',
        'rating': 4.7,
        'latitude': 4.6017,
        'longitude': -74.0723,
      },
      {
        'name': 'La Candelaria',
        'description': 'Barrio histórico colonial con arquitectura tradicional',
        'rating': 4.3,
        'latitude': 4.5979,
        'longitude': -74.0765,
      },
      {
        'name': 'Parque Simón Bolívar',
        'description': 'El parque urbano más grande de Bogotá, ideal para actividades al aire libre',
        'rating': 4.4,
        'latitude': 4.6570,
        'longitude': -74.0927,
      },
    ];

    for (final place in samplePlaces) {
      await _client.from('places').insert(place);
    }
  }

  Future<void> addPlace({
    required double latitude,
    required double longitude,
    required String name,
    String? description,
    double? rating,
    String? photoUrl,
  }) async {
    await _client.from('places').insert({
      'name': name,
      'description': description,
      'rating': rating,
      'latitude': latitude,
      'longitude': longitude,
      'photo_url': photoUrl,
    });
  }

  Future<void> deletePlace(Object id) async {
    await _client.from('places').delete().eq('id', id);
  }
}