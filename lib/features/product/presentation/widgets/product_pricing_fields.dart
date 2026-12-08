import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/utils/app_validators.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/input_label.dart';

/// Holds the text of the price, cost and stock fields.
class ProductPricingControllers {
  ProductPricingControllers({int price = 0, int costPrice = 0, int stock = 0})
      : price = TextEditingController(
            text: price == 0 ? '' : formatThousands(price)),
        costPrice = TextEditingController(
            text: costPrice == 0 ? '' : formatThousands(costPrice)),
        stock = TextEditingController(text: '$stock');

  final TextEditingController price;
  final TextEditingController costPrice;
  final TextEditingController stock;

  int get priceValue => parseRupiah(price.text) ?? 0;
  int get costPriceValue => parseRupiah(costPrice.text) ?? 0;
  int get stockValue => int.tryParse(stock.text.trim()) ?? 0;

  void dispose() {
    price.dispose();
    costPrice.dispose();
    stock.dispose();
  }
}

/// Harga jual, harga modal (with the profit per item) and stok.
class ProductPricingFields extends StatelessWidget {
  const ProductPricingFields({super.key, required this.controllers});

  final ProductPricingControllers controllers;

  @override
  Widget build(BuildContext context) {
    final moneyFormatters = [
      FilteringTextInputFormatter.digitsOnly,
      RupiahInputFormatter(),
    ];
    const prefix = InputDecoration(
      prefixText: 'Rp ',
      prefixStyle: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w500, color: Colors.black),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const InputLabel(text: 'Harga Jual'),
        TextFormField(
          controller: controllers.price,
          keyboardType: TextInputType.number,
          inputFormatters: moneyFormatters,
          decoration: prefix.copyWith(hintText: '0'),
          validator: AppValidators.price,
        ),
        const SizedBox(height: 24),
        const InputLabel(text: 'Harga Modal (per barang)'),
        TextFormField(
          controller: controllers.costPrice,
          keyboardType: TextInputType.number,
          inputFormatters: moneyFormatters,
          decoration: prefix.copyWith(
            hintText: '0',
            helperText:
                'Harga beli dari supplier. Dipakai untuk menghitung laba.',
          ),
        ),
        // Live profit per item.
        ListenableBuilder(
          listenable:
              Listenable.merge([controllers.price, controllers.costPrice]),
          builder: (context, _) {
            final cost = controllers.costPriceValue;
            if (cost == 0) return const SizedBox(height: 8);
            final margin = controllers.priceValue - cost;
            return Padding(
              padding: const EdgeInsets.only(left: 4, top: 8),
              child: Text(
                'Laba per barang: ${formatRupiah(margin)}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: margin >= 0 ? Colors.green[700] : Colors.red,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        const InputLabel(text: 'Stok'),
        TextFormField(
          controller: controllers.stock,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(suffixText: 'pcs'),
          validator: AppValidators.stock,
        ),
      ],
    );
  }
}
