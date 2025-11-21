import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as latlong;
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catatan_model.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: MapScreen());
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final List<CatatanModel> _savedNotes = [];
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // simpan data ke storage
  Future<void> _saveData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    List<String> encodeList = _savedNotes.map((e) {
      return jsonEncode({
        "lat": e.position.latitude,
        "lng": e.position.longitude,
        "note": e.note,
        "address": e.address,
        "type": e.type,
      });
    }).toList();

    await prefs.setStringList("markers", encodeList);
  }

  // load data dari storage
  Future<void> _loadData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? data = prefs.getStringList("markers");

    if (data == null) return;

    setState(() {
      for (var item in data) {
        final d = jsonDecode(item);
        _savedNotes.add(
          CatatanModel(
            position: latlong.LatLng(d["lat"], d["lng"]),
            note: d["note"],
            address: d["address"],
            type: d["type"],
          ),
        );
      }
    });
  }

  // Fungsi ke lokasi sekarang
  Future<void> _findMyLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Position position = await Geolocator.getCurrentPosition();

    _mapController.move(
      latlong.LatLng(position.latitude, position.longitude),
      15.0,
    );
  }

  // Long Press di Peta
  void _handleLongPress(TapPosition _, latlong.LatLng point) async {
    List<Placemark> placemarks = await placemarkFromCoordinates(
      point.latitude,
      point.longitude,
    );
    String address = placemarks.first.street ?? "Alamat tidak dikenal";

    TextEditingController c = TextEditingController();
    String type = "Rumah";

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text("Tambah Catatan"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: c,
                decoration: const InputDecoration(
                  hintText: "Tulis catatan...",
                ),
              ),
              const SizedBox(height: 10),
              DropdownButton<String>(
                value: type,
                items: const [
                  DropdownMenuItem(value: "Rumah", child: Text("Rumah")),
                  DropdownMenuItem(value: "Toko", child: Text("Toko")),
                  DropdownMenuItem(value: "Kantor", child: Text("Kantor")),
                ],
                onChanged: (v) => setDialog(() => type = v!),
              )
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Batal")),
            TextButton(
              onPressed: () {
                setState(() {
                  _savedNotes.add(
                    CatatanModel(
                      position: point,
                      note: c.text.isEmpty ? "Catatan Baru" : c.text,
                      address: address,
                      type: type,
                    ),
                  );
                });
                _saveData();
                Navigator.pop(context);
              },
              child: const Text("Simpan"),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForType(String t) {
    if (t == "Rumah") return Icons.home;
    if (t == "Toko") return Icons.store;
    return Icons.business;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Geo-Catatan")),
      body: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: const latlong.LatLng(-6.2, 106.8),
          initialZoom: 13.0,
          onLongPress: _handleLongPress,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          ),

          // marker dengan long press untuk hapus
          MarkerLayer(
            markers: _savedNotes.map((n) {
              return Marker(
                point: n.position,
                child: GestureDetector(
                  onLongPress: () {
                    showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text("Hapus Catatan?"),
                        content: Text(n.note),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text("Batal")),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _savedNotes.remove(n);
                              });
                              _saveData();
                              Navigator.pop(context);
                            },
                            child: const Text("Hapus"),
                          )
                        ],
                      ),
                    );
                  },
                  child: Column(
                    children: [
                      Icon(
                        _iconForType(n.type),
                        color: Colors.red,
                        size: 38,
                      ),
                      Text(
                        n.note,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _findMyLocation,
        child: const Icon(Icons.my_location),
      ),
    );
  }
}
