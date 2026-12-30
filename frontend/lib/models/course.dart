class ScheduleSlot {
  final int dayOfWeek; // 1=周一 .. 7=周日
  final int beginSection;
  final int endSection;
  final List<int> weeks;
  final String weekText;
  final String place;

  const ScheduleSlot({
    required this.dayOfWeek,
    required this.beginSection,
    required this.endSection,
    this.weeks = const [],
    this.weekText = '',
    this.place = '',
  });

  factory ScheduleSlot.fromJson(Map<String, dynamic> json) => ScheduleSlot(
        dayOfWeek: _asInt(json['dayOfWeek']),
        beginSection: _asInt(json['beginSection']),
        endSection: _asInt(json['endSection']),
        weeks: (json['weeks'] is List)
            ? (json['weeks'] as List).map(_asInt).where((w) => w > 0).toList()
            : const [],
        weekText: json['weekText']?.toString() ?? '',
        place: json['place']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'dayOfWeek': dayOfWeek,
        'beginSection': beginSection,
        'endSection': endSection,
        'weeks': weeks,
        'weekText': weekText,
        'place': place,
      };
}

class CourseInfo {
  final String teachingClassId;
  final String courseName;
  final String teacherName;
  final String teachingPlace;
  final String classTime;
  final String classType;
  final String courseTypeName;
  final String courseTypeCode;
  final int classCapacity;
  final int numberOfSelected;
  final int numberOfFirstVolunteer;
  final String credit;
  final bool isConflict;
  final String conflictDesc;
  final bool isChosen;
  final bool isFull;
  final List<ScheduleSlot> scheduleSlots;
  String campus;

  CourseInfo({
    required this.teachingClassId,
    required this.courseName,
    required this.teacherName,
    required this.teachingPlace,
    this.classTime = '',
    this.courseTypeName = '',
    this.courseTypeCode = '',
    this.classCapacity = 0,
    this.numberOfSelected = 0,
    this.numberOfFirstVolunteer = 0,
    this.credit = '',
    this.isConflict = false,
    this.conflictDesc = '',
    this.isChosen = false,
    this.isFull = false,
    this.scheduleSlots = const [],
    required this.classType,
    this.campus = '',
  });

  factory CourseInfo.fromJson(Map<String, dynamic> json) => CourseInfo(
        teachingClassId: json['teachingClassId']?.toString() ?? '',
        courseName: json['courseName']?.toString() ?? '',
        teacherName: json['teacherName']?.toString() ?? '',
        teachingPlace: json['teachingPlace']?.toString() ?? '',
        classTime: json['classTime']?.toString() ?? '',
        courseTypeName: json['courseTypeName']?.toString() ?? '',
        courseTypeCode: json['courseTypeCode']?.toString() ?? '',
        classType: json['classType']?.toString() ?? '',
        campus: json['campus']?.toString() ?? '',
        classCapacity: _asInt(json['classCapacity']),
        numberOfSelected: _asInt(json['numberOfSelected']),
        numberOfFirstVolunteer: _asInt(json['numberOfFirstVolunteer']),
        credit: json['credit']?.toString() ?? '',
        isConflict: json['isConflict'] == true,
        conflictDesc: json['conflictDesc']?.toString() ?? '',
        isChosen: json['isChosen'] == true,
        isFull: json['isFull'] == true,
        scheduleSlots: (json['scheduleSlots'] is List)
            ? (json['scheduleSlots'] as List)
                .whereType<Map>()
                .map((e) => ScheduleSlot.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : const [],
      );

  Map<String, dynamic> toJson() => {
        'teachingClassId': teachingClassId,
        'courseName': courseName,
        'teacherName': teacherName,
        'teachingPlace': teachingPlace,
        'classTime': classTime,
        'classType': classType,
        'courseTypeName': courseTypeName,
        'courseTypeCode': courseTypeCode,
        'campus': campus,
        'classCapacity': classCapacity,
        'numberOfSelected': numberOfSelected,
        'numberOfFirstVolunteer': numberOfFirstVolunteer,
        'credit': credit,
        'isConflict': isConflict,
        'conflictDesc': conflictDesc,
        'isChosen': isChosen,
        'isFull': isFull,
        'scheduleSlots': scheduleSlots.map((e) => e.toJson()).toList(),
      };
}

class CapacityInfo {
  final String teachingClassId;
  final int selected;
  final int capacity;
  final bool hasRoom;
  final String error;

  const CapacityInfo({
    required this.teachingClassId,
    required this.selected,
    required this.capacity,
    required this.hasRoom,
    this.error = '',
  });

  factory CapacityInfo.fromJson(Map<String, dynamic> json) => CapacityInfo(
        teachingClassId: json['teachingClassId']?.toString() ?? '',
        selected: _asInt(json['selected']),
        capacity: _asInt(json['capacity']),
        hasRoom: json['hasRoom'] == true,
        error: json['error']?.toString() ?? '',
      );
}

class AppSettings {
  final int pollIntervalMs;
  final bool autoImeSwitch;

  const AppSettings({
    this.pollIntervalMs = 100,
    this.autoImeSwitch = true,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        pollIntervalMs: _asInt(json['pollIntervalMs'], fallback: 100)
            .clamp(100, 5000),
        autoImeSwitch: json['autoImeSwitch'] is bool
            ? json['autoImeSwitch'] as bool
            : true,
      );

  Map<String, dynamic> toJson() => {
        'pollIntervalMs': pollIntervalMs,
        'autoImeSwitch': autoImeSwitch,
      };
}

class BackendMeta {
  final String version;
  final String dataDir;
  final String configPath;
  final String logPath;
  final String studentCode;
  final String batchCode;
  final String batchType;
  final String campus;

  const BackendMeta({
    this.version = '',
    this.dataDir = '',
    this.configPath = '',
    this.logPath = '',
    this.studentCode = '',
    this.batchCode = '',
    this.batchType = '',
    this.campus = '',
  });

  factory BackendMeta.fromJson(Map<String, dynamic> json) => BackendMeta(
        version: json['version']?.toString() ?? '',
        dataDir: json['dataDir']?.toString() ?? '',
        configPath: json['configPath']?.toString() ?? '',
        logPath: json['logPath']?.toString() ?? '',
        studentCode: json['studentCode']?.toString() ?? '',
        batchCode: json['batchCode']?.toString() ?? '',
        batchType: json['batchType']?.toString() ?? '',
        campus: json['campus']?.toString() ?? '',
      );
}

class BatchInfo {
  final String code;
  final String name;
  final String canSelect;

  BatchInfo({required this.code, required this.name, required this.canSelect});

  factory BatchInfo.fromJson(Map<String, dynamic> json) => BatchInfo(
        code: json['code']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        canSelect: json['canSelect']?.toString() ?? '0',
      );
}

class SelectionStatus {
  final bool running;
  final int totalCourse;
  final List<int> flags;
  final int progress;
  final List<String> log;

  SelectionStatus({
    required this.running,
    required this.totalCourse,
    required this.flags,
    required this.progress,
    required this.log,
  });

  factory SelectionStatus.fromJson(Map<String, dynamic> json) =>
      SelectionStatus(
        running: json['running'] == true,
        totalCourse: _asInt(json['totalCourse']),
        flags: (json['flags'] is List)
            ? (json['flags'] as List).map(_asInt).toList()
            : const [],
        progress: _asInt(json['progress']),
        log: (json['log'] is List)
            ? (json['log'] as List).map((e) => e.toString()).toList()
            : const [],
      );
}

int _asInt(dynamic v, {int fallback = 0}) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim()) ?? fallback;
  return fallback;
}
