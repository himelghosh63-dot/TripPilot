
import 'auth_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'place_details_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'community_screen.dart';
import 'ml_prediction_screen.dart';
import 'ai_chat_screen.dart';
import 'trip_planner_screen.dart';
import 'report_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') {
      rethrow;
    }
  }

  runApp(const TripPilotApp());
}

class TripPilotApp extends StatelessWidget {
  const TripPilotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TripPilot',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
        ),
        useMaterial3: true,
      ),
      home: const AuthScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController searchController =
      TextEditingController();

  final String apiUrl =
      'http://10.0.2.2:3000/api/places';

  List<Map<String, dynamic>> places = [];

  bool isLoading = false;
  int _selectedIndex = 0;
  String? errorMessage;

  int currentPage = 1;
  int totalPages = 1;
  int totalPlaces = 0;

  String selectedDistrict = 'All Districts';
  String selectedCategory = 'All Categories';

  DateTime? departureDate;
  DateTime? returnDate;

  Map<String, int> userRatings = {};
  Timer? searchDebounce;

  @override
  void initState() {
    super.initState();
    fetchPlaces();
    loadUserData();
  }

  Future<void> loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    try {
      final userRef =
          FirebaseFirestore.instance.collection('users').doc(user.uid);

      final ratingsSnapshot =
          await userRef.collection('ratings').get();

      Map<String, int> savedRatings = {};

      for (var doc in ratingsSnapshot.docs) {
        final data = doc.data();

        if (data['placeName'] != null && data['rating'] != null) {
          savedRatings[data['placeName']] = data['rating'];
        }
      }

      final tripDoc =
          await userRef.collection('tripPlans').doc('current').get();

      DateTime? savedDepartureDate;
      DateTime? savedReturnDate;

      if (tripDoc.exists) {
        final data = tripDoc.data()!;

        if (data['departureDate'] != null) {
          savedDepartureDate =
              DateTime.tryParse(data['departureDate']);
        }

        if (data['returnDate'] != null) {
          savedReturnDate =
              DateTime.tryParse(data['returnDate']);
        }
      }

      if (!mounted) return;

      setState(() {
        userRatings = savedRatings;
        departureDate = savedDepartureDate;
        returnDate = savedReturnDate;
      });
    } catch (e) {
      debugPrint('Error loading user data: $e');
    }
  }

  Future<void> fetchPlaces({int page = 1}) async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final uri = Uri.parse(apiUrl).replace(
        queryParameters: {
          'page': page.toString(),
          'limit': '5',
          if (selectedDistrict != 'All Districts')
            'district': selectedDistrict,
          if (selectedCategory != 'All Categories')
            'category': selectedCategory,
          if (searchController.text.trim().isNotEmpty)
            'search': searchController.text.trim(),
        },
      );

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);

        if (result['success'] != true) {
          throw Exception('API request was unsuccessful.');
        }

        final List<dynamic> data = result['data'];

        if (!mounted) return;

        setState(() {
          places = data
              .map((item) => Map<String, dynamic>.from(item))
              .toList();

          currentPage = result['page'];
          totalPages = result['totalPages'];
          totalPlaces = result['totalPlaces'];
        });
      } else {
        throw Exception(
          'Server returned status ${response.statusCode}',
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage =
            'Could not load places. Check your API server.';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> selectDepartureDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: departureDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
      helpText: 'Select Departure Date',
    );

    if (pickedDate != null) {
      setState(() {
        departureDate = pickedDate;

        if (returnDate != null &&
            returnDate!.isBefore(pickedDate)) {
          returnDate = null;
        }
      });

      await saveTripDates();
    }
  }

  Future<void> selectReturnDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: returnDate ??
          departureDate ??
          DateTime.now(),
      firstDate: departureDate ?? DateTime.now(),
      lastDate: DateTime(2100),
      helpText: 'Select Return Date',
    );

    if (pickedDate != null) {
      setState(() {
        returnDate = pickedDate;
      });

      await saveTripDates();
    }
  }

  Future<void> saveTripDates() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('tripPlans')
          .doc('current')
          .set({
        'departureDate': departureDate?.toIso8601String(),
        'returnDate': returnDate?.toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error saving trip dates: $e');
    }
  }

  Widget buildRating(String placeName) {
    final rating = userRatings[placeName] ?? 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Rate: '),

        ...List.generate(5, (index) {
          return GestureDetector(
            onTap: () async {
              final rating = index + 1;

              setState(() {
                userRatings[placeName] = rating;
              });

              final user = FirebaseAuth.instance.currentUser;

              if (user == null) return;

              try {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .collection('ratings')
                    .doc(placeName)
                    .set({
                  'placeName': placeName,
                  'rating': rating,
                  'updatedAt': FieldValue.serverTimestamp(),
                });
              } catch (e) {
                debugPrint('Error saving rating: $e');
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Icon(
                Icons.star,
                size: 28,
                color: index < rating
                    ? Colors.amber
                    : Colors.grey,
              ),
            ),
          );
        }),

        Text('$rating/5'),
      ],
    );
  }

  Future<void> logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout'),
        content: const Text(
          'Are you sure you want to logout?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout != true) return;

    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const AuthScreen(),
      ),
      (route) => false,
    );
  }

  @override
  void dispose() {
    searchDebounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredPlaces = places;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedIndex == 0 ? 'TripPilot' : 'Community',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
  tooltip: 'Reports',
  icon: const Icon(Icons.assessment_outlined),
  onPressed: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportScreen(
          places: places,
          userRatings: userRatings,
          totalPlaces: totalPlaces,
          departureDate: departureDate,
          returnDate: returnDate,
        ),
      ),
    );
  },
),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: logout,
          ),
        ],
      ),

      body: _selectedIndex == 0
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade700,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Explore Chittagong Division',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Discover places and plan your next trip.',
                        style: TextStyle(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

Container(
  margin: const EdgeInsets.only(bottom: 20),
  child: ElevatedButton.icon(
    onPressed: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const AiChatScreen(),
        ),
      );
    },
    icon: const Icon(Icons.smart_toy),
    label: const Text('AI Tourist Assistant'),
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.teal,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.all(16),
    ),
  ),
),


                const Text(
                  'Plan Your Trip',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          onPressed: selectDepartureDate,
                          icon: const Icon(Icons.flight_takeoff),
                          label: Text(
                            departureDate == null
                                ? 'Select Departure Date'
                                : 'Departure: ${departureDate!.day}/${departureDate!.month}/${departureDate!.year}',
                          ),
                        ),

                        const SizedBox(height: 10),

                        OutlinedButton.icon(
                          onPressed: selectReturnDate,
                          icon: const Icon(Icons.flight_land),
                          label: Text(
                            returnDate == null
                                ? 'Select Return Date'
                                : 'Return: ${returnDate!.day}/${returnDate!.month}/${returnDate!.year}',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 22),
                Card(
  child: ListTile(
    leading: const CircleAvatar(
      child: Icon(Icons.auto_awesome),
    ),
    title: const Text('AI Tourist Place Prediction'),
    subtitle: const Text(
      'Identify scenes from your tourist place photos',
    ),
    trailing: const Icon(Icons.arrow_forward_ios),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const MlPredictionScreen(),
        ),
      );
    },
  ),
),

const SizedBox(height: 20),
Card(
  margin: const EdgeInsets.only(bottom: 20),
  child: ListTile(
    leading: const CircleAvatar(
      backgroundColor: Colors.teal,
      child: Icon(
        Icons.flight_takeoff,
        color: Colors.white,
      ),
    ),
    title: const Text(
      'My Trip Planner',
      style: TextStyle(
        fontWeight: FontWeight.bold,
      ),
    ),
    subtitle: const Text(
      'Create and manage your travel plans',
    ),
    trailing: const Icon(Icons.arrow_forward_ios),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const TripPlannerScreen(),
        ),
      );
    },
  ),
),

const SizedBox(height: 12),
                const Text(
                  'Find Your Destination',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                TextField(
                  controller: searchController,
                  onChanged: (_) {
                    searchDebounce?.cancel();

                    searchDebounce = Timer(
                      const Duration(milliseconds: 500),
                      () {
                        fetchPlaces(page: 1);
                      },
                    );
                  },
                  decoration: InputDecoration(
                    hintText: 'Search tourist spots...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  initialValue: selectedDistrict,
                  decoration: const InputDecoration(
                    labelText: 'Select District',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    'All Districts',
                    'Chattogram',
                    "Cox's Bazar",
                    'Rangamati',
                    'Bandarban',
                    'Khagrachhari',
                    'Feni',
                    'Noakhali',
                    'Lakshmipur',
                    'Cumilla',
                    'Chandpur',
                    'Brahmanbaria',
                  ].map((district) {
                    return DropdownMenuItem(
                      value: district,
                      child: Text(district),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value == null) return;

                    setState(() {
                      selectedDistrict = value;
                    });

                    fetchPlaces(page: 1);
                  },
                ),

                const SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'Select Category',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    'All Categories',
                    'Beach',
                    'Lake',
                    'Hill',
                    'Park',
                    'Waterfall',
                    'Historical',
                    'Island',
                    'Landmark',
                    'Cave',
                    'River',
                  ].map((category) {
                    return DropdownMenuItem(
                      value: category,
                      child: Text(category),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value == null) return;

                    setState(() {
                      selectedCategory = value;
                    });

                    fetchPlaces(page: 1);
                  },
                ),

                const SizedBox(height: 24),

                Text(
                  'Tourist Spots ($totalPlaces)',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (errorMessage != null)
                  Column(
                    children: [
                      Text(
                        errorMessage!,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () {
                          fetchPlaces(page: currentPage);
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  )
                else if (filteredPlaces.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: Text('No tourist spots found.'),
                    ),
                  )
                else
                  ...filteredPlaces.asMap().entries.map((entry) {
                    final index = entry.key;
                    final place = entry.value;

                    return TweenAnimationBuilder<double>(
                      key: ValueKey('${place['id']}_$currentPage'),
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: Duration(
                        milliseconds: 1200 + (index * 300),
                      ),
                      curve: Curves.easeInOut,
                      builder: (context, value, child) {
                        return Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, 100 * (1 - value)),
                            child: Transform.scale(
                              scale: 0.85 + (0.15 * value),
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          onTap: () {
                            debugPrint('TOURIST CARD CLICKED');

                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    PlaceDetailsScreen(
                                  place: place,
                                ),
                              ),
                            );
                          },
                          leading: CircleAvatar(
                            backgroundColor: Colors.teal.shade50,
                            child: const Icon(
                              Icons.location_on,
                              color: Colors.teal,
                            ),
                          ),
                          title: Text(
                            place['name'].toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${place['district']} • ${place['category']}',
                              ),
                              const SizedBox(height: 6),
                              buildRating(place['name'].toString()),
                            ],
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                          ),
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 16),

                Text(
                  'Page $currentPage of $totalPages • '
                  '$totalPlaces places in total',
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 8),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    OutlinedButton.icon(
                      onPressed: !isLoading && currentPage > 1
                          ? () => fetchPlaces(
                                page: currentPage - 1,
                              )
                          : null,
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Previous'),
                    ),
                    ElevatedButton.icon(
                      onPressed:
                          !isLoading && currentPage < totalPages
                              ? () => fetchPlaces(
                                    page: currentPage + 1,
                                  )
                              : null,
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                    ),
                  ],
                ),
              ],
            )
          : const CommunityScreen(),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Community',
          ),
        ],
      ),
    );
  }
}
