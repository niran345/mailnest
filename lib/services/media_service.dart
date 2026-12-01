import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../models/attachment.dart';

/// Records and picks video, voice notes and photos, and prepares
/// received media for playback.
class MediaService {
  MediaService._();
  static final MediaService instance = MediaService._();

  final ImagePicker _picker = ImagePicker();
  final AudioRecorder _recorder = AudioRecorder();

  /// Opens the camera to record a video message (front camera, max 60 s by default).
  Future<EmailAttachment?> recordVideo({Duration maxDuration = const Duration(seconds: 60)}) async {
    final file = await _picker.pickVideo(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      maxDuration: maxDuration,
    );
    return file == null ? null : _toAttachment(file, fallbackName: 'video-message.mp4');
  }

  Future<EmailAttachment?> pickVideo() async {
    final file = await _picker.pickVideo(source: ImageSource.gallery);
    return file == null ? null : _toAttachment(file, fallbackName: 'video.mp4');
  }

  Future<EmailAttachment?> takePhoto() async {
    final file = await _picker.pickImage(source: ImageSource.camera, maxWidth: 2000, imageQuality: 82);
    return file == null ? null : _toAttachment(file, fallbackName: 'photo.jpg');
  }

  Future<EmailAttachment?> pickPhoto() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 82);
    return file == null ? null : _toAttachment(file, fallbackName: 'photo.jpg');
  }

  Future<EmailAttachment> _toAttachment(XFile file, {required String fallbackName}) async {
    final bytes = await file.readAsBytes();
    final name = file.name.isNotEmpty ? file.name : fallbackName;
    final mime = file.mimeType ?? EmailAttachment.mimeFor(name);
    return EmailAttachment(filename: name, mimeType: mime, bytes: bytes);
  }

  // ------------------------------------------------------------ voice notes

  Future<bool> startVoiceNote() async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/voice-note-${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1),
      path: path,
    );
    return true;
  }

  /// Live microphone level from 0 to 1, for the recording animation.
  Stream<double> voiceLevel() => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 120))
      .map((a) => ((a.current + 50) / 50).clamp(0.0, 1.0).toDouble());

  Future<EmailAttachment?> stopVoiceNote() async {
    final path = await _recorder.stop();
    if (path == null) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    final stamp = DateTime.now();
    final name = 'voice-note-${stamp.year}${_two(stamp.month)}${_two(stamp.day)}-${_two(stamp.hour)}${_two(stamp.minute)}.m4a';
    return EmailAttachment(filename: name, mimeType: 'audio/mp4', bytes: bytes);
  }

  Future<void> cancelVoiceNote() async {
    try {
      await _recorder.cancel();
    } catch (_) {}
  }

  // --------------------------------------------------------------- playback

  /// Writes media to a temporary file so the player can open it.
  Future<File> toTempFile(EmailAttachment a) async {
    final dir = await getTemporaryDirectory();
    final safe = a.filename.replaceAll(RegExp(r'[^\w.\-]'), '_');
    final file = File('${dir.path}/${a.bytes.length}-$safe');
    if (!await file.exists()) await file.writeAsBytes(a.bytes, flush: true);
    return file;
  }

  /// Saves an attachment to the app's documents folder and returns the path.
  Future<String> saveCopy(EmailAttachment a) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${a.filename}');
    await file.writeAsBytes(Uint8List.fromList(a.bytes), flush: true);
    return file.path;
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
