import 'package:hive/hive.dart';

part 'cart_item_model.g.dart';

@HiveType(typeId: 3) // Pastikan TypeId '3' belum terpakai
class CartItemModel extends HiveObject {
  @HiveField(0)
  late String username; // Digunakan untuk memfilter item per pengguna

  @HiveField(1)
  late String ticketId; // ID unik tiket/lokasi

  @HiveField(2)
  late String ticketName; // Nama tiket

  @HiveField(3)
  late double pricePerTicket; // Harga satuan

  @HiveField(4)
  late int quantity; // Jumlah tiket

  @HiveField(5)
  late DateTime addedDate; // Tanggal penambahan

  CartItemModel({
    required this.username,
    required this.ticketId,
    required this.ticketName,
    required this.pricePerTicket,
    required this.quantity,
    required this.addedDate,
  });
}
