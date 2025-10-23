import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'env_loader.dart';
import 'services/tour_repository.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TourApp',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const TourMapPage(),
    );
  }
}

class SetupEnvPage extends StatelessWidget {
  const SetupEnvPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configura tu .env')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('Faltan variables en .env'),
            SizedBox(height: 8),
            Text('Agrega SUPABASE_URL y SUPABASE_ANON_KEY en el archivo .env'),
            SizedBox(height: 8),
            Text('Ejemplo:'),
            SizedBox(height: 8),
            SelectableText(
              'SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co\nSUPABASE_ANON_KEY=YOUR_ANON_PUBLIC_KEY',
            ),
          ],
        ),
      ),
    );
  }
}

class TourMapPage extends StatefulWidget {
  const TourMapPage({super.key});

  @override
  State<TourMapPage> createState() => _TourMapPageState();
}

class _TourMapPageState extends State<TourMapPage> {
  final MapController _mapController = MapController();
  final List<Marker> _markers = [];
  final TourRepository _repo = TourRepository();
  List<Map<String, dynamic>> _places = [];
  bool _loading = true;
  String? _error;
  bool _pickMode = false;

  void _zoomIn() {
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, currentZoom + 1);
  }

  void _zoomOut() {
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, currentZoom - 1);
  }

  void _addPlaceFromCenter() {
    final center = _mapController.camera.center;
    _addPlaceDialog(center);
  }

  @override
  void initState() {
    super.initState();
    _prepareAndLoad();
  }

  Future<void> _prepareAndLoad() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ready = await EnvLoader.ensureInitialized();
    if (!mounted) return;
    if (!ready) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const SetupEnvPage()),
      );
      return;
    }
    await _loadPlaces();
  }

  Future<void> _loadPlaces() async {
    try {
      final data = await _repo.loadPlaces();
      final List<Marker> markers = data.map<Marker>((row) {
        final lat = (row['latitude'] as num).toDouble();
        final lng = (row['longitude'] as num).toDouble();
        final id = row['id'];
        final name = row['name'] as String? ?? 'Lugar';
        final desc = row['description'] as String? ?? '';
        final rating = row['rating'] as num?;
        final photoUrl = row['photo_url'] as String?;
        return Marker(
          point: LatLng(lat, lng),
          width: 40,
          height: 40,
          child: GestureDetector(
            onTap: () {
              _focusOnMarker(LatLng(lat, lng));
              _showPlaceDetails(id, name, desc, rating?.toDouble(), photoUrl);
            },
            child: Tooltip(
              message: '$name${rating != null ? ' ⭐${rating}' : ''}\n$desc',
              child: const Icon(
                Icons.location_on,
                color: Colors.redAccent,
                size: 32,
              ),
            ),
          ),
        );
      }).toList();
      setState(() {
        _places
          ..clear()
          ..addAll(data);
        _markers
          ..clear()
          ..addAll(markers);
        _loading = false;
      });
      if (markers.isNotEmpty) {
        final bounds = LatLngBounds.fromPoints(
          markers.map((m) => m.point).toList(),
        );
        _mapController.fitCamera(
          CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(32)),
        );
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _focusOnMarker(LatLng point) {
    _mapController.move(point, 16);
  }

  Future<void> _openSearch() async {
    final selected = await showSearch<Map<String, dynamic>?>(
      context: context,
      delegate: PlaceSearchDelegate(_places),
    );
    if (selected != null) {
      final lat = (selected['latitude'] as num).toDouble();
      final lng = (selected['longitude'] as num).toDouble();
      final id = selected['id'];
      final name = selected['name'] as String? ?? 'Lugar';
      final desc = selected['description'] as String? ?? '';
      final rating = selected['rating'] as num?;
      final photoUrl = selected['photo_url'] as String?;
      _focusOnMarker(LatLng(lat, lng));
      _showPlaceDetails(id, name, desc, rating?.toDouble(), photoUrl);
    }
  }

  Future<void> _addPlaceDialog(LatLng latLng) async {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final ratingController = TextEditingController();
    final photoUrlController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Agregar lugar'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Lat: ${latLng.latitude.toStringAsFixed(6)}  Lng: ${latLng.longitude.toStringAsFixed(6)}',
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                ),
                TextField(
                  controller: descController,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                ),
                TextField(
                  controller: ratingController,
                  decoration: const InputDecoration(labelText: 'Rating (0-5)'),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: photoUrlController,
                  decoration: const InputDecoration(
                    labelText: 'Foto URL (opcional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                final desc = descController.text.trim();
                final rating = double.tryParse(ratingController.text.trim());
                final photoUrl = photoUrlController.text.trim();
                try {
                  await _repo.addPlace(
                    latitude: latLng.latitude,
                    longitude: latLng.longitude,
                    name: name,
                    description: desc.isEmpty ? null : desc,
                    rating: rating,
                    photoUrl: photoUrl.isEmpty ? null : photoUrl,
                  );
                  if (mounted) {
                    Navigator.pop(context);
                    _loadPlaces();
                  }
                } catch (e) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );
  }

  void _showPlaceDetails(
    Object id,
    String name,
    String desc,
    double? rating,
    String? photoUrl,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: Theme.of(context).textTheme.titleLarge),
              if (rating != null) Text('⭐ ${rating.toStringAsFixed(1)}'),
              const SizedBox(height: 8),
              if (desc.isNotEmpty) Text(desc),
              const SizedBox(height: 12),
              if (photoUrl != null && photoUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    photoUrl,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  label: const Text('Eliminar', style: TextStyle(color: Colors.red)),
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Eliminar lugar'),
                        content: Text('¿Quieres eliminar \"$name\"?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancelar'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Eliminar'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      try {
                        await _repo.deletePlace(id);
                        if (mounted) {
                          Navigator.pop(context); // cerrar la ficha
                          await _loadPlaces();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Lugar eliminado')),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error eliminando: $e')),
                          );
                        }
                      }
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('TourApp – Lugares Turísticos'),
        actions: [
          IconButton(
            onPressed: _prepareAndLoad,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(onPressed: _openSearch, icon: const Icon(Icons.search)),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(
                4.60971,
                -74.08175,
              ), // Bogotá como ejemplo
              initialZoom: 12,
              onTap: (tapPos, latLng) {
                if (_pickMode) {
                  setState(() {
                    _pickMode = false;
                  });
                  _addPlaceDialog(latLng);
                }
              },
              onLongPress: (tapPos, latLng) {
                _addPlaceDialog(latLng);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.tourapp',
              ),
              MarkerLayer(markers: _markers),
            ],
          ),
          if (!_loading)
            const IgnorePointer(
              child: Center(
                child: Icon(
                  Icons.center_focus_strong,
                  color: Color(0x99000000),
                  size: 32,
                ),
              ),
            ),
          if (_loading)
            const Positioned.fill(
              child: IgnorePointer(
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          if (_pickMode)
            Positioned(
              left: 16,
              right: 16,
              top: 16,
              child: Card(
                color: Color(0xFFEDE7F6),
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Toca en el mapa para elegir ubicación',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 96,
            left: 16,
            child: Column(
              children: [
                FloatingActionButton(
                  heroTag: 'zoom_in',
                  mini: true,
                  onPressed: _zoomIn,
                  child: const Icon(Icons.add),
                  tooltip: 'Acercar',
                ),
                const SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'zoom_out',
                  mini: true,
                  onPressed: _zoomOut,
                  child: const Icon(Icons.remove),
                  tooltip: 'Alejar',
                ),
              ],
            ),
          ),
          if (_error != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Card(
                color: Colors.red.shade100,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Error cargando lugares: $_error'),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            onPressed: _addPlaceFromCenter,
            icon: const Icon(Icons.add_location_alt),
            label: const Text('Crear aquí'),
            tooltip: 'Crear en el centro del mapa',
          ),
          const SizedBox(height: 8),
          FloatingActionButton(
            onPressed: () {
              setState(() {
                _pickMode = true;
              });
            },
            tooltip: 'Elegir ubicación tocando el mapa',
            child: const Icon(Icons.place_outlined),
          ),
        ],
      ),
    );
  }
}

class PlaceSearchDelegate extends SearchDelegate<Map<String, dynamic>?> {
  final List<Map<String, dynamic>> places;
  double? minRating;

  PlaceSearchDelegate(this.places);

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      if (minRating != null)
        IconButton(
          icon: const Icon(Icons.filter_alt_off),
          tooltip: 'Quitar filtro de rating',
          onPressed: () {
            minRating = null;
            showSuggestions(context);
          },
        ),
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, null);
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return _buildList(context);
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildList(context);
  }

  Widget _buildList(BuildContext context) {
    final q = query.trim().toLowerCase();

    final filtered = places.where((p) {
      final name = (p['name'] as String? ?? '').toLowerCase();
      final desc = (p['description'] as String? ?? '').toLowerCase();
      final rating = p['rating'] as num?; // puede ser null
      final matchesText = q.isEmpty || name.contains(q) || desc.contains(q);
      final matchesRating =
          minRating == null ||
          (rating != null && rating.toDouble() >= (minRating ?? 0));
      return matchesText && matchesRating;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              const Text('Rating mínimo'),
              Expanded(
                child: Slider(
                  value: (minRating ?? 0),
                  min: 0,
                  max: 5,
                  divisions: 10,
                  label: minRating == null || (minRating ?? 0) == 0
                      ? 'Sin filtro'
                      : (minRating ?? 0).toStringAsFixed(1),
                  onChanged: (v) {
                    minRating = v == 0 ? null : v;
                    showSuggestions(context);
                  },
                ),
              ),
              TextButton(
                onPressed: () {
                  minRating = null;
                  showSuggestions(context);
                },
                child: const Text('Limpiar'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final place = filtered[index];
              return ListTile(
                title: Text(place['name'] ?? 'Sin nombre'),
                subtitle: Text(place['description'] ?? ''),
                trailing: (place['rating'] != null)
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 18),
                          Text(place['rating'].toString()),
                        ],
                      )
                    : null,
                onTap: () {
                  close(context, place);
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
