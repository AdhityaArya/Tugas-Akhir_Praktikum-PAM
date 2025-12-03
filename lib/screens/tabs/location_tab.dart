// lib/screens/tabs/location_tab.dart

import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:hive_flutter/hive_flutter.dart';
import '../../models/cart_item_model.dart';

// ==========================================================
// FUNGSI TOP-LEVEL: TAMBAH KE KERANJANG
// ==========================================================
void addToCart(BuildContext context, String username, String ticketId,
    String ticketName, double price, int quantity) async {
  // Gunakan harga dasar dalam USD
  double finalPricePerTicket = price <= 0.0 ? 1.0 : price; // Minimal $1 USD

  final cartBox = Hive.box<CartItemModel>('cart');

  // Cari item yang sama berdasarkan ticketId dan username
  final CartItemModel? existingItem =
      cartBox.values.cast<CartItemModel?>().firstWhere(
            (item) =>
                item != null &&
                item.ticketId == ticketId &&
                item.username == username,
            orElse: () => null,
          );

  if (existingItem != null) {
    existingItem.quantity += quantity;
    await existingItem.save();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Jumlah tiket untuk $ticketName diperbarui di keranjang!')),
      );
    }
  } else {
    final newItem = CartItemModel(
      username: username,
      ticketId: ticketId,
      ticketName: ticketName,
      pricePerTicket: finalPricePerTicket,
      quantity: quantity,
      addedDate: DateTime.now(),
    );
    await cartBox.add(newItem);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('1 Tiket $ticketName berhasil ditambahkan ke keranjang!')),
      );
    }
  }
}

// ==========================================================
// LOCATIONS TAB CLASS
// ==========================================================
class LocationsTab extends StatefulWidget {
  final String username;
  const LocationsTab({super.key, required this.username});

  @override
  State<LocationsTab> createState() => _LocationsTabState();
}

class _LocationsTabState extends State<LocationsTab> {
  List<Map<String, dynamic>> _observatoryData = [];
  final MapController _mapController = MapController();
  List<Marker> _markers = [];
  Map<String, dynamic>? _selectedObservatory;
  LatLng? _currentLocationMarker;
  bool _isLoadingLocation = false;
  String? _currentAddress;
  String? _closestObservatoryName;

  @override
  void initState() {
    super.initState();
    _loadObservatoryData();
  }

  Future<void> _loadObservatoryData() async {
    try {
      final String jsonString =
          await rootBundle.loadString('assets/observatories.json');
      final List<dynamic> jsonList = json.decode(jsonString);
      if (mounted) {
        setState(() {
          _observatoryData =
              jsonList.map((e) => e as Map<String, dynamic>).toList();
        });
      }
    } catch (e) {
      print("Error memuat observatories.json: $e");
    }
  }

  void _processObservatoryData(LatLng userLocation) {
    try {
      List<Marker> newMarkers = [];
      List<Map<String, dynamic>> sortedData = List.from(_observatoryData);

      for (var observatory in sortedData) {
        final double lat = (observatory['latitude'] as num?)?.toDouble() ?? 0.0;
        final double lng =
            (observatory['longitude'] as num?)?.toDouble() ?? 0.0;
        double distance = Geolocator.distanceBetween(
          userLocation.latitude,
          userLocation.longitude,
          lat,
          lng,
        );
        observatory['distanceInMeters'] = distance;
      }

      sortedData.sort((a, b) => (a['distanceInMeters'] as double)
          .compareTo(b['distanceInMeters'] as double));

      for (var observatory in sortedData) {
        final double lat = (observatory['latitude'] as num?)?.toDouble() ?? 0.0;
        final double lng =
            (observatory['longitude'] as num?)?.toDouble() ?? 0.0;
        final LatLng point = LatLng(lat, lng);
        newMarkers.add(
          Marker(
            point: point,
            width: 80.0,
            height: 80.0,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedObservatory = observatory;
                  _mapController.move(point, 13.0);
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child:
                    const Icon(Icons.location_pin, color: Colors.red, size: 40),
              ),
            ),
          ),
        );
      }

      setState(() {
        _markers = newMarkers;
        if (sortedData.isNotEmpty) {
          _selectedObservatory = sortedData[0];
          _closestObservatoryName = sortedData[0]['name'] as String?;
        }
      });
    } catch (e) {
      print("Error processing data: $e");
    }
  }

  Future<void> _getCurrentLocationAndMoveMap() async {
    if (_observatoryData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Data observatorium sedang dimuat, silakan coba sesaat lagi.')),
      );
      return;
    }

    setState(() {
      _isLoadingLocation = true;
      _currentAddress = null;
    });

    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _isLoadingLocation = false;
      });
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _isLoadingLocation = false;
        });
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _isLoadingLocation = false;
      });
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      final currentLatLng = LatLng(position.latitude, position.longitude);

      String addressString = "Tidak dapat menemukan alamat";
      try {
        List<geocoding.Placemark> placemarks =
            await geocoding.placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );

        geocoding.Placemark place = placemarks[0];
        addressString = [
          place.street,
          place.subLocality,
          place.locality,
          place.administrativeArea,
          place.postalCode,
          place.country
        ].where((s) => s != null && s.isNotEmpty).join(', ');
      } catch (e) {
        print("Error reverse geocoding: $e");
      }

      _mapController.move(currentLatLng, 15.0);

      setState(() {
        _currentLocationMarker = currentLatLng;
        _isLoadingLocation = false;
        _currentAddress = addressString;
      });

      _processObservatoryData(currentLatLng);
    } catch (e) {
      print("Location error: $e");
      setState(() {
        _isLoadingLocation = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    List<Marker> allMarkers = List.from(_markers);
    if (_currentLocationMarker != null) {
      allMarkers.add(Marker(
        point: _currentLocationMarker!,
        width: 80.0,
        height: 80.0,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.my_location, color: Colors.blue, size: 30),
        ),
      ));
    }

    return Column(
      children: [
        Expanded(
          flex: 2,
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                    initialCenter: const LatLng(-2.5489, 118.0149),
                    initialZoom: 4.0,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onTap: (_, __) {
                      setState(() {
                        _selectedObservatory = null;
                      });
                    }),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.astroview',
                  ),
                  MarkerLayer(markers: allMarkers),
                ],
              ),
              Positioned(
                bottom: 16.0,
                right: 16.0,
                child: Column(
                  children: [
                    _buildMapButton(
                      icon: Icons.add,
                      heroTag: 'zoom_in',
                      onPressed: () {
                        double z = _mapController.camera.zoom;
                        _mapController.move(_mapController.camera.center,
                            (z + 1.0).clamp(3.0, 18.0));
                      },
                    ),
                    const SizedBox(height: 8),
                    _buildMapButton(
                      icon: Icons.remove,
                      heroTag: 'zoom_out',
                      onPressed: () {
                        double z = _mapController.camera.zoom;
                        _mapController.move(_mapController.camera.center,
                            (z - 1.0).clamp(3.0, 18.0));
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildMapButton(
                      icon: _isLoadingLocation
                          ? Icons.hourglass_top_rounded
                          : Icons.my_location,
                      heroTag: 'my_location',
                      onPressed: _isLoadingLocation
                          ? null
                          : _getCurrentLocationAndMoveMap,
                      isLarge: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: (_selectedObservatory == null && _currentAddress != null)
                ? _buildJustLocationCard()
                : (_selectedObservatory != null)
                    ? _buildObservatoryDetailCard(_selectedObservatory!)
                    : Container(
                        key: const ValueKey('no_selection'),
                        color: Colors.grey[850],
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.touch_app,
                                  size: 48, color: Colors.grey[600]),
                              const SizedBox(height: 16),
                              Text(
                                  _currentLocationMarker == null
                                      ? 'Tekan tombol Lokasi Saya untuk memulai'
                                      : 'Tap marker di peta untuk melihat detail',
                                  style: TextStyle(
                                      fontSize: 16, color: Colors.grey[500])),
                            ],
                          ),
                        ),
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildMapButton({
    required IconData icon,
    required String heroTag,
    required VoidCallback? onPressed,
    bool isLarge = false,
  }) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(isLarge ? 16 : 12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(isLarge ? 16 : 12),
        child: Container(
          width: isLarge ? 56 : 40,
          height: isLarge ? 56 : 40,
          decoration: BoxDecoration(
            color: onPressed == null ? Colors.grey[400] : Colors.white,
            borderRadius: BorderRadius.circular(isLarge ? 16 : 12),
          ),
          child: icon == Icons.hourglass_top_rounded
              ? SizedBox(
                  width: isLarge ? 24 : 16,
                  height: isLarge ? 24 : 16,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Colors.blue[700],
                    ),
                  ),
                )
              : Icon(icon, color: Colors.blue[700], size: isLarge ? 28 : 20),
        ),
      ),
    );
  }

  Widget _buildObservatoryDetailCard(Map<String, dynamic> observatory) {
    String name = observatory['name'] ?? 'Nama Tidak Diketahui';
    String description = observatory['description'] ?? 'Tidak ada deskripsi.';

    double ticketPriceUsd =
        (observatory['ticket_price_usd'] as num?)?.toDouble() ?? 0.0;
    String ticketId = name;

    final double lat = (observatory['latitude'] as num?)?.toDouble() ?? 0.0;
    final double lng = (observatory['longitude'] as num?)?.toDouble() ?? 0.0;

    return Container(
      key: ValueKey(name),
      width: double.infinity,
      color: Colors.grey[850],
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_currentAddress != null)
              _buildCurrentLocationInfo(_currentAddress!),
            if (_currentAddress != null) const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey[900],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.location_city,
                          color: Colors.blue[400], size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(name,
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[300])),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(description,
                      style: TextStyle(
                          fontSize: 15, color: Colors.grey[300], height: 1.5)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (observatory['name'] == _closestObservatoryName)
              OutlinedButton.icon(
                icon: const Icon(Icons.location_searching_rounded),
                label: const Text('Menuju Lokasi Ini'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.indigoAccent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  final point = LatLng(lat, lng);
                  _mapController.move(point, 13);
                },
              ),
            const SizedBox(height: 20),
            if (observatory.containsKey('distanceInMeters'))
              _buildDistanceInfo(observatory['distanceInMeters']),
            const SizedBox(height: 20),
            _buildCurrencyConverter(context, ticketPriceUsd),

            // TOMBOL TAMBAH KE KERANJANG
            const SizedBox(height: 20),
            ElevatedButton.icon(
              icon: const Icon(Icons.shopping_cart, color: Colors.white),
              label: const Text('Tambah 1 Tiket ke Keranjang'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.pink,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                addToCart(
                  context,
                  widget.username,
                  ticketId,
                  name,
                  ticketPriceUsd,
                  1,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJustLocationCard() {
    return Container(
      key: const ValueKey('location_only'),
      width: double.infinity,
      color: Colors.grey[850],
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_currentAddress != null)
              _buildCurrentLocationInfo(_currentAddress!),
            const SizedBox(height: 20),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  'Tap marker merah di peta untuk detail observatorium',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[400], fontSize: 15),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentLocationInfo(String address) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.location_pin, color: Colors.green[400], size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lokasi Anda Saat Ini:',
                  style: TextStyle(fontSize: 15, color: Colors.grey[300]),
                ),
                const SizedBox(height: 4),
                Text(
                  address,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDistanceInfo(double distanceInMeters) {
    final double distanceInKm = distanceInMeters / 1000.0;
    final distanceFormat = NumberFormat.decimalPattern('id_ID');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.drive_eta_rounded, color: Colors.blue[400], size: 20),
          const SizedBox(width: 12),
          Text(
            'Jarak dari Lokasi Anda:',
            style: TextStyle(fontSize: 15, color: Colors.grey[300]),
          ),
          const Spacer(),
          Text(
            '${distanceFormat.format(distanceInKm)} km',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrencyConverter(BuildContext context, double priceUsd) {
    const idrRate = 16500.0;
    const eurRate = 0.92;
    const jpyRate = 155.0;
    final formatIDR =
        NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    final formatUSD = NumberFormat.currency(locale: 'en_US', symbol: '\$');
    final formatEUR = NumberFormat.currency(locale: 'de_DE', symbol: '€');
    final formatJPY =
        NumberFormat.currency(locale: 'ja_JP', symbol: '¥', decimalDigits: 0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.attach_money, color: Colors.green[400], size: 20),
              const SizedBox(width: 8),
              Text(
                'Biaya Tiket',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.green[300]),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Divider(height: 24, color: Colors.grey),
          _buildCurrencyRow('🇺🇸', 'USD', formatUSD.format(priceUsd)),
          _buildCurrencyRow(
              '🇮🇩', 'IDR', formatIDR.format(priceUsd * idrRate)),
          _buildCurrencyRow(
              '🇪🇺', 'EUR', formatEUR.format(priceUsd * eurRate)),
          _buildCurrencyRow(
              '🇯🇵', 'JPY', formatJPY.format(priceUsd * jpyRate)),
        ],
      ),
    );
  }

  Widget _buildCurrencyRow(String flag, String currency, String amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(flag, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          SizedBox(
            width: 40,
            child: Text(currency,
                style: TextStyle(fontSize: 15, color: Colors.grey[300])),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(amount,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
