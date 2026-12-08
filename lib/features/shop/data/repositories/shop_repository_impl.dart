import 'package:drift/drift.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/shop.dart';
import '../../domain/repositories/shop_repository.dart';

class ShopRepositoryImpl implements ShopRepository {
  ShopRepositoryImpl(this._db);

  final AppDatabase _db;

  /// Shown until the owner saves their own details.
  static const defaultShop = Shop(
    name: 'Nama Toko',
    addressLine1: '(Alamat)',
    addressLine2: '(Detail Alamat)',
    phoneNumber: '+6281234567890',
    upiId: 'email@mail.com',
    footerText: 'Terima kasih sudah berbelanja!!!',
  );

  @override
  Future<Either<Failure, Shop>> getShop() async {
    try {
      final row = await (_db.select(_db.shopProfiles)
            ..where((s) => s.id.equals(1)))
          .getSingleOrNull();
      if (row == null) return const Right(defaultShop);
      return Right(Shop(
        name: row.name,
        addressLine1: row.addressLine1,
        addressLine2: row.addressLine2,
        phoneNumber: row.phoneNumber,
        upiId: row.upiId,
        footerText: row.footerText,
      ));
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> updateShop(Shop shop) async {
    try {
      await _db.into(_db.shopProfiles).insertOnConflictUpdate(
            ShopProfilesCompanion.insert(
              id: const Value(1),
              name: shop.name,
              addressLine1: shop.addressLine1,
              addressLine2: shop.addressLine2,
              phoneNumber: shop.phoneNumber,
              upiId: shop.upiId,
              footerText: shop.footerText,
            ),
          );
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
