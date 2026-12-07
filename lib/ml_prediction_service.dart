
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:image/image.dart' as img;

class ScenePrediction {
  final String label;
  final double confidence;

  const ScenePrediction({
    required this.label,
    required this.confidence,
  });
}

class MlPredictionService {
  Interpreter? _interpreter;
  List<String> _labels = [];

  Future<void> loadModel() async {
    _interpreter = await Interpreter.fromAsset(
      'assets/models/places_fp16.tflite',
    );

    _interpreter!.allocateTensors();

    final labelsText = await rootBundle.loadString(
      'assets/models/categories_places365.txt',
    );

    _labels = labelsText
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .map((line) {
          final category = line.trim().split(RegExp(r'\s+')).first;
          return category.length > 3
              ? category.substring(3).replaceAll('_', ' ')
              : category;
        })
        .toList();

    if (_labels.length != 365) {
      throw StateError(
        'Expected 365 labels, found ${_labels.length}',
      );
    }

    final inputShape =
        _interpreter!.getInputTensors().first.shape;
    final outputShape =
        _interpreter!.getOutputTensors().first.shape;

    debugPrint('LiteRT model loaded!');
    debugPrint('Input shape: $inputShape');
    debugPrint('Output shape: $outputShape');
  }

  Future<List<ScenePrediction>> predict(File imageFile) async {
    if (_interpreter == null) {
      throw StateError('Load the model before prediction.');
    }

    final bytes = await imageFile.readAsBytes();
    final decoded = img.decodeImage(bytes);

    if (decoded == null) {
      throw Exception('Could not read the selected image.');
    }

    // Center crop and resize to 224 x 224.
    final side = math.min(decoded.width, decoded.height);

    final cropped = img.copyCrop(
      decoded,
      x: (decoded.width - side) ~/ 2,
      y: (decoded.height - side) ~/ 2,
      width: side,
      height: side,
    );

    final resized = img.copyResize(
      cropped,
      width: 224,
      height: 224,
    );

    // Model input: [1, 3, 224, 224] (NCHW).
    const means = [0.485, 0.456, 0.406];
    const stds = [0.229, 0.224, 0.225];

    final input = [
      List.generate(
        3,
        (channel) => List.generate(
          224,
          (y) => List.generate(224, (x) {
            final pixel = resized.getPixel(x, y);

            final value = switch (channel) {
              0 => pixel.r.toDouble(),
              1 => pixel.g.toDouble(),
              _ => pixel.b.toDouble(),
            };

            return (value / 255.0 - means[channel]) /
                stds[channel];
          }),
        ),
      ),
    ];

    final output = [
      List<double>.filled(365, 0.0),
    ];

    _interpreter!.run(input, output);

    // Convert logits into probabilities.
    final logits = output.first;
    final maxLogit = logits.reduce(math.max);

    final expValues = logits
        .map((value) => math.exp(value - maxLogit))
        .toList();

    final sum = expValues.reduce((a, b) => a + b);

    final probabilities = expValues
        .map((value) => value / sum)
        .toList();

    final sortedIndices = List.generate(365, (i) => i)
      ..sort(
        (a, b) => probabilities[b].compareTo(probabilities[a]),
      );

    return sortedIndices.take(5).map((index) {
      return ScenePrediction(
        label: _labels[index],
        confidence: probabilities[index],
      );
    }).toList();
  }

  void close() {
    _interpreter?.close();
    _interpreter = null;
  }
}
