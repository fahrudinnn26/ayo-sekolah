import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ayo_sekolah/core/constants/cloudinary_constants.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Exception khusus ketika proses unggah gambar ke Cloudinary gagal.
class CloudinaryUploadException implements Exception {
  const CloudinaryUploadException(
    this.message, {
    this.statusCode,
    this.isOffline = false,
    this.cause,
  });

  /// Pesan galat ramah pengguna dalam Bahasa Indonesia.
  final String message;

  /// Kode status HTTP dari server Cloudinary jika tersedia.
  final int? statusCode;

  /// Bernilai `true` apabila kegagalan disebabkan oleh tidak adanya internet.
  final bool isOffline;

  /// Objek galat asal untuk kebutuhan debugging/logging.
  final Object? cause;

  @override
  String toString() => message;
}

/// Layanan unggah dokumentasi foto sekolah ke Cloudinary melalui
/// `http.MultipartRequest` menggunakan *unsigned upload preset*.
class CloudinaryService {
  CloudinaryService({
    this._httpClient,
    ConnectivityService? connectivityService,
    this.uploadTimeout = const Duration(seconds: 30),
  }) : _connectivityService = connectivityService ?? ConnectivityService();

  final http.Client? _httpClient;
  final ConnectivityService _connectivityService;

  /// Batas waktu maksimum untuk proses unggah satu file gambar.
  final Duration uploadTimeout;

  /// Mengunggah [imageFile] (`XFile` dari `image_picker`) ke Cloudinary dan
  /// mengembalikan `secure_url` (HTTPS) hasil unggahan.
  ///
  /// Melempar [CloudinaryUploadException] dengan pesan yang jelas apabila:
  /// - perangkat tidak memiliki koneksi internet aktif,
  /// - file foto kosong atau melebihi batas 10 MB,
  /// - koneksi timeout / terputus saat unggah, atau
  /// - server Cloudinary menolak permintaan / respons tidak berisi `secure_url`.
  Future<String> uploadImage(
    XFile imageFile, {
    String? folder,
    String? uploadPreset,
  }) async {
    final bool isOnline = await _connectivityService.hasInternetConnection();
    if (!isOnline) {
      throw const CloudinaryUploadException(
        'Tidak ada koneksi internet. Unggah foto membutuhkan koneksi internet aktif.',
        isOffline: true,
      );
    }

    final Uint8List bytes;
    try {
      bytes = await imageFile.readAsBytes();
    } catch (error) {
      throw CloudinaryUploadException(
        'File foto tidak dapat dibaca. Silakan pilih foto lain.',
        cause: error,
      );
    }

    if (bytes.isEmpty) {
      throw const CloudinaryUploadException(
        'File foto kosong. Silakan pilih foto dokumentasi yang valid.',
      );
    }

    if (bytes.length > CloudinaryConstants.maxImageSizeBytes) {
      throw const CloudinaryUploadException(
        'Ukuran foto melebihi batas maksimal 10 MB. Silakan kompres atau pilih foto lain.',
      );
    }

    final String resolvedPreset =
        (uploadPreset ?? CloudinaryConstants.uploadPreset).trim();
    final String resolvedFolder = (folder ?? CloudinaryConstants.folder).trim();
    final String resolvedFilename = imageFile.name.trim().isNotEmpty
        ? imageFile.name.trim()
        : 'school_photo.jpg';

    final http.MultipartRequest request = http.MultipartRequest(
      'POST',
      CloudinaryConstants.imageUploadUri,
    )..fields['upload_preset'] = resolvedPreset;

    if (resolvedFolder.isNotEmpty) {
      request.fields['folder'] = resolvedFolder;
    }

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: resolvedFilename,
      ),
    );

    final bool shouldCloseClient = _httpClient == null;
    final http.Client client = _httpClient ?? http.Client();

    try {
      final http.StreamedResponse streamedResponse =
          await client.send(request).timeout(uploadTimeout);
      final http.Response response =
          await http.Response.fromStream(streamedResponse)
              .timeout(uploadTimeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Object? decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final Object? rawUrl = decoded['secure_url'];
          if (rawUrl is String && rawUrl.trim().isNotEmpty) {
            return rawUrl.trim();
          }
        }
        throw CloudinaryUploadException(
          'Respons Cloudinary tidak valid: secure_url tidak ditemukan.',
          statusCode: response.statusCode,
        );
      }

      final String? serverMessage = _extractServerErrorMessage(response.body);
      final String detail =
          serverMessage != null && serverMessage.isNotEmpty
              ? ': $serverMessage'
              : '.';
      throw CloudinaryUploadException(
        'Gagal mengunggah foto ke Cloudinary (HTTP ${response.statusCode})$detail',
        statusCode: response.statusCode,
      );
    } on CloudinaryUploadException {
      rethrow;
    } on SocketException catch (error) {
      throw CloudinaryUploadException(
        'Koneksi internet terputus saat mengunggah foto. Periksa jaringan Anda lalu coba lagi.',
        isOffline: true,
        cause: error,
      );
    } on TimeoutException catch (error) {
      throw CloudinaryUploadException(
        'Waktu unggah foto habis. Pastikan koneksi internet stabil lalu coba lagi.',
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw CloudinaryUploadException(
        'Gagal menghubungi server Cloudinary. Periksa koneksi internet Anda lalu coba lagi.',
        cause: error,
      );
    } on FormatException catch (error) {
      throw CloudinaryUploadException(
        'Gagal memproses respons JSON dari server Cloudinary.',
        cause: error,
      );
    } catch (error) {
      throw CloudinaryUploadException(
        'Terjadi kesalahan tak terduga saat mengunggah foto: $error',
        cause: error,
      );
    } finally {
      if (shouldCloseClient) {
        client.close();
      }
    }
  }

  String? _extractServerErrorMessage(String responseBody) {
    if (responseBody.trim().isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(responseBody);
      if (decoded is Map<String, dynamic>) {
        final Object? errorObj = decoded['error'];
        if (errorObj is Map<String, dynamic>) {
          final Object? message = errorObj['message'];
          if (message is String && message.trim().isNotEmpty) {
            return message.trim();
          }
        } else if (errorObj is String && errorObj.trim().isNotEmpty) {
          return errorObj.trim();
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
