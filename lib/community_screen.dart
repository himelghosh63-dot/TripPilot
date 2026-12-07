
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final captionController = TextEditingController();
  final picker = ImagePicker();

  final Map<String, TextEditingController> commentControllers = {};

  XFile? selectedImage;
  bool uploading = false;

  final String cloudName = 'a8r7wwzv';
  final String uploadPreset = 'trippilot_community';

  TextEditingController getCommentController(String postId) {
    return commentControllers.putIfAbsent(
      postId,
      () => TextEditingController(),
    );
  }

  // Get registered username
  Future<String> getUsername(User user) async {
    final userDoc = await FirebaseFirestore.instance
        .collection('usernames')
        .where('uid', isEqualTo: user.uid)
        .limit(1)
        .get();

    if (userDoc.docs.isNotEmpty) {
      final username = userDoc.docs.first.data()['username'];

      if (username is String && username.trim().isNotEmpty) {
        return username.trim();
      }
    }

    return 'Traveler';
  }

  // Pick image
  Future<void> pickImage() async {
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (!mounted) return;

    if (image != null) {
      setState(() {
        selectedImage = image;
      });
    }
  }

  // Upload image to Cloudinary
  Future<String?> uploadImage() async {
    if (selectedImage == null) return null;

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri);

    request.fields['upload_preset'] = uploadPreset;

    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        selectedImage!.path,
      ),
    );

    final response = await request.send();
    final responseData = await response.stream.bytesToString();

    if (response.statusCode == 200) {
      final data = jsonDecode(responseData);
      return data['secure_url'];
    }

    throw Exception('Image upload failed: $responseData');
  }

  // Create post
  Future<void> createPost() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login first')),
      );
      return;
    }

    if (selectedImage == null ||
        captionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add an image and caption'),
        ),
      );
      return;
    }

    setState(() {
      uploading = true;
    });

    try {
      final username = await getUsername(user);
      final imageUrl = await uploadImage();

      if (imageUrl == null) {
        throw Exception('Image upload failed');
      }

      await FirebaseFirestore.instance.collection('posts').add({
        'caption': captionController.text.trim(),
        'imageUrl': imageUrl,
        'userId': user.uid,
        'username': username,
        'likes': [],
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      captionController.clear();

      setState(() {
        selectedImage = null;
        uploading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Post published successfully!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        uploading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // Like and Unlike
  Future<void> toggleLike(
    String postId,
    List<dynamic> likes,
    String uid,
  ) async {
    final post = FirebaseFirestore.instance
        .collection('posts')
        .doc(postId);

    await post.update({
      'likes': likes.contains(uid)
          ? FieldValue.arrayRemove([uid])
          : FieldValue.arrayUnion([uid]),
    });
  }

  // Add comment to Firestore
  Future<void> addComment(String postId) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login first'),
        ),
      );
      return;
    }

    final controller = getCommentController(postId);
    final commentText = controller.text.trim();

    if (commentText.isEmpty) return;

    try {
      final username = await getUsername(user);

      await FirebaseFirestore.instance
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .add({
        'text': commentText,
        'userId': user.uid,
        'username': username,
        'createdAt': FieldValue.serverTimestamp(),
      });

      controller.clear();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Comment failed: $e'),
        ),
      );
    }
  }

  // Display real-time comments
  Widget buildComments(String postId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .orderBy('createdAt', descending: false)
          .snapshots(),

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Could not load comments'),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: LinearProgressIndicator(),
          );
        }

        final comments = snapshot.data!.docs;

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(),

              Text(
                'Comments (${comments.length})',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 8),

              if (comments.isEmpty)
                const Text(
                  'No comments yet. Be the first!',
                  style: TextStyle(color: Colors.grey),
                ),

              ...comments.map((comment) {
                final data =
                    comment.data() as Map<String, dynamic>;

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const CircleAvatar(
                    radius: 17,
                    child: Icon(Icons.person, size: 18),
                  ),
                  title: Text(
                    data['username'] ?? 'Traveler',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(data['text'] ?? ''),
                );
              }),

              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: getCommentController(postId),
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        hintText: 'Write a comment...',
                        border: OutlineInputBorder(),
                        counterText: '',
                        isDense: true,
                      ),
                      onSubmitted: (_) => addComment(postId),
                    ),
                  ),

                  const SizedBox(width: 8),

                  IconButton(
                    tooltip: 'Send comment',
                    onPressed: () => addComment(postId),
                    icon: const Icon(
                      Icons.send,
                      color: Colors.teal,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    captionController.dispose();

    for (final controller in commentControllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('TripPilot Community'),
      ),

      body: Column(
        children: [
          // Create Post
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: captionController,
                  decoration: const InputDecoration(
                    hintText: 'Share your travel experience...',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),

                const SizedBox(height: 10),

                if (selectedImage != null)
                  Text('Image selected: ${selectedImage!.name}'),

                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: uploading ? null : pickImage,
                      icon: const Icon(Icons.image),
                      label: const Text('Choose Photo'),
                    ),

                    const Spacer(),

                    ElevatedButton(
                      onPressed: uploading ? null : createPost,
                      child: uploading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Post'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const Divider(),

          // Community Feed
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('posts')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),

              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Could not load posts'),
                  );
                }

                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final posts = snapshot.data!.docs;

                if (posts.isEmpty) {
                  return const Center(
                    child: Text(
                      'No posts yet. Be the first to share!',
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: posts.length,

                  itemBuilder: (context, index) {
                    final post = posts[index];

                    final data =
                        post.data() as Map<String, dynamic>;

                    final likes = List<dynamic>.from(
                      data['likes'] ?? [],
                    );

                    final liked = user != null &&
                        likes.contains(user.uid);

                    return Card(
                      margin: const EdgeInsets.all(12),
                      clipBehavior: Clip.antiAlias,

                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,

                        children: [
                          // Username
                          ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.person),
                            ),
                            title: Text(
                              data['username'] ?? 'Traveler',
                            ),
                          ),

                          // Post Image
                          Image.network(
                            data['imageUrl'] ?? '',
                            width: double.infinity,
                            height: 220,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) {
                              return const SizedBox(
                                height: 150,
                                child: Center(
                                  child: Text('Image unavailable'),
                                ),
                              );
                            },
                          ),

                          // Caption
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              data['caption'] ?? '',
                            ),
                          ),

                          // Like Button
                          Row(
                            children: [
                              IconButton(
                                onPressed: user == null
                                    ? null
                                    : () => toggleLike(
                                          post.id,
                                          likes,
                                          user.uid,
                                        ),
                                icon: Icon(
                                  liked
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: liked ? Colors.red : null,
                                ),
                              ),

                              Text('${likes.length} Likes'),
                            ],
                          ),

                          // Real-time comments
                          buildComments(post.id),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
