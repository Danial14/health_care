import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hackathon_health_care_app/views/tracking_report.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

class TrashDetectionView extends StatefulWidget {
  const TrashDetectionView({Key? key}) : super(key: key);

  @override
  State<TrashDetectionView> createState() => _TrashDetectionViewState();
}
// =============================================
// ⬇️ Add this OUTSIDE the class (top-level function)
// =============================================
Future<Map<String, dynamic>> _preprocessFrameIsolate(Map<String, dynamic> params) async {
  final int width = params['width'];
  final int height = params['height'];
  final int inputSize = params['inputSize'];
  final int uvRowStride = params['uvRowStride'];
  final int uvPixelStride = params['uvPixelStride'];
  final Uint8List yBytes = params['yBytes'];
  final Uint8List uBytes = params['uBytes'];
  final Uint8List vBytes = params['vBytes'];
  final String inputType = params['inputType']; // 'float32' or 'uint8'

  final img.Image imgImage = img.Image(width: width, height: height);
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final int uvIndex = uvPixelStride * (x ~/ 2) + uvRowStride * (y ~/ 2);
      final int yp = yBytes[y * width + x] & 0xff;
      final int up = uBytes[uvIndex] & 0xff;
      final int vp = vBytes[uvIndex] & 0xff;
      int r = (yp + vp * 1436 ~/ 1024 - 179).clamp(0, 255);
      int g = (yp - up * 46549 ~/ 131072 + 44 - vp * 93604 ~/ 131072 + 91).clamp(0, 255);
      int b = (yp + up * 1814 ~/ 1024 - 227).clamp(0, 255);
      imgImage.setPixelRgba(x, y, r, g, b, 255);
    }
  }

  final img.Image resized = img.copyResize(imgImage, width: inputSize, height: inputSize);

  if (inputType == 'float32') {
    // FLOAT MODEL
    final Float32List inputAsFloat = Float32List(inputSize * inputSize * 3);
    int idx = 0;
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);
        inputAsFloat[idx++] = pixel.r / 255.0;
        inputAsFloat[idx++] = pixel.g / 255.0;
        inputAsFloat[idx++] = pixel.b / 255.0;
      }
    }
    return {'type': 'float32', 'data': inputAsFloat};
  } else {
    // UINT8 MODEL
    final Uint8List inputAsUint8 = Uint8List(inputSize * inputSize * 3);
    int idx = 0;
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);
        inputAsUint8[idx++] = pixel.r.toInt();
        inputAsUint8[idx++] = pixel.g.toInt();
        inputAsUint8[idx++] = pixel.b.toInt();
      }
    }
    return {'type': 'uint8', 'data': inputAsUint8};
  }
}

class _TrashDetectionViewState extends State<TrashDetectionView> {
  late Interpreter _interpreter;
  late CameraController _cameraController;
  bool _isBusy = false;
  List<dynamic>? _detections;
  List<String> _labels = [];
  DateTime? _lastInferenceTime;
  bool _modelQuantized = true;
  final Map<String, Color> _classColors = {
    "Open Litter": Colors.red,
    "Overflow Dustbin": Colors.green,
    "Plastic Waste": Colors.blue,
    "Biodegradable Waste": Colors.purple,
    "Medical Waste": Colors.orange,
  };

  final int inputSize = 448; // match your model input

  @override
  void initState() {
    super.initState();
    _loadModelAndLabels();
    _initializeCamera();
  }

  Future<void> _loadModelAndLabels() async {
    try {
      final modelPath = await _copyAssetToAppDir('assets/ml/waste.tflite');
      _interpreter = await Interpreter.fromFile(File(modelPath));
      print("Model Input type : ${_interpreter.getInputTensor(0).type}");
      for (int i = 0; i < _interpreter.getOutputTensors().length; i++) {
        final t = _interpreter.getOutputTensor(i);
        print("Output shape $i: ${t.shape}, type: ${t.type}");
      }

      final labelsData = await rootBundle.loadString('assets/ml/labels.txt');
      _labels = labelsData.split('\n').where((e) => e.isNotEmpty).toList();
    } catch (e) {
      debugPrint("Error loading model: $e");
    }
  }

  Future<String> _copyAssetToAppDir(String assetPath) async {
    final appDir = await getApplicationSupportDirectory();
    final newPath = '${appDir.path}/${assetPath.split('/').last}';
    final file = File(newPath);
    if (!await file.exists()) {
      final byteData = await rootBundle.load(assetPath);
      await file.writeAsBytes(byteData.buffer.asUint8List());
    }
    return newPath;
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    final camera = cameras.first;
    _cameraController = CameraController(camera, ResolutionPreset.low, enableAudio: false);
    await _cameraController.initialize();

    // Start image stream: use a throttled callback
    _cameraController.startImageStream((image) async {
      final now = DateTime.now();
      if (_lastInferenceTime != null &&
          now.difference(_lastInferenceTime!).inMilliseconds < 500) {
        return; // throttle: 500ms
      }
      _lastInferenceTime = now;
      await _processCameraImage(image);
    });

    if (mounted) setState(() {});
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isBusy) return;
    _isBusy = true;

    try {
      final uvRowStride = image.planes[1].bytesPerRow;
      final uvPixelStride = image.planes[1].bytesPerPixel ?? 1;

      // Copy YUV planes safely
      final yBytes = Uint8List.fromList(image.planes[0].bytes);
      final uBytes = Uint8List.fromList(image.planes[1].bytes);
      final vBytes = Uint8List.fromList(image.planes[2].bytes);

      // Build isolate payload
      final Map<String, dynamic> payload = {
        'width': image.width,
        'height': image.height,
        'inputSize': inputSize,
        'uvRowStride': uvRowStride,
        'uvPixelStride': uvPixelStride,
        'yBytes': yBytes,
        'uBytes': uBytes,
        'vBytes': vBytes,
        'inputType': _modelQuantized ? 'uint8' : 'float32',
      };

      // Preprocess on isolate
      final Map<String, dynamic> preprocessed = await compute(_preprocessFrameIsolate, payload);

      final String type = preprocessed['type'];
      final dynamic inputBuffer = preprocessed['data'];

      // Prepare output tensors
      var outputBoxes = List.generate(1, (_) => List.generate(25, (_) => List.filled(4, 0.0)));
      var outputClasses = List.generate(1, (_) => List.filled(25, 0.0));
      var outputScores = List.generate(1, (_) => List.filled(25, 0.0));
      var outputCount = List.filled(1, 0.0);
      final outputs = {0: outputBoxes, 1: outputClasses, 2: outputScores, 3: outputCount};
      if (type == 'float32') {
        // ✅ Float model: use flat Float32List
        final Float32List inputTensor = Float32List.fromList(inputBuffer);
        _interpreter.runForMultipleInputs([inputTensor.reshape([1, inputSize, inputSize, 3])], outputs);
      } else {
        // uint8 branch 👇
        final Uint8List uint8buf = inputBuffer as Uint8List;
        int idx = 0;
        final List<List<List<List<int>>>> nested = List.generate(
          1,
              (_) => List.generate(inputSize, (y) => List.generate(inputSize, (x) {
            final r = uint8buf[idx++];
            final g = uint8buf[idx++];
            final b = uint8buf[idx++];
            return [r, g, b]; // all ints — ✅ good for uint8 model
          })),
        );



        _interpreter.runForMultipleInputs([nested], outputs);
        // Extract outputs
        final boxes = outputBoxes[0];    // shape: [25,4]
        final classes = outputClasses[0];
        final scores = outputScores[0];
        final count = outputCount[0].toInt();

        print("📦 Boxes: ${outputs[0]}");
        print("🏷️ Classes: ${outputs[1]}");
        print("🎯 Scores: ${scores}");
        print("🔢 Count: ${outputs[3]}");
        /*ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("📦 Boxes: ${outputs[0]}\n🏷️ Classes: ${outputs[1]}\n🎯 Scores: ${outputs[2]}\n🔢 Count: ${outputs[3]}"),
        ));*/


        List<Map<String, dynamic>> results = [];

        for (int i = 0; i < count; i++) {
          final score = scores[i];
          if (score > 0 && score < 1) { // threshold
            final box = boxes[i]; // [ymin, xmin, ymax, xmax]
            final classIdx = classes[i].toInt();
            final label = (classIdx < _labels.length) ? _labels[classIdx] : 'Unknown';
            results.add({
              'box': box,
              'label': label,
              'score': score,
            });
          }
        }
        _detections = results;
        print("detections : ${_detections}");

        /*setState(() {
          _detections = results;
        });*/
        Position position = await _determinePosition();
        print("Position : ${position.latitude}, ${position.longitude}");
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_){
          return TrackingReport(latitude: position.latitude, longitude: position.longitude,);
        }));
      }
    } catch (e) {
      debugPrint("Error during inference: $e");
    } finally {
      _isBusy = false;
    }
  }


  /// Determine the current position of the device.
  ///
  /// When the location services are not enabled or permissions
  /// are denied the `Future` will return an error.
  Future<Position> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled don't continue
      // accessing the position and request users of the
      // App to enable the location services.
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();


        if (permission == LocationPermission.denied) {
          // Permissions are denied, next time you could try
          // requesting permissions again (this is also where
          // Android's shouldShowRequestPermissionRationale
          // returned true. According to Android guidelines
          // your App should show an explanatory UI now.
          await Geolocator.openLocationSettings();
        }
      }

      if (permission == LocationPermission.deniedForever) {
        // Permissions are denied forever, handle appropriately.
        return Future.error(
            'Location permissions are permanently denied, we cannot request permissions.');
      }
    }


    // When we reach here, permissions are granted and we can
    // continue accessing the position of the device.
    return await Geolocator.getCurrentPosition();
  }

  // --- Convert CameraImage (YUV420) to RGB image using package:image ---
  img.Image _convertYUV420ToImage(CameraImage image) {
    final width = image.width;
    final height = image.height;
    final uvRowStride = image.planes[1].bytesPerRow;
    final uvPixelStride = image.planes[1].bytesPerPixel!;

    final imgImage = img.Image(width: width, height: height);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final uvIndex =
            uvPixelStride * (x ~/ 2) + uvRowStride * (y ~/ 2);
        final yp = image.planes[0].bytes[y * image.planes[0].bytesPerRow + x];
        final up = image.planes[1].bytes[uvIndex];
        final vp = image.planes[2].bytes[uvIndex];
        int r = (yp + vp * 1436 / 1024 - 179).clamp(0, 255).toInt();
        int g = (yp - up * 46549 / 131072 + 44 - vp * 93604 / 131072 + 91)
            .clamp(0, 255)
            .toInt();
        int b = (yp + up * 1814 / 1024 - 227).clamp(0, 255).toInt();
        imgImage.setPixelRgba(x, y, r, g, b, 255);
      }
    }
    return imgImage;
  }

  // --- Convert resized RGB image to normalized float tensor [1, 448, 448, 3] ---
  List<List<List<List<double>>>> _imageToByteListFloat32(img.Image image) {
    var input = List.generate(
      1,
          (_) => List.generate(
        inputSize,
            (y) => List.generate(
          inputSize,
              (x) {
            final pixel = image.getPixel(x, y);
            // pixel is an img.Color object in image 4.x
            return [
              pixel.r / 255.0,
              pixel.g / 255.0,
              pixel.b / 255.0,
            ];
          },
        ),
      ),
    );
    return input;
  }


  @override
  void dispose() {
    _cameraController.dispose();
    //_interpreter.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_cameraController.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(_cameraController),
          if (_detections != null) _buildDetectionOverlay(),
        ],
      ),
    );
  }

  Widget _buildDetectionOverlay() {
    final boxes = _detections![0] as List<List<List<double>>>;
    final classes = _detections![1] as List<List<double>>;
    final scores = _detections![2] as List<List<double>>;

    return CustomPaint(
      painter: _BoxPainter(
        boxes: boxes.first,
        classes: classes.first,
        scores: scores.first,
        labels: _labels,
        colors: _classColors,
      ),
    );
  }
}

class _BoxPainter extends CustomPainter {
  final List<List<double>> boxes;
  final List<double> classes;
  final List<double> scores;
  final List<String> labels;
  final Map<String, Color> colors;

  _BoxPainter({
    required this.boxes,
    required this.classes,
    required this.scores,
    required this.labels,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    for (int i = 0; i < boxes.length; i++) {
      final score = scores[i];
      if (score < 0.4) continue;

      final classIndex = classes[i].toInt();
      final label = classIndex < labels.length ? labels[classIndex] : "Unknown";
      final color = colors[label] ?? Colors.white;
      paint.color = color;

      final rect = Rect.fromLTWH(
        boxes[i][1] * size.width,
        boxes[i][0] * size.height,
        (boxes[i][3] - boxes[i][1]) * size.width,
        (boxes[i][2] - boxes[i][0]) * size.height,
      );
      canvas.drawRect(rect, paint);

      final textPainter = TextPainter(
        text: TextSpan(
          text: "$label ${(score * 100).toStringAsFixed(1)}%",
          style: TextStyle(color: color, fontSize: 14),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(rect.left, rect.top - 20));
    }
  }

  @override
  bool shouldRepaint(covariant _BoxPainter oldDelegate) => true;
}
extension ReshapeExtension<T> on List<T> {
  List reshape(List<int> dims) {
    if (dims.length != 4) throw ArgumentError('Only 4D supported');
    final batch = dims[0], h = dims[1], w = dims[2], c = dims[3];
    if (length != h * w * c) throw ArgumentError('Shape mismatch');
    int idx = 0;
    return [
      List.generate(h, (y) =>
          List.generate(w, (x) =>
              List.generate(c, (i) => this[idx++])
          )
      )
    ];
  }
}

