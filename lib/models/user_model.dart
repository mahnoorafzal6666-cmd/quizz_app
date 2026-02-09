class UserModel {
  final String uid;
  final String name;
  final String email;
  final String rollNo; // Humne naya add kiya tha
  final String? classID;
  final String role;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.rollNo,
    this.classID,
    required this.role,
  });

  // 1. To Map: Data ko Firestore mein save karne ke liye
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'rollNo': rollNo,
      'classID': classID,
      'role': role,
    };
  }

  // 2. From Map: Firestore ke data ko App mein use karne ke liye
  // ISKE MISSING HONE KI WAJAH SE ERROR AA RAHA THA
  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      rollNo: map['rollNo'] ?? '',
      classID: map['classID'],
      role: map['role'] ?? 'Student',
    );
  }
}
