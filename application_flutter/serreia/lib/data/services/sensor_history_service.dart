
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

import '../models/sensor_data.dart';

class SensorHistoryService {
  Database? _database;
  DateTime? _lastSavedAt;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'serre_ia_history.db');

    _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE sensor_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            temperature REAL NOT NULL,
            humidity REAL NOT NULL,
            soilMoisture REAL NOT NULL,
            pumpOn INTEGER NOT NULL,
            fanOn INTEGER NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');
      },
    );

    return _database!;
  }

  Future<bool> saveMeasurement(SensorData data) async {
    if (!data.isValid) return false;

    final now = DateTime.now();

    if (_lastSavedAt != null &&
        now.difference(_lastSavedAt!).inSeconds < 60) {
      return false;
    }

    final db = await database;

    await db.insert('sensor_history', {
      'temperature': data.temperature,
      'humidity': data.humidity,
      'soilMoisture': data.soilMoisture,
      'pumpOn': data.pumpOn ? 1 : 0,
      'fanOn': data.fanOn ? 1 : 0,
      'timestamp': data.receivedAt.toIso8601String(),
    });

    _lastSavedAt = now;

    await db.delete(
      'sensor_history',
      where: 'timestamp < ?',
      whereArgs: [
        DateTime.now()
            .subtract(const Duration(days: 30))
            .toIso8601String(),
      ],
    );

    return true;
  }

  Future<List<SensorData>> getHistory({DateTime? from}) async {
    final db = await database;

    final rows = await db.query(
      'sensor_history',
      where: from == null ? null : 'timestamp >= ?',
      whereArgs: from == null ? null : [from.toIso8601String()],
      orderBy: 'timestamp ASC',
      limit: 50000,
    );

    return rows.map((row) {
      return SensorData(
        temperature: (row['temperature'] as num).toDouble(),
        humidity: (row['humidity'] as num).toDouble(),
        soilMoisture: (row['soilMoisture'] as num).toDouble(),
        pumpOn: row['pumpOn'] == 1,
        fanOn: row['fanOn'] == 1,
        receivedAt: DateTime.parse(row['timestamp'] as String),
      );
    }).toList();
  }

  Future<void> clearHistory() async {
    final db = await database;
    await db.delete('sensor_history');
    _lastSavedAt = null;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
