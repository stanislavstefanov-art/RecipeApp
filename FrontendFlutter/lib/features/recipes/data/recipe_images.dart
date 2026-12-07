import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';

enum ImageOrigin { camera, gallery }

class PickedImage {
  const PickedImage({required this.bytes, required this.filename, required this.contentType});

  final Uint8List bytes;
  final String filename;
  final String contentType;
}

/// Gets a photo from the camera or the gallery. Null when the user backed out.
abstract interface class ImagePickerPort {
  Future<PickedImage?> pick(ImageOrigin origin);
}

/// The platform picker. The system photo picker / camera intent needs no permission of our own. Photos are scaled
/// down on the phone (the server accepts up to 5 MB, and a phone photo can be far larger than a recipe needs).
class PlatformImagePicker implements ImagePickerPort {
  PlatformImagePicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedImage?> pick(ImageOrigin origin) async {
    final file = await _picker.pickImage(
      source: origin == ImageOrigin.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return null;
    final name = file.name.isEmpty ? 'photo.jpg' : file.name;
    return PickedImage(bytes: await file.readAsBytes(), filename: name, contentType: contentTypeFor(name, file.mimeType));
  }
}

/// The server accepts JPEG, PNG and WebP only; anything unknown is sent as JPEG (what the camera produces).
String contentTypeFor(String filename, [String? reported]) {
  const allowed = {'image/jpeg', 'image/png', 'image/webp'};
  if (reported != null && allowed.contains(reported.toLowerCase())) return reported.toLowerCase();
  final lower = filename.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

/// Uploading and removing a recipe photo. Online only: a photo is large and has no offline value.
abstract interface class RecipeImageService {
  /// Returns the new image URL.
  Future<String> upload(String recipeId, PickedImage image);

  Future<void> remove(String recipeId);
}

class HttpRecipeImageService implements RecipeImageService {
  HttpRecipeImageService(this._client);

  final ApiClient _client;

  @override
  Future<String> upload(String recipeId, PickedImage image) async {
    final json = await _client.postMultipart(
      '/api/recipes/$recipeId/image',
      field: 'file',
      bytes: image.bytes,
      filename: image.filename,
      contentType: image.contentType,
    );
    return (json as Map<String, dynamic>)['imageUrl'] as String;
  }

  @override
  Future<void> remove(String recipeId) async {
    await _client.deleteJson('/api/recipes/$recipeId/image');
  }
}
