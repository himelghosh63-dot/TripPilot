
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final TextEditingController messageController =
      TextEditingController();

  final ScrollController scrollController =
      ScrollController();

  final String apiUrl = 'http://10.0.2.2:3000/api/chat';

  bool isLoading = false;

  final List<Map<String, dynamic>> messages = [
    {
      'role': 'bot',
      'text':
          'Hello! Welcome to TripPilot Tourist Assistant! 🌍\n\n'
          'Explore tourist destinations in Bangladesh. '
          'Ask me about beaches, lakes, hills and more!',
      'results': [],
      'intent': 'greeting',
    },
  ];

  Future<void> sendMessage() async {
    final question = messageController.text.trim();

    if (question.isEmpty || isLoading) return;

    setState(() {
      messages.add({
        'role': 'user',
        'text': question,
        'results': [],
      });

      isLoading = true;
    });

    messageController.clear();
    scrollToBottom();

    try {
      final response = await http
          .post(
            Uri.parse(apiUrl),
            headers: {
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'message': question,
            }),
          )
          .timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception('Server error: ${response.statusCode}');
      }

      final data = jsonDecode(response.body);

      final answer =
          data['answer']?.toString() ?? 'No answer received.';

      final rawResults = data['results'];

      final List<Map<String, dynamic>> results =
          rawResults is List
              ? rawResults
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList()
              : [];

      if (!mounted) return;

      setState(() {
        messages.add({
          'role': 'bot',
          'text': answer,
          'results': results,
          'intent': data['intent']?.toString() ?? 'search',
          'totalMatches': data['totalMatches'] ?? results.length,
        });
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        messages.add({
          'role': 'bot',
          'text':
              'Sorry! Could not connect to the server.\n\n'
              'Please check whether the TripPilot backend is running.',
          'results': [],
          'intent': 'error',
        });
      });

      debugPrint('Chat API Error: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });

        scrollToBottom();
      }
    }
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void startNewChat() {
    if (isLoading) return;

    setState(() {
      messages.clear();

      messages.add({
        'role': 'bot',
        'text':
            'Hello! Welcome back to TripPilot! 🌍\n\n'
            'Where would you like to travel today?',
        'results': [],
        'intent': 'greeting',
      });
    });
  }

  void copyText(String text) {
    if (text.isEmpty) return;

    Clipboard.setData(ClipboardData(text: text));

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied to clipboard!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void showMap(String placeName, String district) {
    final query = '$placeName, $district, Bangladesh';

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(
        Uri.https(
          'www.openstreetmap.org',
          '/search',
          {'query': query},
        ),
      );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.8,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on,
                      color: Colors.teal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        placeName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: WebViewWidget(controller: controller),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget buildPlaceCard(Map<String, dynamic> place) {
    final name = place['name']?.toString() ?? 'Unknown place';
    final district =
        place['district']?.toString() ?? 'Not available';
    final category =
        place['category']?.toString() ?? 'Tourist place';
    final description =
        place['description']?.toString() ?? 'No description available.';
    final entryFee =
        place['entryFee']?.toString() ?? 'To be verified';
    final openingHours =
        place['openingHours']?.toString() ?? 'To be verified';
    final mapQuery = place['mapQuery']?.toString() ??
        '$name, $district, Bangladesh';
    final videoUrl = place['videoUrl']?.toString() ?? '';

    return Card(
      margin: const EdgeInsets.only(top: 10, bottom: 5),
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.teal.shade100),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 7,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        leading: CircleAvatar(
          backgroundColor: Colors.teal.shade50,
          child: const Icon(
            Icons.place,
            color: Colors.teal,
          ),
        ),
        title: Text(
          name,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text('$district • $category'),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              description,
              style: const TextStyle(
                height: 1.5,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 12),
          infoRow(Icons.payments_outlined, 'Entry Fee', entryFee),
          infoRow(Icons.access_time, 'Opening Hours', openingHours),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showMap(name, district),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Map'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.teal,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: mapQuery.isEmpty
                      ? null
                      : () => copyText(mapQuery),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy location'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.teal,
                  ),
                ),
              ),
            ],
          ),
          if (videoUrl.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => copyText(videoUrl),
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Copy Video URL'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.teal),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget buildMessage(Map<String, dynamic> message) {
    final isUser = message['role'] == 'user';
    final text = message['text']?.toString() ?? '';
    final results = message['results'] as List? ?? [];

    final intent = message['intent']?.toString() ?? '';

    return Align(
      alignment:
          isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.88,
        ),
        margin: const EdgeInsets.symmetric(vertical: 7),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: isUser ? Colors.teal : Colors.grey.shade100,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser)
              Row(
                children: [
                  const Icon(
                    Icons.travel_explore,
                    size: 17,
                    color: Colors.teal,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'TripPilot Assistant',
                    style: TextStyle(
                      color: Colors.teal,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  if (results.isNotEmpty)
                    Text(
                      '${message['totalMatches'] ?? results.length} found',
                      style: const TextStyle(
                        color: Colors.teal,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            if (!isUser) const SizedBox(height: 8),
            Text(
              isUser || results.isEmpty
                  ? text
                  : intent == 'place_details'
                      ? 'Here are the details you requested:'
                      : 'Here are the matching destinations:',
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: isUser ? Colors.white : Colors.black87,
              ),
            ),
            if (!isUser && results.isNotEmpty)
              ...results.map((item) {
                if (item is Map) {
                  return buildPlaceCard(
                    Map<String, dynamic>.from(item),
                  );
                }
                return const SizedBox.shrink();
              }),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    messageController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TripPilot Assistant',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              'Explore Bangladesh 🌍',
              style: TextStyle(fontSize: 11),
            ),
          ],
        ),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'New Chat',
            onPressed: startNewChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                return buildMessage(messages[index]);
              },
            ),
          ),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              child: Row(
                children: [
                  SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.teal,
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Exploring destinations...',
                    style: TextStyle(color: Colors.teal),
                  ),
                ],
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 6,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: messageController,
                      enabled: !isLoading,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => sendMessage(),
                      decoration: InputDecoration(
                        hintText: 'Ask about a destination...',
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor:
                        isLoading ? Colors.grey : Colors.teal,
                    child: IconButton(
                      onPressed: isLoading ? null : sendMessage,
                      icon: const Icon(
                        Icons.send,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
