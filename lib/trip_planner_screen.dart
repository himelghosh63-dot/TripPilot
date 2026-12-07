
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TripPlannerScreen extends StatefulWidget {
  const TripPlannerScreen({super.key});

  @override
  State<TripPlannerScreen> createState() =>
      _TripPlannerScreenState();
}

class _TripPlannerScreenState extends State<TripPlannerScreen> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final destinationController = TextEditingController();
  final budgetController = TextEditingController();
  final notesController = TextEditingController();

  DateTime? departureDate;
  DateTime? returnDate;

  bool isSaving = false;
  String? editingTripId;

  final user = FirebaseAuth.instance.currentUser;

  CollectionReference get tripsCollection =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .collection('myTrips');

  Future<void> selectDate(bool isDeparture) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isDeparture
          ? departureDate ?? DateTime.now()
          : returnDate ?? departureDate ?? DateTime.now(),
      firstDate: isDeparture
          ? DateTime.now()
          : departureDate ?? DateTime.now(),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    setState(() {
      if (isDeparture) {
        departureDate = picked;

        if (returnDate != null &&
            returnDate!.isBefore(picked)) {
          returnDate = null;
        }
      } else {
        returnDate = picked;
      }
    });
  }

  String formatDate(DateTime? date) {
    if (date == null) return 'Select Date';

    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> saveTrip() async {
    if (!_formKey.currentState!.validate()) return;

    if (departureDate == null || returnDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select both travel dates.'),
        ),
      );
      return;
    }

    setState(() => isSaving = true);

    try {
      final Map<String, dynamic> data = {
        'tripName': nameController.text.trim(),
        'destination': destinationController.text.trim(),
        'budget': double.parse(budgetController.text.trim()),
        'notes': notesController.text.trim(),
        'departureDate': Timestamp.fromDate(departureDate!),
        'returnDate': Timestamp.fromDate(returnDate!),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (editingTripId == null) {
        data['createdAt'] = FieldValue.serverTimestamp();
        await tripsCollection.add(data);
      } else {
        await tripsCollection.doc(editingTripId).update(data);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            editingTripId == null
                ? 'Trip saved successfully!'
                : 'Trip updated successfully!',
          ),
        ),
      );

      clearForm();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving trip: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  void clearForm() {
    nameController.clear();
    destinationController.clear();
    budgetController.clear();
    notesController.clear();

    setState(() {
      departureDate = null;
      returnDate = null;
      editingTripId = null;
    });
  }

  void editTrip(String id, Map<String, dynamic> data) {
    setState(() {
      editingTripId = id;

      nameController.text = data['tripName'] ?? '';
      destinationController.text = data['destination'] ?? '';
      budgetController.text = data['budget']?.toString() ?? '';
      notesController.text = data['notes'] ?? '';

      departureDate =
          (data['departureDate'] as Timestamp?)?.toDate();

      returnDate =
          (data['returnDate'] as Timestamp?)?.toDate();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Edit your trip and press Update Trip.'),
      ),
    );
  }

  Future<void> deleteTrip(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Trip?'),
        content: const Text(
          'Are you sure you want to delete this trip?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await tripsCollection.doc(id).delete();

        if (!mounted) return;

        if (editingTripId == id) {
          clearForm();
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Trip deleted successfully!'),
          ),
        );
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    }
  }

  Widget dateButton(
    String label,
    DateTime? date,
    VoidCallback onTap,
  ) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.calendar_month),
      label: Text('$label: ${formatDate(date)}'),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    destinationController.dispose();
    budgetController.dispose();
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Please login first.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Trip Planner',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      editingTripId == null
                          ? 'Create Your Trip'
                          : 'Edit Your Trip',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Trip Name',
                        prefixIcon: Icon(Icons.luggage),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty
                              ? 'Enter trip name'
                              : null,
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: destinationController,
                      decoration: const InputDecoration(
                        labelText: 'Destination',
                        prefixIcon: Icon(Icons.location_on),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty
                              ? 'Enter destination'
                              : null,
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: budgetController,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Estimated Budget (BDT)',
                        prefixIcon:
                            Icon(Icons.account_balance_wallet),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Enter estimated budget';
                        }

                        final amount = double.tryParse(v.trim());

                        if (amount == null || amount < 0) {
                          return 'Enter a valid budget';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 12),

                    dateButton(
                      'Departure',
                      departureDate,
                      () => selectDate(true),
                    ),

                    dateButton(
                      'Return',
                      returnDate,
                      () => selectDate(false),
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: notesController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Travel Notes',
                        hintText: 'Write your travel plans...',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: isSaving ? null : saveTrip,
                        icon: Icon(
                          editingTripId == null
                              ? Icons.save
                              : Icons.edit,
                        ),
                        label: Text(
                          isSaving
                              ? 'Saving...'
                              : editingTripId == null
                                  ? 'Save Trip'
                                  : 'Update Trip',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.all(15),
                        ),
                      ),
                    ),

                    TextButton(
                      onPressed: clearForm,
                      child: const Text('Clear Form'),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'My Trips',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          StreamBuilder<QuerySnapshot>(
            stream: tripsCollection
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text(
                  'Could not load trips. Check Firestore rules.',
                );
              }

              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              final docs = snapshot.data?.docs ?? [];

              if (docs.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'No trips yet. Create your first trip!',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              return Column(
                children: docs.map((doc) {
                  final data =
                      doc.data() as Map<String, dynamic>;

                  final start =
                      (data['departureDate'] as Timestamp).toDate();

                  final end =
                      (data['returnDate'] as Timestamp).toDate();

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ExpansionTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.flight_takeoff),
                      ),
                      title: Text(
                        data['tripName'] ?? 'My Trip',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        data['destination'] ?? '',
                      ),
                      children: [
                        ListTile(
                          leading: const Icon(Icons.calendar_month),
                          title: Text(
                            '${formatDate(start)} - ${formatDate(end)}',
                          ),
                        ),
                        ListTile(
                          leading: const Icon(
                            Icons.account_balance_wallet,
                          ),
                          title: Text(
                            'Budget: BDT ${data['budget']}',
                          ),
                        ),
                        if ((data['notes'] ?? '')
                            .toString()
                            .isNotEmpty)
                          ListTile(
                            leading: const Icon(Icons.notes),
                            title: Text(data['notes']),
                          ),
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () =>
                                  editTrip(doc.id, data),
                              icon: const Icon(Icons.edit),
                              label: const Text('Edit'),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  deleteTrip(doc.id),
                              icon: const Icon(
                                Icons.delete,
                                color: Colors.red,
                              ),
                              label: const Text(
                                'Delete',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

