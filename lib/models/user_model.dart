import 'package:hive/hive.dart';

part 'user_model.g.dart';

@HiveType(typeId: 1) // ← UBAH DARI 0 MENJADI 1
class UserModel extends HiveObject {
  @HiveField(0)
  late String username;

  @HiveField(1)
  late String hashedPassword;

  @HiveField(2)
  late String salt;

  @HiveField(3)
  String? email;

  @HiveField(4)
  String? phone;

  @HiveField(5)
  String? profileImagePath;

  UserModel({
    required this.username,
    required this.hashedPassword,
    required this.salt,
    this.email,
    this.phone,
    this.profileImagePath,
  });
}
