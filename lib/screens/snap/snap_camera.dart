import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../widgets/common.dart';

/// Builds the live camera with its shutter. Overridden in tests.
final snapCameraProvider =
    Provider<Widget Function(ValueChanged<Uint8List> onPhoto)>(
        (_) => (onPhoto) => SnapCamera(onPhoto: onPhoto));

/// Live preview with one big shutter: one tap takes the photo.
class SnapCamera extends StatefulWidget {
  final ValueChanged<Uint8List> onPhoto;
  const SnapCamera({super.key, required this.onPhoto});

  @override
  State<SnapCamera> createState() => _SnapCameraState();
}

class _SnapCameraState extends State<SnapCamera> with WidgetsBindingObserver {
  CameraController? _camera;
  bool _failed = false;
  bool _shooting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android takes the camera away from background apps.
    if (state == AppLifecycleState.inactive) {
      final camera = _camera;
      setState(() => _camera = null);
      camera?.dispose();
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _open();
    }
  }

  Future<void> _open() async {
    CameraController? camera;
    try {
      final cameras = await availableCameras();
      camera = CameraController(
        cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
            orElse: () => cameras.first),
        ResolutionPreset.high,
        enableAudio: false,
      );
      await camera.initialize();
      if (!mounted || _camera != null) return await camera.dispose();
      setState(() {
        _camera = camera;
        _failed = false;
      });
    } catch (_) {
      await camera?.dispose();
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _shoot() async {
    final camera = _camera;
    if (camera == null || _shooting) return;
    setState(() => _shooting = true);
    HapticFeedback.lightImpact();
    try {
      final file = await camera.takePicture();
      widget.onPhoto(await file.readAsBytes());
    } catch (_) {
      if (mounted) {
        toast(context, "That photo didn't save. Try again.");
        setState(() => _shooting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF2A2633)),
          if (_failed)
            const Center(
              child: Text("Camera didn't start.\nPick a tag below instead.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 16)),
            )
          else if (camera != null)
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                // The sensor is landscape; the preview is shown upright.
                width: camera.value.previewSize!.height,
                height: camera.value.previewSize!.width,
                child: CameraPreview(camera),
              ),
            ),
          if (!_failed)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: Shutter(onTap: _shoot, busy: _shooting),
              ),
            ),
        ],
      ),
    );
  }
}

class Shutter extends StatelessWidget {
  final VoidCallback onTap;
  final bool busy;
  const Shutter({super.key, required this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Take photo',
        child: GestureDetector(
          onTap: busy ? null : onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 82,
            height: 82,
            padding: EdgeInsets.all(busy ? 14 : 6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 5),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
          ),
        ),
      );
}
