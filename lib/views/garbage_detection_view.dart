
import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:path_provider/path_provider.dart';

class GarbageDetectionView extends StatefulWidget {
  const GarbageDetectionView({super.key});

  @override
  _GarbageDetectionViewState createState() => _GarbageDetectionViewState();
}

class _GarbageDetectionViewState extends State<GarbageDetectionView> {
  CameraController? _cameraController;
  ObjectDetector? _objectDetector;
  bool _isDetecting = false;
  List<DetectedObject> _detectedObjects = [];
  int _frameCounter = 0;
  Size? _previewSize;

  @override
  void initState() {
    super.initState();
    _initializeDetector();
    _initializeCamera();
  }

  Future<void> _initializeDetector() async {
    // Switched to a lighter model, e.g., SSD MobileNet
    var modelPath = await _loadModelToLocalPath();
    final options = LocalObjectDetectorOptions(
      modelPath: modelPath,
      mode: DetectionMode.stream,
      classifyObjects: true,
      multipleObjects: true,
    );
    _objectDetector = ObjectDetector(options: options);
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      print("No cameras available");
      return;
    }

    _cameraController = CameraController(cameras[0], ResolutionPreset.low, enableAudio: false);
    await _cameraController!.initialize();
    if (!mounted) {
      return;
    }

    _previewSize = _cameraController!.value.previewSize;

    _cameraController!.startImageStream((CameraImage cameraImage) {
      _frameCounter++;
      if (_frameCounter % 5 != 0) {
        return;
      }

      if (_isDetecting || _objectDetector == null) return;

      _isDetecting = true;

      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in cameraImage.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final Size imageSize = Size(cameraImage.width.toDouble(), cameraImage.height.toDouble());
      final InputImageRotation imageRotation = InputImageRotation.rotation0deg;
      final InputImageFormat inputImageFormat = InputImageFormatValue.fromRawValue(cameraImage.format.raw) ?? InputImageFormat.nv21;

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: imageSize,
          rotation: imageRotation,
          format: inputImageFormat,
          bytesPerRow: cameraImage.planes.first.bytesPerRow,
        ),
      );

      _objectDetector!.processImage(inputImage).then((detectedObjects) {
        detectedObjects.map((detectedObject) {
          print("detected object : ${detectedObject.labels[0].text} ${detectedObject.labels[0].confidence} ${detectedObject.labels[0].text}");
        }).toList();
        if (mounted) {
          setState(() {
            _detectedObjects = detectedObjects;
          });
        }
      }).whenComplete(() => _isDetecting = false);
    });

    setState(() {});
  }

  Future<String> _loadModelToLocalPath() async {
    try {
      final byteData = await rootBundle.load('assets/ml/ssd_mobilenet.tflite');
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/ssd_mobilenet.tflite');
      await file.writeAsBytes(byteData.buffer.asUint8List());
      return file.path;
    }
    catch(e){
    print("Error loading model");
    }
    return "";
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _objectDetector?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Garbage Detection (ML Kit)')),
      body: Stack(
        children: [
          CameraPreview(_cameraController!),
          if (_detectedObjects.isNotEmpty && _previewSize != null)
            CustomPaint(
              size: MediaQuery.of(context).size,
              painter: ObjectPainter(
                objects: _detectedObjects,
                imageSize: _previewSize!,
              ),
            )
        ],
      ),
    );
  }
}

// CustomPainter class to draw the bounding boxes and labels
class ObjectPainter extends CustomPainter {
  final List<DetectedObject> objects;
  final Size imageSize;

  ObjectPainter({required this.objects, required this.imageSize});

  @override
  void paint(Canvas canvas, Size size) {
    final double scaleX = size.width / imageSize.height;
    final double scaleY = size.height / imageSize.width;

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.red;

    for (DetectedObject obj in objects) {
      final rect = Rect.fromLTRB(
        obj.boundingBox.left * scaleX,
        obj.boundingBox.top * scaleY,
        obj.boundingBox.right * scaleX,
        obj.boundingBox.bottom * scaleY,
      );

      canvas.drawRect(rect, paint);

      if (obj.labels.isNotEmpty) {
        final text = obj.labels.first;
        final textSpan = TextSpan(
          text: '${text.text} ${(text.confidence * 100).toStringAsFixed(1)}%',
          style: TextStyle(
            backgroundColor: Colors.red.withOpacity(0.5),
            color: Colors.white,
            fontSize: 14,
          ),
        );

        final textPainter = TextPainter(
          text: textSpan,
          textDirection: TextDirection.ltr,
        );

        textPainter.layout(minWidth: 0, maxWidth: size.width);
        textPainter.paint(canvas, Offset(rect.left, rect.top - 18));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
