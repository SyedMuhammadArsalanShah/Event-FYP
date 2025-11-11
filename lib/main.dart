
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_options/firebase_options.dart'; // generate with flutterfire CLI
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:csv/csv.dart';


// ---------------------------
// Entry
// ---------------------------

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize Firebase (make sure you added firebase_options.dart)
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(EventApp());
}

class EventApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Eventify - Book Halls & Marquees',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: Color(0xFF0077CC),
        colorScheme: ColorScheme.light(primary: Color(0xFF0077CC)),
        scaffoldBackgroundColor: Colors.white,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: SplashWrapper(),
    );
  }
}

// ---------------------------
// Splash + Auth persistence
// ---------------------------

class SplashWrapper extends StatefulWidget {
  @override
  _SplashWrapperState createState() => _SplashWrapperState();
}

class _SplashWrapperState extends State<SplashWrapper> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  Future<void> _checkLogin() async {
    // FirebaseAuth keeps persistence by default.
    await Future.delayed(Duration(milliseconds: 800));
    User? u = FirebaseAuth.instance.currentUser;
    setState(() {
      _loading = false;
    });
    if (u != null) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen()));
    } else {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => AuthScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: _loading
            ? CircularProgressIndicator()
            : Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.event, size: 80, color: Theme.of(context).primaryColor),
                SizedBox(height: 12),
                Text('Eventify', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                SizedBox(height: 6),
                Text('Reserve halls, marquees & more', style: TextStyle(color: Colors.grey[700]))
              ]),
      ),
    );
  }
}

// ---------------------------
// Auth Screen (Email/Password)
// ---------------------------

class AuthScreen extends StatefulWidget {
  @override
  _AuthScreenState createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _signup() async {
    setState(() {
      _loading = true; _error = null;
    });
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text);
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen()));
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _login() async {
    setState(() {_loading = true; _error = null;});
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text);
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen()));
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Welcome — Eventify')),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 18),
            TextField(controller: _email, decoration: InputDecoration(labelText: 'Email')),
            SizedBox(height: 12),
            TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: 'Password')),
            SizedBox(height: 18),
            if (_error != null) Text(_error!, style: TextStyle(color: Colors.red)),
            SizedBox(height: 6),
            ElevatedButton(onPressed: _loading ? null : _login, child: _loading ? SizedBox(height:16,width:16,child:CircularProgressIndicator(strokeWidth:2,)) : Text('Login')),
            TextButton(onPressed: _loading ? null : _signup, child: Text('Create account')),
          ],
        ),
      ),
    );
  }
}

// ---------------------------
// Home Screen — List of Venues + booking stream
// ---------------------------

class HomeScreen extends StatelessWidget {
  final _fire = FirebaseFirestore.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Find a venue'),
        actions: [
          IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminScreen())), icon: Icon(Icons.admin_panel_settings)),
          IconButton(onPressed: () async { await FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => AuthScreen())); }, icon: Icon(Icons.logout))
        ],
      ),
      body: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          children: [
            // Search + filter could go here
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _fire.collection('venues').orderBy('name').snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return Center(child: CircularProgressIndicator());
                  final docs = snapshot.data!.docs;
                  if (docs.isEmpty) return Center(child: Text('No venues yet — admin can add from Admin panel'));
                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, i) {
                      final d = docs[i];
                      return VenueCard(doc: d);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VenueCard extends StatelessWidget {
  final QueryDocumentSnapshot doc;
  VenueCard({required this.doc});

  @override
  Widget build(BuildContext context) {
    final data = doc.data() as Map<String, dynamic>;
    final name = data['name'] ?? 'Unnamed';
    final type = data['type'] ?? 'Resort';
    final price = data['price'] ?? 0;
    final id = doc.id;

    return Card(
      margin: EdgeInsets.symmetric(vertical: 8),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: EdgeInsets.all(12),
        title: Text(name, style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('$type • PKR $price'),
        trailing: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('bookings').where('venueId', isEqualTo: id).where('date', isEqualTo: DateTime.now().toIso8601String().substring(0,10)).snapshots(),
          builder: (context, snap) {
            bool reserved = false;
            if (snap.hasData && snap.data!.docs.isNotEmpty) reserved = true;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(reserved ? 'Reserved' : 'Available', style: TextStyle(color: reserved ? Colors.red : Colors.green, fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                ElevatedButton(
                    onPressed: reserved ? null : () => _bookNow(context, id, name, price),
                    child: Text(reserved ? 'Booked' : 'Book'))
              ],
            );
          },
        ),
      ),
    );
  }

  void _bookNow(BuildContext context, String venueId, String venueName, dynamic price) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Please login first')));
      return;
    }
    // Simple booking modal
    final date = DateTime.now().toIso8601String().substring(0,10);
    final id = FirebaseFirestore.instance.collection('bookings').doc().id;
    await FirebaseFirestore.instance.collection('bookings').doc(id).set({
      'id': id,
      'venueId': venueId,
      'venueName': venueName,
      'userId': user.uid,
      'userEmail': user.email,
      'date': date,
      'createdAt': FieldValue.serverTimestamp(),
      'status': 'confirmed'
    });

    // WhatsApp confirmation
    final phone = '+92XXXXXXXXXX'; // admin or your number placeholder
    final msg = Uri.encodeComponent('Hello, I just booked $venueName on $date. My email: ${user.email}');
    final waUrl = Uri.parse('https://wa.me/$phone?text=$msg');
    if (await canLaunchUrl(waUrl)) await launchUrl(waUrl);

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Booked — confirmation sent to WhatsApp')));
  }
}

// ---------------------------
// Admin screen — add venues + import JSON/CSV
// ---------------------------

class AdminScreen extends StatefulWidget {
  @override
  _AdminScreenState createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _fire = FirebaseFirestore.instance;
  final _name = TextEditingController();
  final _price = TextEditingController();
  String _type = 'Resort';
  bool _loading = false;

  Future<void> _addVenue() async {
    setState(() => _loading = true);
    final doc = _fire.collection('venues').doc();
    await doc.set({
      'name': _name.text.trim(),
      'price': int.tryParse(_price.text) ?? 0,
      'type': _type,
      'createdAt': FieldValue.serverTimestamp()
    });
    _name.clear(); _price.clear();
    setState(() => _loading = false);
  }

  Future<void> _importFile() async {
    FilePickerResult? res = await FilePicker.platform.pickFiles(allowMultiple: false);
    if (res == null) return;
    final file = File(res.files.single.path!);
    final ext = res.files.single.extension?.toLowerCase();
    setState(() => _loading = true);
    try {
      final content = await file.readAsString();
      List<Map<String, dynamic>> items = [];
      if (ext == 'json') {
        final parsed = json.decode(content);
        if (parsed is List) items = List<Map<String,dynamic>>.from(parsed);
        else if (parsed is Map && parsed['venues'] is List) items = List<Map<String,dynamic>>.from(parsed['venues']);
      } else if (ext == 'csv') {
        final rows = const CsvToListConverter().convert(content);
        // Expect first row as header
        final headers = rows[0].map((h) => h.toString()).toList();
        for (var i = 1; i < rows.length; i++) {
          final row = rows[i];
          final map = <String,dynamic>{};
          for (var j = 0; j < headers.length; j++) map[headers[j]] = row[j];
          items.add(map);
        }
      }

      // Bulk upload
      final batch = _fire.batch();
      for (var it in items) {
        final doc = _fire.collection('venues').doc();
        batch.set(doc, {
          'name': it['name'] ?? it['Name'] ?? 'Imported Venue',
          'type': it['type'] ?? it['Type'] ?? 'Resort',
          'price': int.tryParse((it['price'] ?? it['Price'] ?? 0).toString()) ?? 0,
          'meta': it,
          'createdAt': FieldValue.serverTimestamp()
        });
      }
      await batch.commit();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported ${items.length} venues')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Import failed: $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Admin Panel')), 
      body: Padding(
        padding: EdgeInsets.all(14),
        child: ListView(
          children: [
            Text('Add Venue', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            TextField(controller: _name, decoration: InputDecoration(labelText: 'Name')),
            SizedBox(height: 8),
            TextField(controller: _price, decoration: InputDecoration(labelText: 'Price')),
            SizedBox(height: 8),
            DropdownButtonFormField<String>(value: _type, items: ['Resort','Corporate Hall','Banquet','Marquee'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(), onChanged: (v)=>setState(()=>_type=v!)),
            SizedBox(height: 10),
            ElevatedButton(onPressed: _loading ? null : _addVenue, child: Text('Add')),
            SizedBox(height: 18),
            Divider(),
            SizedBox(height: 8),
            Text('Import JSON / CSV', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            ElevatedButton(onPressed: _loading ? null : _importFile, child: _loading ? CircularProgressIndicator() : Text('Pick file & import')),
            SizedBox(height: 12),
            Text('Tip: CSV header should include: name, type, price (case-insensitive). JSON may be an array of objects or {"venues": [...] }')
          ],
        ),
      ),
    );
  }
}

