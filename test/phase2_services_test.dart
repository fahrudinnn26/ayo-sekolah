import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/cloudinary_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/cloudinary_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/main.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeConnectivityService extends ConnectivityService {
  _FakeConnectivityService({
    required this.onlineValue,
  });

  bool onlineValue;
  int checkCount = 0;
  final StreamController<List<ConnectivityResult>> _controller =
      StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  @override
  Future<bool> hasInternetConnection() async {
    checkCount++;
    return onlineValue;
  }

  void emitResults(List<ConnectivityResult> results) {
    _controller.add(results);
  }

  Future<void> dispose() => _controller.close();
}

class _StubConnectivityService extends ConnectivityService {
  _StubConnectivityService({
    required this.results,
    super.hostLookup,
  });

  final List<ConnectivityResult>? results;

  @override
  Future<List<ConnectivityResult>?> checkConnectivity() async => results;
}

class _OfflineFallbackLocationService extends LocationService {
  const _OfflineFallbackLocationService();

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return const LocationResult(
      status: LocationStatus.serviceDisabled,
      pesan: 'GPS nonaktif pada pengujian.',
    );
  }
}

void main() {
  group('ConnectivityService & ConnectivityProvider', () {
    test('hasInternetConnection mengembalikan false saat tidak ada antarmuka jaringan', () async {
      bool lookupCalled = false;
      final _StubConnectivityService service = _StubConnectivityService(
        results: const <ConnectivityResult>[ConnectivityResult.none],
        hostLookup: (String host) async {
          lookupCalled = true;
          return <InternetAddress>[InternetAddress.loopbackIPv4];
        },
      );

      expect(await service.hasInternetConnection(), isFalse);
      expect(lookupCalled, isFalse);
    });

    test('hasInternetConnection membedakan Wi-Fi tanpa internet (SocketException -> false)', () async {
      final _StubConnectivityService service = _StubConnectivityService(
        results: const <ConnectivityResult>[ConnectivityResult.wifi],
        hostLookup: (String host) async {
          throw const SocketException('Failed host lookup');
        },
      );

      expect(await service.hasInternetConnection(), isFalse);
    });

    test('hasInternetConnection mengembalikan true saat Wi-Fi aktif dan DNS berhasil', () async {
      final _StubConnectivityService service = _StubConnectivityService(
        results: const <ConnectivityResult>[ConnectivityResult.wifi],
        hostLookup: (String host) async {
          expect(host, 'google.com');
          return <InternetAddress>[InternetAddress.loopbackIPv4];
        },
      );

      expect(await service.hasInternetConnection(), isTrue);
    });

    test('ConnectivityProvider memperbarui isOnline otomatis saat stream berubah', () async {
      final _FakeConnectivityService fakeService =
          _FakeConnectivityService(onlineValue: true);
      final ConnectivityProvider provider =
          ConnectivityProvider(connectivityService: fakeService);

      await provider.initialize();
      expect(provider.isOnline, isTrue);

      fakeService.onlineValue = false;
      fakeService.emitResults(
        const <ConnectivityResult>[ConnectivityResult.none],
      );
      await Future<void>.delayed(Duration.zero);
      expect(provider.isOnline, isFalse);

      fakeService.onlineValue = true;
      fakeService.emitResults(
        const <ConnectivityResult>[ConnectivityResult.mobile],
      );
      await Future<void>.delayed(Duration.zero);
      expect(provider.isOnline, isTrue);

      provider.dispose();
      await fakeService.dispose();
    });
  });

  group('OfflineBanner & showOfflineWarning', () {
    testWidgets(
      'OfflineBanner muncul di semua tab MainNavigationScreen saat offline dan hilang setelah Cek Ulang online',
      (WidgetTester tester) async {
        final _FakeConnectivityService fakeService =
            _FakeConnectivityService(onlineValue: false);
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'offline_test_user',
            nama: 'Rina Wali',
            email: 'rina@example.com',
            role: AppUserModel.roleOrangTua,
            createdAt: DateTime(2026, 1, 1),
          ),
        );
        addTearDown(() async {
          authService.dispose();
          await fakeService.dispose();
        });

        await tester.pumpWidget(
          AyoSekolahApp(
            skipSplash: true,
            firestoreService: FirestoreService(forceLocalFallback: true),
            locationService: const _OfflineFallbackLocationService(),
            connectivityService: fakeService,
            authService: authService,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        expect(find.text(kOfflineBannerMessage), findsOneWidget);
        expect(find.text('Cek Ulang'), findsOneWidget);

        // Tetap tampil saat pindah ke tab Komparasi, PPDB Sandbox, & Profil
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Bandingkan'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline_banner')), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Simulasi'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline_banner')), findsOneWidget);

        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline_banner')), findsOneWidget);

        // Simulasikan koneksi pulih lalu tekan "Cek Ulang"
        fakeService.onlineValue = true;
        await tester.tap(find.byKey(const Key('offline_banner_retry_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsNothing);
        expect(find.text('Koneksi internet kembali terhubung.'), findsOneWidget);
      },
    );

    testWidgets(
      'showOfflineWarning menampilkan SnackBar default dan AlertDialog saat useDialog = true',
      (WidgetTester tester) async {
        final _FakeConnectivityService fakeService =
            _FakeConnectivityService(onlineValue: false);
        final ConnectivityProvider provider =
            ConnectivityProvider(connectivityService: fakeService, initialOnline: false);
        addTearDown(() async {
          provider.dispose();
          await fakeService.dispose();
        });

        await tester.pumpWidget(
          ChangeNotifierProvider<ConnectivityProvider>.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Builder(
                  builder: (BuildContext context) {
                    return Column(
                      children: <Widget>[
                        ElevatedButton(
                          onPressed: () => showOfflineWarning(
                            context,
                            actionName: 'Login',
                          ),
                          child: const Text('Show SnackBar'),
                        ),
                        ElevatedButton(
                          onPressed: () => showOfflineWarning(
                            context,
                            actionName: 'Upload Foto',
                            useDialog: true,
                          ),
                          child: const Text('Show Dialog'),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Show SnackBar'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline_warning_snackbar')), findsOneWidget);
        expect(find.textContaining('Login'), findsOneWidget);

        await tester.tap(find.text('Show Dialog'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline_warning_dialog')), findsOneWidget);
        expect(find.text('Tidak Ada Koneksi Internet'), findsOneWidget);
        expect(find.textContaining('Upload Foto'), findsOneWidget);
      },
    );
  });

  group('CloudinaryConstants & CloudinaryService', () {
    test('CloudinaryConstants menyimpan konfigurasi yang benar', () {
      expect(CloudinaryConstants.cloudName, 'x4dvinpt');
      expect(CloudinaryConstants.uploadPreset, 'ayo_sekolah_upload');
      expect(CloudinaryConstants.folder, 'ayo_sekolah');
      expect(
        CloudinaryConstants.imageUploadUrl,
        'https://api.cloudinary.com/v1_1/x4dvinpt/image/upload',
      );
    });

    test('uploadImage mengirim MultipartRequest dan mengembalikan secure_url', () async {
      final _FakeConnectivityService fakeConnectivity =
          _FakeConnectivityService(onlineValue: true);
      addTearDown(fakeConnectivity.dispose);

      Uri? capturedUri;
      String? capturedMethod;
      String capturedBody = '';

      final MockClient mockClient = MockClient((http.Request request) async {
        capturedUri = request.url;
        capturedMethod = request.method;
        capturedBody = utf8.decode(request.bodyBytes, allowMalformed: true);
        return http.Response(
          jsonEncode(<String, dynamic>{
            'secure_url':
                'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/gerbang.jpg',
          }),
          200,
        );
      });

      final CloudinaryService service = CloudinaryService(
        httpClient: mockClient,
        connectivityService: fakeConnectivity,
      );

      final XFile sampleFile = XFile.fromData(
        Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]),
        name: 'gerbang.jpg',
        path: 'gerbang.jpg',
      );

      final String secureUrl = await service.uploadImage(sampleFile);

      expect(
        secureUrl,
        'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/gerbang.jpg',
      );
      expect(capturedMethod, 'POST');
      expect(
        capturedUri.toString(),
        'https://api.cloudinary.com/v1_1/x4dvinpt/image/upload',
      );
      expect(capturedBody, contains('name="upload_preset"'));
      expect(capturedBody, contains('ayo_sekolah_upload'));
      expect(capturedBody, contains('name="folder"'));
      expect(capturedBody, contains('ayo_sekolah'));
      expect(capturedBody, contains('filename="gerbang.jpg"'));
    });

    test('uploadImage melempar CloudinaryUploadException saat offline', () async {
      final _FakeConnectivityService fakeConnectivity =
          _FakeConnectivityService(onlineValue: false);
      addTearDown(fakeConnectivity.dispose);

      final CloudinaryService service = CloudinaryService(
        connectivityService: fakeConnectivity,
      );
      final XFile sampleFile = XFile.fromData(
        Uint8List.fromList(<int>[1, 2, 3]),
        name: 'foto.jpg',
      );

      await expectLater(
        () => service.uploadImage(sampleFile),
        throwsA(
          isA<CloudinaryUploadException>()
              .having((CloudinaryUploadException e) => e.isOffline, 'isOffline', isTrue)
              .having(
                (CloudinaryUploadException e) => e.message,
                'message',
                contains('Tidak ada koneksi internet'),
              ),
        ),
      );
    });

    test('uploadImage melempar CloudinaryUploadException dengan detail pesan saat HTTP error', () async {
      final _FakeConnectivityService fakeConnectivity =
          _FakeConnectivityService(onlineValue: true);
      addTearDown(fakeConnectivity.dispose);

      final MockClient mockClient = MockClient((http.Request request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'error': <String, dynamic>{'message': 'Invalid upload preset'},
          }),
          400,
        );
      });

      final CloudinaryService service = CloudinaryService(
        httpClient: mockClient,
        connectivityService: fakeConnectivity,
      );
      final XFile sampleFile = XFile.fromData(
        Uint8List.fromList(<int>[1, 2, 3]),
        name: 'foto.jpg',
      );

      await expectLater(
        () => service.uploadImage(sampleFile),
        throwsA(
          isA<CloudinaryUploadException>()
              .having((CloudinaryUploadException e) => e.statusCode, 'statusCode', 400)
              .having(
                (CloudinaryUploadException e) => e.message,
                'message',
                contains('Invalid upload preset'),
              ),
        ),
      );
    });

    test('uploadImage menolak file gambar kosong', () async {
      final _FakeConnectivityService fakeConnectivity =
          _FakeConnectivityService(onlineValue: true);
      addTearDown(fakeConnectivity.dispose);

      final CloudinaryService service = CloudinaryService(
        connectivityService: fakeConnectivity,
      );
      final XFile emptyFile = XFile.fromData(Uint8List(0), name: 'kosong.jpg');

      await expectLater(
        () => service.uploadImage(emptyFile),
        throwsA(isA<CloudinaryUploadException>()),
      );
    });
  });
}
