import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:geolocator/geolocator.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Presensi GPS Prototype',
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _nimController = TextEditingController(text: '20230801001');
  final TextEditingController _passController = TextEditingController(text: 'password123');
  bool _isLoading = false;

  // ⚠️ GANTI DENGAN IP LOCAL LAPTOP BAPAK (Cek lewat cmd: ipconfig)
  final String _baseUrl = 'https://aplikasim.wedeh.my.id'; 

  Future<void> _handleLogin() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'nim': _nimController.text,
          'password': _passController.text,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        // Jika login sukses, pindah ke halaman absensi bawa data NIM & Nama
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => AbsenScreen(nim: _nimController.text, nama: data['nama'], baseUrl: _baseUrl),
            ),
          );
        }
      } else {
        _showSnackBar(data['message'] ?? 'Login Gagal', isError: true);
      }
    } catch (e) {
      _showSnackBar('Gagal terhubung ke server backend: $e', isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: isError ? Colors.red : Colors.green),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login Mahasiswa')),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.location_on, size: 80, color: Colors.blue),
            const SizedBox(height: 20),
            TextField(controller: _nimController, decoration: const InputDecoration(labelText: 'NIM', border: OutlineInputBorder())),
            const SizedBox(height: 15),
            TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
            const SizedBox(height: 25),
            _isLoading 
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    onPressed: _handleLogin, 
                    child: const Text('LOGIN'),
                  ),
          ],
        ),
      ),
    );
  }
}

class AbsenScreen extends StatefulWidget {
  final String nim;
  final String nama;
  final String baseUrl;
  const AbsenScreen({super.key, required this.nim, required this.nama, required this.baseUrl});

  @override
  State<AbsenScreen> createState() => _AbsenScreenState();
}

class _AbsenScreenState extends State<AbsenScreen> {
  String _lokasiStatus = "Koordinat belum diambil";
  double? _lat;
  double? _lon;
  bool _isGettingLocation = false;
  bool _isSubmitting = false;

  Future<void> _ambilLokasiSertaGPS() async {
    setState(() {
      _isGettingLocation = true;
      _lokasiStatus = "Sedang mengambil koordinat GPS...";
    });

    try {
      // Periksa apakah layanan lokasi aktif di HP
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _lokasiStatus = "Layanan lokasi/GPS di HP nonaktif.");
        return;
      }

      // Cek dan minta izin lokasi ke user HP
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() => _lokasiStatus = "Izin akses lokasi ditolak.");
          return;
        }
      }

      // Ambil posisi koordinat terkini HP
      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      setState(() {
        _lat = position.latitude;
        _lon = position.longitude;
        _lokasiStatus = "Lat: $_lat\nLon: $_lon";
      });
    } catch (e) {
      setState(() => _lokasiStatus = "Error mengambil lokasi: $e");
    } finally {
      setState(() => _isGettingLocation = false);
    }
  }

  Future<void> _kirimAbsensi() async {
    if (_lat == null || _lon == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Silakan ambil lokasi GPS terlebih dahulu!')));
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final response = await http.post(
        Uri.parse('${widget.baseUrl}/api/absensi'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'nim': widget.nim,
          'latitude': _lat,
          'longitude': _lon,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        _showDialogHasil("Absensi Sukses 🎉", data['message']);
      } else {
        _showDialogHasil("Absensi Gagal ❌", data['message'], isSuccess: false);
      }
    } catch (e) {
      _showDialogHasil("Error Koneksi", "Gagal mengirim data ke backend: $e", isSuccess: false);
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _showDialogHasil(String title, String message, {bool isSuccess = true}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: TextStyle(color: isSuccess ? Colors.green : Colors.red)),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menu Absensi GPS'), actions: [
        IconButton(icon: const Icon(Icons.logout), onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen())))
      ]),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(15.0),
                child: Column(
                  children: [
                    Text('Selamat Datang,', style: TextStyle(fontSize: 16, color: Colors.blue.shade900)),
                    Text(widget.nama, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.blue.shade900)),
                    Text('NIM: ${widget.nim}', style: const TextStyle(fontSize: 14, color: Colors.grey)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 30),
            const Text('Koordinat GPS Anda:', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text(_lokasiStatus, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'monospace', color: Colors.blueGrey)),
            const SizedBox(height: 20),
            _isGettingLocation 
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton.icon(onPressed: _ambilLokasiSertaGPS, icon: const Icon(Icons.my_location), label: const Text('AMBIL LOKASI GPS HP')),
            const Divider(height: 50),
            _isSubmitting 
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
                    onPressed: _kirimAbsensi, 
                    icon: const Icon(Icons.cloud_upload), 
                    label: const Text('KIRIM DATA ABSENSI KE SERVER'),
                  ),
          ],
        ),
      ),
    );
  }
}