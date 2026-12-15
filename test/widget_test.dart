import 'dart:convert';

import 'package:dropit_app/main.dart';
import 'package:dropit_app/models/activity_history.dart';
import 'package:dropit_app/models/category.dart';
import 'package:dropit_app/models/order.dart';
import 'package:dropit_app/models/product.dart';
import 'package:dropit_app/models/purchase_transaction.dart';
import 'package:dropit_app/models/user.dart';
import 'package:dropit_app/screens/admin/admin_activity_screen.dart';
import 'package:dropit_app/screens/admin/admin_dashboard_view.dart';
import 'package:dropit_app/screens/admin/admin_users_screen.dart';
import 'package:dropit_app/screens/auth/login_screen.dart';
import 'package:dropit_app/screens/auth/onboarding_screen.dart';
import 'package:dropit_app/screens/auth/splash_screen.dart';
import 'package:dropit_app/screens/dashboard/dashboard_screen.dart';
import 'package:dropit_app/screens/orders/checkout_screen.dart';
import 'package:dropit_app/screens/orders/purchase_detail_screen.dart';
import 'package:dropit_app/screens/products/product_detail_screen.dart';
import 'package:dropit_app/screens/profile/photo_crop_screen.dart';
import 'package:dropit_app/screens/profile/profile_screen.dart';
import 'package:dropit_app/services/api_service.dart';
import 'package:dropit_app/widgets/mola_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'SplashScreen animates to OnboardingScreen, then DashboardScreen guest mode, Profile, and LoginScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(const DropItApp());
      expect(find.byType(SplashScreen), findsOneWidget);

      await tester.pumpAndSettle(const Duration(milliseconds: 2200));
      expect(find.byType(OnboardingScreen), findsOneWidget);

      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('Halo!'), findsOneWidget);

      await tester.tap(find.byTooltip('Profil'));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
      expect(find.text('Belum Masuk Akun'), findsOneWidget);

      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Kata Sandi'), findsOneWidget);
    },
  );

  test('User.fromJson parses Mola API admin login and profile payloads', () {
    final loginAdmin = User.fromJson({
      'id': 1,
      'name': 'Admin Toko Demo',
      'email': 'admin@tokodemo.test',
      'phone': '081234567890',
      'role': 'admin',
      'is_active': true,
    });

    expect(loginAdmin.id, 1);
    expect(loginAdmin.fullName, 'Admin Toko Demo');
    expect(loginAdmin.firstName, 'Admin');
    expect(loginAdmin.lastName, 'Toko Demo');
    expect(loginAdmin.username, 'admin');
    expect(loginAdmin.email, 'admin@tokodemo.test');
    expect(loginAdmin.role, 'admin');
    expect(loginAdmin.isAdmin, isTrue);

    final profileUser = User.fromJson({
      'user': {
        'id': 14,
        'name': 'Budi Santoso',
        'email': 'budi@example.com',
        'phone': '081234567890',
        'role': 'customer',
        'is_active': true,
      },
      'profile': {
        'id': 3,
        'user_id': 14,
        'full_name': 'Budi Santoso',
        'gender': 'male',
        'birth_date': '1998-05-14',
        'address': 'Jl. Melati No. 10',
        'city': 'Jakarta',
        'province': 'DKI Jakarta',
        'postal_code': '12345',
        'avatar': null,
      },
    });

    expect(profileUser.fullName, 'Budi Santoso');
    expect(profileUser.gender, 'male');
    expect(profileUser.birthDate, '1998-05-14');
    expect(profileUser.isAdmin, isFalse);
    expect(
      profileUser.address,
      'Jl. Melati No. 10, Jakarta, DKI Jakarta, 12345',
    );
  });

  test(
    'Successful login history is stored per user and survives logout',
    () async {
      SharedPreferences.setMockInitialValues({});

      await ApiService.recordSuccessfulLogin(userId: 14);
      await ApiService.recordSuccessfulLogin(userId: 14);
      await ApiService.recordSuccessfulLogin(userId: 21);

      final userHistory = await ApiService.getLocalLoginHistories(userId: 14);
      final otherUserHistory = await ApiService.getLocalLoginHistories(
        userId: 21,
      );

      expect(userHistory, hasLength(2));
      expect(userHistory.map((item) => item.activity), everyElement('login'));
      expect(
        userHistory.map((item) => item.description),
        everyElement('Login berhasil'),
      );
      expect(otherUserHistory, hasLength(1));

      await ApiService.logout();

      expect(await ApiService.getLocalLoginHistories(userId: 14), hasLength(2));
    },
  );

  test('Product.fromJson parses Mola API product payload', () {
    final product = Product.fromJson({
      'id': 1,
      'category': {'id': 1, 'name': 'Elektronik', 'slug': 'elektronik'},
      'name': 'Samsung Galaxy A55',
      'sku': 'HP-SAM-A55-001',
      'description': 'Smartphone Samsung Galaxy A55',
      'price': '5499000.00',
      'stock': 25,
      'image_url': null,
    });

    expect(product.id, 1);
    expect(product.categoryId, 1);
    expect(product.title, 'Samsung Galaxy A55');
    expect(product.category, 'Elektronik');
    expect(product.sku, 'HP-SAM-A55-001');
    expect(product.brand, 'HP-SAM-A55-001');
    expect(product.hargaRupiah, 5499000);
    expect(product.hargaText, 'Rp5.499.000');

    final category = Category.fromJson({
      'id': 2,
      'name': 'Peralatan Rumah',
      'slug': 'peralatan-rumah',
      'description': 'Produk kebutuhan rumah tangga',
      'image': null,
      'is_active': true,
    });
    expect(category.id, 2);
    expect(category.name, 'Peralatan Rumah');
    expect(category.slug, 'peralatan-rumah');
    expect(category.isActive, isTrue);

    final cartItem = Order.fromMolaCartItem({
      'id': 11,
      'product': {
        'id': 1,
        'name': 'Samsung Galaxy A55',
        'sku': 'HP-SAM-A55-001',
        'image_url': null,
      },
      'quantity': 2,
      'price': '5499000.00',
    });
    expect(cartItem.id, 11);
    expect(cartItem.productId, 1);
    expect(cartItem.title, 'Samsung Galaxy A55');
    expect(cartItem.hargaSatuan, 5499000);
    expect(cartItem.totalHarga, 10998000);
    expect(cartItem.totalText, 'Rp10.998.000');

    final history = ActivityHistory.fromJson({
      'id': 21,
      'activity': 'login',
      'description': 'User login',
      'created_at': '2026-12-08T10:00:00.000000Z',
    });
    expect(history.id, 21);
    expect(history.activity, 'login');
    expect(history.description, 'User login');
  });

  testWidgets('DashboardScreen displays admin panel and opens profile', (
    WidgetTester tester,
  ) async {
    final sampleAdmin = User(
      id: 1,
      username: 'admin',
      email: 'admin@tokodemo.test',
      firstName: 'Admin',
      lastName: 'Toko',
      image: '',
      phone: '08123456789',
      gender: 'male',
      birthDate: '2001-01-15',
      role: 'admin',
      address: 'Jakarta',
    );

    SharedPreferences.setMockInitialValues({
      'access_token': '1|sampletoken',
      'user_id': 1,
      'user_role': 'admin',
    });

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(initialUser: sampleAdmin)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AdminDashboardView), findsOneWidget);
    expect(find.text('Halo, Admin!'), findsOneWidget);
    expect(find.text('ADMIN'), findsOneWidget);
    expect(find.text('MENU ADMIN'), findsOneWidget);
    expect(find.text('Ringkasan'), findsOneWidget);
    expect(find.text('Kelola Produk'), findsOneWidget);
    expect(find.text('Kelola Kategori'), findsOneWidget);
    expect(find.text('Riwayat Aktivitas'), findsOneWidget);
    expect(find.text('Pengguna'), findsOneWidget);
    expect(find.text('Pengguna Saat Ini'), findsOneWidget);
    expect(find.text('Pembelian QRIS'), findsOneWidget);
    expect(find.text('Aksi Cepat Admin'), findsNothing);
    expect(find.text('Tambah Produk'), findsNothing);
    expect(find.text('Tambah Kategori'), findsNothing);

    await tester.tap(find.byTooltip('Lihat Katalog Toko'));
    await tester.pumpAndSettle();
    expect(find.text('TOKO'), findsOneWidget);
    expect(find.textContaining('Katalog Produk'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali ke Panel Admin'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminDashboardView), findsOneWidget);

    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('DashboardScreen hides admin controls for customer role', (
    WidgetTester tester,
  ) async {
    final sampleCustomer = User(
      id: 14,
      username: 'budi',
      email: 'budi@example.com',
      firstName: 'Budi',
      lastName: 'Santoso',
      image: '',
      role: 'customer',
    );

    SharedPreferences.setMockInitialValues({
      'access_token': '2|customertoken',
      'user_id': 14,
      'user_role': 'customer',
    });

    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(initialUser: sampleCustomer)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Halo, Budi!'), findsOneWidget);
    expect(find.text('ADMIN'), findsNothing);
    expect(find.byType(AdminDashboardView), findsNothing);
    expect(find.text('Kelola Produk'), findsNothing);
    expect(find.text('Kelola Kategori'), findsNothing);
  });

  testWidgets('MolaNetworkImage uses SvgPicture for .svg and Image for .jpg', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MolaNetworkImage(
                url: 'https://mola.forloop.my.id/storage/products/demo.svg',
              ),
              MolaNetworkImage(
                url: 'https://mola.forloop.my.id/storage/products/demo.jpg',
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('PhotoCropScreen renders interactive crop controls', (
    WidgetTester tester,
  ) async {
    final samplePng = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );

    await tester.pumpWidget(
      MaterialApp(home: PhotoCropScreen(imageBytes: samplePng)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Atur & Crop Foto'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.byTooltip('Putar 90°'), findsOneWidget);
    expect(find.text('Gunakan Foto'), findsOneWidget);
  });

  testWidgets(
    'ProductDetailScreen limits quantity to stock and opens CheckoutScreen QRIS',
    (WidgetTester tester) async {
      final sampleProduct = Product(
        id: 1,
        title: 'Langganan Weverse BTS',
        sku: 'TK-BTS-001',
        description: 'Langganan akun weverse berlaku selamanya',
        price: 1000000000,
        stock: 5,
        category: 'Elektronik',
      );

      await tester.pumpWidget(
        MaterialApp(home: ProductDetailScreen(product: sampleProduct)),
      );
      await tester.pump();

      expect(find.byTooltip('Tambah ke Keranjang'), findsOneWidget);
      expect(find.text('Beli Sekarang'), findsOneWidget);

      final increaseButton = find.byIcon(Icons.add_circle_outline);
      for (var i = 0; i < sampleProduct.stock - 1; i++) {
        await tester.tap(increaseButton);
        await tester.pump();
      }

      expect(find.text('${sampleProduct.stock}'), findsOneWidget);
      await tester.tap(increaseButton);
      await tester.pump();
      expect(find.text('${sampleProduct.stock}'), findsOneWidget);
      expect(
        find.text(
          'Jumlah maksimal untuk produk ini adalah ${sampleProduct.stock}.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Beli Sekarang'));
      await tester.pumpAndSettle();

      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(find.text('Checkout QRIS'), findsOneWidget);
      expect(find.text('Pembayaran QRIS'), findsOneWidget);
      expect(find.text('DROPIT STORE'), findsOneWidget);
    },
  );

  test(
    'QRIS purchase and user tracking persist across logout for admin monitoring',
    () async {
      SharedPreferences.setMockInitialValues({});

      final customer = User(
        id: 14,
        username: 'budi_santoso',
        email: 'budi@example.com',
        firstName: 'Budi',
        lastName: 'Santoso',
        image: '',
        role: 'customer',
      );

      await ApiService.upsertTrackedUser(customer, incrementLogin: true);
      await ApiService.recordSuccessfulLogin(userId: 14, user: customer);

      final tx = await ApiService.completeQrisPurchase(
        buyerOverride: customer,
        note: 'Packing aman',
        items: const [
          PurchaseItem(
            productId: 10,
            productTitle: 'Keyboard Mekanik',
            sku: 'KB-01',
            category: 'Elektronik',
            unitPrice: 450000,
            quantity: 2,
          ),
        ],
      );

      expect(tx.paymentMethod, 'QRIS');
      expect(tx.paymentStatus, 'Lunas');
      expect(tx.username, 'budi_santoso');
      expect(tx.totalQuantity, 2);
      expect(tx.totalAmount, 900000);

      await ApiService.logout();

      final trackedUsers = await ApiService.getTrackedUsers();
      expect(trackedUsers, hasLength(1));
      expect(trackedUsers.first.username, 'budi_santoso');
      expect(trackedUsers.first.loginCount, 1);

      final txs = await ApiService.getAllPurchaseTransactions();
      expect(txs, hasLength(1));
      expect(txs.first.id, tx.id);

      final feed = await ApiService.getAdminActivityFeed();
      expect(feed, hasLength(2));
      expect(feed.first.isPurchase, isTrue);
      expect(feed.first.username, 'budi_santoso');
      expect(feed.first.transactionId, tx.id);
      expect(feed.last.isLogin, isTrue);
      expect(feed.last.username, 'budi_santoso');
    },
  );

  testWidgets(
    'CheckoutScreen completes QRIS payment and shows PurchaseDetailScreen',
    (WidgetTester tester) async {
      final customer = User(
        id: 22,
        username: 'rani_putri',
        email: 'rani@example.com',
        firstName: 'Rani',
        lastName: 'Putri',
        image: '',
        role: 'customer',
      );

      SharedPreferences.setMockInitialValues({
        'access_token': '2|ranitoken',
        'user_id': 22,
        'user_role': 'customer',
        'cached_user': jsonEncode(customer.toJson()),
      });

      final product = Product(
        id: 7,
        title: 'Headphone Wireless Pro',
        sku: 'HP-WRL-07',
        description: 'Audio jernih',
        price: 350000,
        stock: 8,
        category: 'Elektronik',
      );

      await tester.pumpWidget(
        MaterialApp(home: CheckoutScreen(product: product, quantity: 3)),
      );
      await tester.pumpAndSettle();

      expect(find.text('@rani_putri'), findsOneWidget);
      expect(find.text('3 produk • Rp1.050.000'), findsOneWidget);

      await tester.tap(find.text('Bayar QRIS'));
      await tester.pumpAndSettle();

      expect(find.byType(PurchaseDetailScreen), findsOneWidget);
      expect(find.text('Pembayaran QRIS Berhasil'), findsOneWidget);
      expect(find.text('@rani_putri'), findsNWidgets(2));
      expect(find.text('Headphone Wireless Pro'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('3 produk'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('3 produk'), findsOneWidget);
      expect(find.text('Rp1.050.000'), findsNWidgets(2));
    },
  );

  testWidgets(
    'AdminDashboardView displays users count, login & QRIS activity, and opens PurchaseDetailScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'access_token': '1|admintoken',
        'user_id': 1,
        'user_role': 'admin',
      });

      final customer1 = User(
        id: 14,
        username: 'budi_santoso',
        email: 'budi@example.com',
        firstName: 'Budi',
        lastName: 'Santoso',
        image: '',
        role: 'customer',
      );
      final customer2 = User(
        id: 15,
        username: 'siti_aminah',
        email: 'siti@example.com',
        firstName: 'Siti',
        lastName: 'Aminah',
        image: '',
        role: 'customer',
      );
      final admin = User(
        id: 1,
        username: 'admin',
        email: 'admin@tokodemo.test',
        firstName: 'Admin',
        lastName: 'Toko',
        image: '',
        role: 'admin',
      );

      await ApiService.upsertTrackedUser(customer1, incrementLogin: true);
      await ApiService.recordSuccessfulLogin(userId: 14, user: customer1);
      await ApiService.upsertTrackedUser(customer2, incrementLogin: true);
      await ApiService.completeQrisPurchase(
        buyerOverride: customer2,
        items: const [
          PurchaseItem(
            productId: 99,
            productTitle: 'Mouse Gaming RGB',
            sku: 'MS-RGB-99',
            category: 'Aksesoris',
            unitPrice: 250000,
            quantity: 2,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(home: DashboardScreen(initialUser: admin)),
      );
      await tester.pumpAndSettle();

      expect(find.text('3'), findsOneWidget);
      expect(find.text('2 Customer • 1 Admin'), findsOneWidget);

      await tester.tap(find.text('Riwayat Aktivitas'));
      await tester.pumpAndSettle();
      expect(find.byType(AdminActivityScreen), findsOneWidget);
      expect(find.text('@siti_aminah'), findsOneWidget);
      expect(find.text('@budi_santoso'), findsOneWidget);

      await tester.tap(find.text('@siti_aminah'));
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseDetailScreen), findsOneWidget);
      expect(find.text('Mouse Gaming RGB'), findsOneWidget);
      expect(find.text('@siti_aminah'), findsNWidgets(2));

      await tester.scrollUntilVisible(
        find.text('Kembali'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Kembali'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pengguna'));
      await tester.pumpAndSettle();
      expect(find.byType(AdminUsersScreen), findsOneWidget);
      expect(find.text('3 Pengguna'), findsOneWidget);
      expect(find.text('Siti Aminah'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Budi Santoso'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(AdminUsersScreen),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      expect(find.text('Budi Santoso'), findsOneWidget);
    },
  );

  testWidgets(
    'AdminDashboardView uses Drawer sidebar on narrow mobile screens',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'access_token': '1|admintoken',
        'user_id': 1,
        'user_role': 'admin',
      });

      final admin = User(
        id: 1,
        username: 'admin',
        email: 'admin@tokodemo.test',
        firstName: 'Admin',
        lastName: 'Toko',
        image: '',
        role: 'admin',
      );

      await tester.pumpWidget(
        MaterialApp(home: DashboardScreen(initialUser: admin)),
      );
      await tester.pumpAndSettle();

      expect(find.text('MENU ADMIN'), findsNothing);
      final drawerButton = find.byTooltip('Open navigation menu');
      expect(drawerButton, findsOneWidget);

      await tester.tap(drawerButton);
      await tester.pumpAndSettle();

      expect(find.text('MENU ADMIN'), findsOneWidget);
      await tester.tap(find.text('Pengguna'));
      await tester.pumpAndSettle();

      expect(find.byType(AdminUsersScreen), findsOneWidget);
      expect(find.text('Banyak Pengguna Saat Ini'), findsOneWidget);
    },
  );
}
