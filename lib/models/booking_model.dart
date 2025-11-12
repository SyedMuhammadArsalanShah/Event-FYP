import 'package:cloud_firestore/cloud_firestore.dart';

class Booking {
  final String id;
  final String venueId;
  final DateTime date;
  final String userEmail;

  Booking({
    required this.id,
    required this.venueId,
    required this.date,
    required this.userEmail,
  });

  factory Booking.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Booking(
      id: doc.id,
      venueId: data['venueId'] ?? '',
      date: (data['date'] as Timestamp).toDate(),
      userEmail: data['userEmail'] ?? '',
    );
  }
}
