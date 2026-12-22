import '../core/config/env_config.dart';
import '../core/network/api_client.dart';
import '../core/network/socket_service.dart';
import '../core/services/local_cache_service.dart';
import '../core/services/location_service.dart';
import '../core/services/secure_storage_service.dart';
import '../core/services/session_manager.dart';
import '../features/auth/data/datasources/auth_remote_data_source.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/auth/domain/usecases/auth_use_cases.dart';
import '../features/auth/presentation/controllers/auth_controller.dart';

/// Composition root: builds and owns every long-lived dependency.
///
/// Feature repositories and controllers added by the team are wired here (or in
/// a feature-level factory that takes [ApiClient]) so screens never construct
/// services themselves.
class AppDependencies {
  AppDependencies._({
    required this.env,
    required this.secureStorage,
    required this.sessionManager,
    required this.localCache,
    required this.locationService,
    required this.socketService,
    required this.apiClient,
    required this.authRepository,
    required this.authController,
  });

  final EnvConfig env;
  final SecureStorageService secureStorage;
  final SessionManager sessionManager;
  final LocalCacheService localCache;
  final LocationService locationService;
  final SocketService socketService;
  final ApiClient apiClient;
  final AuthRepository authRepository;
  final AuthController authController;

  static Future<AppDependencies> create({required EnvConfig env}) async {
    final secureStorage = SecureStorageService();
    final sessionManager = SessionManager(secureStorage);
    final localCache = LocalCacheService(secureStorage);
    final locationService = const GeolocatorLocationService();

    // Event names this app listens to. Persona apps override/extend this list.
    final socketService = SocketService(
      env: env,
      events: const [],
    );

    final apiClient = ApiClient(
      env: env,
      sessionManager: sessionManager,
      onTokenRotated: socketService.updateAuthToken,
    );

    final authRemote = AuthRemoteDataSource(apiClient);
    final authRepository = AuthRepositoryImpl(
      remoteDataSource: authRemote,
      sessionManager: sessionManager,
      cacheService: localCache,
      expectedRole: env.appRole,
    );
    final authUseCases = AuthUseCases(authRepository);
    final authController = AuthController(
      useCases: authUseCases,
      sessionManager: sessionManager,
      socketService: socketService,
      cacheService: localCache,
    );

    return AppDependencies._(
      env: env,
      secureStorage: secureStorage,
      sessionManager: sessionManager,
      localCache: localCache,
      locationService: locationService,
      socketService: socketService,
      apiClient: apiClient,
      authRepository: authRepository,
      authController: authController,
    );
  }

  Future<void> dispose() async {
    authController.dispose();
    await socketService.dispose();
  }
}
