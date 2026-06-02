import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/customer.dart';
import '../models/package.dart';
import '../models/agent_report.dart';

class DatabaseHelper {
  // Singleton instance to ensure only one instance of the database helper
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  // Getter for the database, initializes if null
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('rafiq_internet_db.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    // Open/Create the database and support schema migration
    return await openDatabase(
      path,
      version: 4,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT NOT NULL';
    const doubleType = 'REAL NOT NULL';

    // 1. Packages Table
    await db.execute('''
      CREATE TABLE packages ( 
        id $idType, 
        name $textType UNIQUE,
        description $textType,
        rate $doubleType
      )
    ''');

    // 2. Customers Table
    await db.execute('''
      CREATE TABLE customers ( 
        id $idType,
        customerId $textType UNIQUE,
        name $textType,
        phone $textType,
        address $textType,
        packageId $textType, 
        monthlyRate $doubleType,
        status $textType,
        expiryDate $textType,
        lastPaymentDate $textType,
        remainingBalance $doubleType,
        collectionDate $textType
      )
    ''');

    // 3. Users Table for role-based login
    await db.execute('''
      CREATE TABLE users (
        id $idType,
        username $textType UNIQUE,
        password $textType,
        role $textType,
        fullName $textType,
        phone $textType
      )
    ''');

    // 4. Agent Reports Table for imported daily agent files
    await db.execute('''
      CREATE TABLE agent_reports (
        id $idType,
        reportDate $textType,
        agentId INTEGER NOT NULL,
        agentName $textType,
        fileName $textType,
        totalRecords INTEGER NOT NULL,
        payload $textType,
        createdAt $textType
      )
    ''');

    await _insertDefaultUsers(db);
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS users (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          username TEXT NOT NULL UNIQUE,
          password TEXT NOT NULL,
          role TEXT NOT NULL,
          fullName TEXT NOT NULL,
          phone TEXT NOT NULL
        )
      ''');
      await _insertDefaultUsers(db);
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS agent_reports (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          reportDate TEXT NOT NULL,
          agentId INTEGER NOT NULL,
          agentName TEXT NOT NULL,
          fileName TEXT NOT NULL,
          totalRecords INTEGER NOT NULL,
          payload TEXT NOT NULL,
          createdAt TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 4) {
      await db.execute('''
        ALTER TABLE customers ADD COLUMN remainingBalance REAL NOT NULL DEFAULT 0.0
      ''');
      await db.execute('''
        ALTER TABLE customers ADD COLUMN collectionDate TEXT NOT NULL DEFAULT ''
      ''');
      await db.execute('''
        UPDATE customers SET collectionDate = expiryDate WHERE collectionDate = ''
      ''');
    }
  }

  Future<void> _insertDefaultUsers(Database db) async {
    final existing = await db.query('users', limit: 1);
    if (existing.isEmpty) {
      await db.insert('users', {
        'username': 'admin',
        'password': 'admin123',
        'role': 'admin',
        'fullName': 'Admin User',
        'phone': '03102353756',
      });
      await db.insert('users', {
        'username': 'agent',
        'password': 'agent123',
        'role': 'agent',
        'fullName': 'Field Agent',
        'phone': '0000000000',
      });
    }
  }

  // --- CRUD OPERATIONS ---

  // Create/Update/Read/Delete Packages
  Future<Package> createPackage(Package package) async {
    final db = await instance.database;
    final id = await db.insert('packages', package.toMap());
    return package.copyWith(id: id);
  }

  Future<List<Package>> readAllPackages() async {
    final db = await instance.database;
    final result = await db.query('packages', orderBy: 'name ASC');
    return result.map((json) => Package.fromMap(json)).toList();
  }

  Future<int> updatePackage(Package package) async {
    final db = await instance.database;
    return db.update(
      'packages',
      package.toMap(),
      where: 'id = ?',
      whereArgs: [package.id],
    );
  }

  Future<int> deletePackage(int id) async {
    final db = await instance.database;
    return await db.delete('packages', where: 'id = ?', whereArgs: [id]);
  }

  // Create/Read/Authenticate Users
  Future<int> createUser(Map<String, dynamic> user) async {
    final db = await instance.database;
    return await db.insert('users', user);
  }

  Future<Map<String, dynamic>?> readUserByUsername(String username) async {
    final db = await instance.database;
    final result = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [username],
      limit: 1,
    );
    return result.isNotEmpty ? result.first : null;
  }

  Future<Map<String, dynamic>?> readUserByRole(String role) async {
    final db = await instance.database;
    final result = await db.query(
      'users',
      where: 'role = ?',
      whereArgs: [role],
      limit: 1,
    );
    return result.isNotEmpty ? result.first : null;
  }

  Future<int> insertAgentReport(Map<String, dynamic> report) async {
    final db = await instance.database;
    return await db.insert('agent_reports', report);
  }

  Future<int> insertAgentReportObject(AgentReport report) async {
    final db = await instance.database;
    return await db.insert('agent_reports', report.toMap());
  }

  Future<List<Map<String, dynamic>>> readAllAgentReportsRaw() async {
    final db = await instance.database;
    return await db.query('agent_reports', orderBy: 'createdAt DESC');
  }

  Future<List<AgentReport>> readAllAgentReports() async {
    final raw = await readAllAgentReportsRaw();
    return raw.map((json) => AgentReport.fromMap(json)).toList();
  }

  Future<Map<String, dynamic>?> readUserById(int id) async {
    final db = await instance.database;
    final result = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return result.isNotEmpty ? result.first : null;
  }

  Future<Map<String, dynamic>?> authenticateUser(
    String username,
    String password,
  ) async {
    final db = await instance.database;
    final result = await db.query(
      'users',
      where: 'username = ? AND password = ?',
      whereArgs: [username, password],
      limit: 1,
    );
    return result.isNotEmpty ? result.first : null;
  }

  // Create/Update/Read/Delete Customers
  Future<Customer> createCustomer(Customer customer) async {
    final db = await instance.database;
    final id = await db.insert('customers', customer.toMap());
    return customer.copyWith(id: id);
  }

  Future<List<Customer>> readAllCustomers() async {
    final db = await instance.database;
    final result = await db.query('customers', orderBy: 'name ASC');
    return result.map((json) => Customer.fromMap(json)).toList();
  }

  Future<int> updateCustomer(Customer customer) async {
    final db = await instance.database;
    return db.update(
      'customers',
      customer.toMap(),
      where: 'id = ?',
      whereArgs: [customer.id],
    );
  }

  Future<int> deleteCustomer(int id) async {
    final db = await instance.database;
    return await db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }

  Future<Customer?> readCustomerByCustomerId(String customerId) async {
    final db = await instance.database;
    final result = await db.query(
      'customers',
      where: 'customerId = ?',
      whereArgs: [customerId],
      limit: 1,
    );
    return result.isNotEmpty ? Customer.fromMap(result.first) : null;
  }

  // Utility to find a single package by ID (used for Customer details)
  Future<Package?> readPackageById(int id) async {
    final db = await instance.database;
    final maps = await db.query(
      'packages',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return Package.fromMap(maps.first);
    }
    return null;
  }
}
