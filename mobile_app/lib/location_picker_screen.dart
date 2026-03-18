import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class LocationPickerResult {
  final double latitude;
  final double longitude;
  final String? addressLabel;

  const LocationPickerResult({
    required this.latitude,
    required this.longitude,
    this.addressLabel,
  });
}

class LocationPickerScreen extends StatefulWidget {
  final LatLng? initialLocation;
  final String title;
  final bool locateOnStart;

  const LocationPickerScreen({
    super.key,
    this.initialLocation,
    this.title = "Choisir l’emplacement",
    this.locateOnStart = false,
  });

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  GoogleMapController? _mapController;
  LatLng? _selected;
  String? _addressLabel;
  bool _isResolvingAddress = false;
  bool _isLocatingMe = false;
  Timer? _reverseGeocodeDebounce;

  static const LatLng _defaultCenter = LatLng(33.5731, -7.5898); // Casablanca

  @override
  void initState() {
    super.initState();
    _selected = widget.initialLocation ?? _defaultCenter;
    _resolveAddressDebounced(_selected!);
    if (widget.locateOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _chooseMyPosition();
      });
    }
  }

  @override
  void dispose() {
    _reverseGeocodeDebounce?.cancel();
    super.dispose();
  }

  Future<void> _resolveAddress(LatLng target) async {
    setState(() {
      _isResolvingAddress = true;
    });

    try {
      final placemarks = await placemarkFromCoordinates(
        target.latitude,
        target.longitude,
      );
      final p = placemarks.isNotEmpty ? placemarks.first : null;
      final parts = <String>[
        if ((p?.street ?? '').trim().isNotEmpty) p!.street!.trim(),
        if ((p?.subLocality ?? '').trim().isNotEmpty) p!.subLocality!.trim(),
        if ((p?.locality ?? '').trim().isNotEmpty) p!.locality!.trim(),
        if ((p?.administrativeArea ?? '').trim().isNotEmpty)
          p!.administrativeArea!.trim(),
        if ((p?.country ?? '').trim().isNotEmpty) p!.country!.trim(),
      ];

      if (!mounted) return;
      setState(() {
        _addressLabel = parts.isEmpty ? null : parts.join(', ');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _addressLabel = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isResolvingAddress = false;
        });
      }
    }
  }

  void _resolveAddressDebounced(LatLng target) {
    _reverseGeocodeDebounce?.cancel();
    _reverseGeocodeDebounce = Timer(const Duration(milliseconds: 450), () {
      _resolveAddress(target);
    });
  }

  Future<void> _animateTo(LatLng target, {double zoom = 16}) async {
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: target, zoom: zoom),
      ),
    );
  }

  Future<void> _chooseMyPosition() async {
    setState(() => _isLocatingMe = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Activez le service de localisation pour continuer."),
          ),
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Permission de localisation refusée."),
          ),
        );
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final target = LatLng(pos.latitude, pos.longitude);

      if (!mounted) return;
      setState(() {
        _selected = target;
      });
      await _animateTo(target);
      _resolveAddressDebounced(target);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible d’obtenir la position.")),
      );
    } finally {
      if (mounted) {
        setState(() => _isLocatingMe = false);
      }
    }
  }

  void _confirm() {
    final s = _selected;
    if (s == null) return;
    Navigator.of(context).pop(
      LocationPickerResult(
        latitude: s.latitude,
        longitude: s.longitude,
        addressLabel: _addressLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected ?? _defaultCenter;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: _confirm,
            child: const Text(
              "Valider",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: selected,
              zoom: 14,
            ),
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            onMapCreated: (c) => _mapController = c,
            onTap: (pos) {
              setState(() => _selected = pos);
              _resolveAddressDebounced(pos);
            },
            markers: {
              Marker(
                markerId: const MarkerId("selected"),
                position: selected,
              ),
            },
          ),
          Positioned(
            right: 16,
            bottom: 140,
            child: FloatingActionButton(
              heroTag: "locateMe",
              onPressed: _isLocatingMe ? null : _chooseMyPosition,
              child: _isLocatingMe
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.place, color: Colors.redAccent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            "Emplacement sélectionné",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          if (_isResolvingAddress)
                            const Text("Recherche de l’adresse…")
                          else
                            Text(
                              _addressLabel ??
                                  "${selected.latitude.toStringAsFixed(5)}, ${selected.longitude.toStringAsFixed(5)}",
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _confirm,
                      child: const Text("Valider"),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

