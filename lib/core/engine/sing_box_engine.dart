import '../models/telemetry_snapshot.dart';

abstract class SingBoxEngine {
  String get driverId;
  String get driverLabel;

  Future<bool> isAvailable();

  Future<String> getCoreVersion();

  Future<void> checkConfig(String configJson, {required String workDir});

  Future<void> start(String configJson, {required String workDir});

  Future<void> reload(String configJson, {required String workDir});

  Future<void> stop();

  Future<EngineRuntimeStatus> getStatus();

  Future<List<CoreLogEntry>> drainEngineLogs();
}
