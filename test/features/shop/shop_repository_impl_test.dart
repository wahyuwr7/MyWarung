import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/features/shop/data/repositories/shop_repository_impl.dart';
import 'package:my_warung/features/shop/domain/entities/shop.dart';

void main() {
  late AppDatabase db;
  late ShopRepositoryImpl repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = ShopRepositoryImpl(db);
  });

  tearDown(() => db.close());

  test('returns the default shop before anything is saved', () async {
    final shop = (await repo.getShop()).getRight().toNullable();

    expect(shop, ShopRepositoryImpl.defaultShop);
  });

  test('saving twice keeps a single, updated row', () async {
    const first = Shop(name: 'Warung Bu Sri', phoneNumber: '0812');
    await repo.updateShop(first);
    await repo.updateShop(first.copyWith(name: 'Warung Sri Rejeki'));

    final shop = (await repo.getShop()).getRight().toNullable();
    final rows = await db.select(db.shopProfiles).get();

    expect(shop?.name, 'Warung Sri Rejeki');
    expect(shop?.phoneNumber, '0812');
    expect(rows, hasLength(1));
  });

  test('the database refuses a second shop row', () async {
    final insertSecond = db.into(db.shopProfiles).insert(
          ShopProfilesCompanion.insert(
            id: const Value(2),
            name: 'Other',
            addressLine1: '',
            addressLine2: '',
            phoneNumber: '',
            upiId: '',
            footerText: '',
          ),
        );

    await expectLater(insertSecond, throwsA(anything));
  });
}
