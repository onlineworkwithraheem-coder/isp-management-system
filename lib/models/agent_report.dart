class AgentReport {
  final int? id;
  final String reportDate;
  final int agentId;
  final String agentName;
  final String fileName;
  final int totalRecords;
  final String payload;
  final String createdAt;

  const AgentReport({
    this.id,
    required this.reportDate,
    required this.agentId,
    required this.agentName,
    required this.fileName,
    required this.totalRecords,
    required this.payload,
    required this.createdAt,
  });

  factory AgentReport.fromMap(Map<String, dynamic> map) {
    return AgentReport(
      id: map['id'] as int?,
      reportDate: map['reportDate'] as String,
      agentId: map['agentId'] as int,
      agentName: map['agentName'] as String,
      fileName: map['fileName'] as String,
      totalRecords: map['totalRecords'] as int,
      payload: map['payload'] as String,
      createdAt: map['createdAt'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'reportDate': reportDate,
      'agentId': agentId,
      'agentName': agentName,
      'fileName': fileName,
      'totalRecords': totalRecords,
      'payload': payload,
      'createdAt': createdAt,
    };
  }
}
