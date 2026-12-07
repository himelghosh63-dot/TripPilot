
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'ml_prediction_service.dart';

class MlPredictionScreen extends StatefulWidget {
  const MlPredictionScreen({super.key});

  @override
  State<MlPredictionScreen> createState() =>
      _MlPredictionScreenState();
}

class _MlPredictionScreenState
    extends State<MlPredictionScreen> {
  final MlPredictionService _service = MlPredictionService();
  final ImagePicker _picker = ImagePicker();

  File? _selectedImage;
  List<ScenePrediction> _results = [];

  bool _loadingModel = false;
  bool _predicting = false;
  String? _error;

  Future<void> loadModel() async {
  if (!mounted) return;

  setState(() {
    _loadingModel = true;
    _error = null;
  });

  try {
    await _service.loadModel();
    _modelLoaded = true;
  } catch (e) {
    _modelLoaded = false;
    _error = 'Model loading failed: $e';
  }

  if (mounted) {
    setState(() {
      _loadingModel = false;
    });
  }
}

  Future<void> chooseImage() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
    );

    if (image == null || !mounted) return;

    setState(() {
      _selectedImage = File(image.path);
      _results = [];
      _error = null;
    });

    await predictImage();
  }

  Future<void> predictImage() async {
  if (_selectedImage == null) return;

  setState(() {
    _predicting = true;
    _error = null;
  });

  try {
    if (!_modelLoaded) {
      await loadModel();
    }

    if (!_modelLoaded) {
      return;
    }

    final predictions =
        await _service.predict(_selectedImage!);

    if (!mounted) return;

    setState(() {
      _results = predictions;
    });
  } catch (e) {
    if (mounted) {
      setState(() {
        _error = 'Prediction failed: $e';
      });
    }
  } finally {
    if (mounted) {
      setState(() {
        _predicting = false;
      });
    }
  }
}

  

  bool _modelLoaded = false;

  @override
  void initState() {
    super.initState();
    _initializeModel();
  }

  Future<void> _initializeModel() async {
    await loadModel();

    if (_error == null && mounted) {
      setState(() {
        _modelLoaded = true;
      });
    }
  }

  @override
  void dispose() {
    _service.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tourist Place Prediction'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Discover the scene in your photo using on-device AI.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 20),

          if (_selectedImage != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                _selectedImage!,
                height: 230,
                fit: BoxFit.cover,
              ),
            ),

          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed:
                _loadingModel || _predicting ? null : chooseImage,
            icon: const Icon(Icons.image),
            label: const Text('Choose Tourist Place Image'),
          ),

          if (_loadingModel || _predicting)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            ),

          if (_error != null)
            Text(
              _error!,
              style: const TextStyle(color: Colors.red),
            ),

          if (_results.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'Prediction Results',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            for (final result in _results)
              Card(
                child: ListTile(
                  title: Text(result.label),
                  trailing: Text(
                    '${(result.confidence * 100).toStringAsFixed(1)}%',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
