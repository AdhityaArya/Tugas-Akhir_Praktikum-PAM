// lib/screens/tabs/profile_tab.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart'; // <<< PERBAIKAN: IMPORT INI
import '/models/favorite_image.dart';
import '/models/user_model.dart';
import '/models/cart_item_model.dart';
import '/screens/image_detail_screen.dart';
import '/screens/edit_profile_screen.dart';

class ProfileTab extends StatelessWidget {
  final String username;
  const ProfileTab({super.key, required this.username});

  // ==========================================================
  // FUNGSI MANAJEMEN KERANJANG
  // ==========================================================

  // Fungsi untuk menghapus item dari keranjang
  void deleteCartItem(CartItemModel item) async {
    await item.delete();
  }

  // Fungsi untuk menampilkan dialog edit jumlah
  void editCartItemQuantity(BuildContext context, CartItemModel item) {
    int newQuantity = item.quantity;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Edit Jumlah ${item.ticketName}'),
          content: TextField(
            keyboardType: TextInputType.number,
            maxLength: 3,
            onChanged: (value) {
              final parsedQuantity = int.tryParse(value);
              if (parsedQuantity != null && parsedQuantity >= 0) {
                newQuantity = parsedQuantity;
              }
            },
            decoration: InputDecoration(
              hintText: 'Jumlah saat ini: ${item.quantity}',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () async {
                if (newQuantity > 0) {
                  item.quantity = newQuantity;
                  await item.save();
                } else {
                  // Jika jumlah diatur ke 0 atau kurang, hapus item
                  await item.delete();
                }
                Navigator.pop(context);
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }

  // ==========================================================
  // WIDGET BUILDER
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: Hive.box<UserModel>('userAccounts').listenable(),
      builder: (context, Box<UserModel> userBox, _) {
        final user = userBox.get(username);
        const idrRate = 16500.0;

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            // Header (Background dan Foto Profil)
            Container(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/background_profil.jpg'),
                  fit: BoxFit.cover,
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  EditProfileScreen(username: username),
                            ),
                          );
                        },
                        child: Stack(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 4),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 10,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 50,
                                backgroundColor: Colors.grey[300],
                                // MENGHILANGKAN FOTO ASSET DEFAULT
                                backgroundImage: user?.profileImagePath !=
                                            null &&
                                        user!.profileImagePath!.isNotEmpty
                                    ? FileImage(File(user.profileImagePath!))
                                    : null,
                                child: (user?.profileImagePath == null ||
                                        user!.profileImagePath!.isEmpty)
                                    ? Icon(Icons.person,
                                        size: 50,
                                        color: Colors.indigo.withOpacity(
                                            0.5)) // Placeholder Icon
                                    : null,
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 5,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.edit,
                                  color: Colors.indigo,
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        username,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.email ?? "$username@astroview.com",
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Informasi Detail Profil
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _buildInfoRow(
                        Icons.person_outline,
                        'Username',
                        username,
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(
                        Icons.email_outlined,
                        'Email',
                        user?.email ?? 'Belum diisi',
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(
                        Icons.phone_outlined,
                        'No. Telepon',
                        user?.phone ?? 'Belum diisi',
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Tombol Edit Profil
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: const Icon(Icons.edit, color: Colors.indigo),
                  title: const Text('Edit Profil'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            EditProfileScreen(username: username),
                      ),
                    );
                  },
                ),
              ),
            ),

            // ----------------------------------------------------------------------------------
            // BAGIAN KERANJANG TIKET
            // ----------------------------------------------------------------------------------
            ValueListenableBuilder(
              valueListenable: Hive.box<CartItemModel>('cart').listenable(),
              builder: (context, Box<CartItemModel> cartBox, _) {
                final userCart = cartBox.values
                    .where((item) => item.username == username)
                    .toList();

                final totalHargaUsd = userCart.fold<double>(0.0,
                    (sum, item) => sum + (item.pricePerTicket * item.quantity));

                final totalHargaIdr = totalHargaUsd * idrRate;

                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 12),
                        child: Text(
                          'Keranjang Tiket Pesanan',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      // Tampilkan status keranjang kosong
                      if (userCart.isEmpty)
                        Card(
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                'Keranjang Anda kosong. Tambahkan tiket dari tab Lokasi!',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          ),
                        )
                      else
                        // Tampilkan daftar item keranjang
                        ...userCart
                            .map(
                              (item) => Card(
                                elevation: 2,
                                margin: const EdgeInsets.only(bottom: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.all(12),
                                  title: Text('${item.ticketName}'),
                                  subtitle: Text(
                                      'Jumlah: x${item.quantity}\nTotal USD: \$${(item.pricePerTicket * item.quantity).toStringAsFixed(2)}'),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Tombol Edit Jumlah
                                      IconButton(
                                        icon: const Icon(Icons.edit,
                                            color: Colors.blue),
                                        onPressed: () =>
                                            editCartItemQuantity(context, item),
                                      ),
                                      // Tombol Hapus
                                      IconButton(
                                        icon: const Icon(Icons.delete,
                                            color: Colors.red),
                                        onPressed: () => deleteCartItem(item),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                            .toList(),

                      const SizedBox(height: 16),

                      // Rangkuman Total Harga
                      if (userCart.isNotEmpty)
                        Card(
                          elevation: 2,
                          color: Colors.indigo.shade100,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'TOTAL PEMBAYARAN:',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.indigo),
                                ),
                                Text(
                                  // Tampilkan total harga dalam IDR
                                  'Rp ${NumberFormat.currency(locale: 'id_ID', symbol: '', decimalDigits: 0).format(totalHargaIdr)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                      color: Colors.indigo),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

            const Divider(height: 30),

            // ----------------------------------------------------------------------------------
            // FAVORIT SECTION
            // ----------------------------------------------------------------------------------
            ValueListenableBuilder(
              valueListenable:
                  Hive.box<FavoriteImage>('favorites').listenable(),
              builder: (context, Box<FavoriteImage> box, _) {
                final favorites = box.values
                    .where((fav) => fav.username == username)
                    .toList();

                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 12),
                        child: Text(
                          'Gambar Favorit',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (favorites.isEmpty)
                        Card(
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                'Anda belum menyimpan gambar favorit.',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: favorites.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final fav = favorites[index];
                            return Card(
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(12),
                                leading: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    fav.url,
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                title: Text(
                                  fav.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(fav.date),
                                trailing: const Icon(Icons.arrow_forward_ios,
                                    size: 16),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => ImageDetailScreen(
                                        title: fav.title,
                                        url: fav.url,
                                        explanation: fav.explanation,
                                        date: fav.date,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }

  // Widget pendukung (Info Row)
  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.indigo),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
