import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../billing/domain/entities/cart_item.dart';
import '../../../customer/domain/entities/customer.dart';
import '../../../settings/domain/repositories/printer_repository.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/entities/payment_method.dart';
import '../../domain/entities/sale.dart';
import '../../domain/usecases/sale_usecases.dart';

enum CheckoutStatus { editing, saving, completed }

class CheckoutState extends Equatable {
  const CheckoutState({
    this.method = PaymentMethod.cash,
    this.amountPaid = 0,
    this.customer,
    this.status = CheckoutStatus.editing,
    this.sale,
    this.isPrinting = false,
    this.message,
    this.messageIsError = false,
  });

  final PaymentMethod method;

  /// Cash handed over by the customer.
  final int amountPaid;

  /// Chosen customer for kasbon.
  final CustomerBalance? customer;
  final CheckoutStatus status;

  /// The saved sale, once completed.
  final Sale? sale;
  final bool isPrinting;

  /// One-off message for a snackbar.
  final String? message;
  final bool messageIsError;

  /// Whether the form can be submitted for a cart of [total].
  bool canSubmit(int total) => switch (method) {
        PaymentMethod.cash => amountPaid >= total,
        PaymentMethod.qris => true,
        PaymentMethod.kasbon => customer != null,
      };

  CheckoutState copyWith({
    PaymentMethod? method,
    int? amountPaid,
    CustomerBalance? customer,
    bool clearCustomer = false,
    CheckoutStatus? status,
    Sale? sale,
    bool? isPrinting,
    String? message,
    bool messageIsError = false,
  }) {
    return CheckoutState(
      method: method ?? this.method,
      amountPaid: amountPaid ?? this.amountPaid,
      customer: clearCustomer ? null : (customer ?? this.customer),
      status: status ?? this.status,
      sale: sale ?? this.sale,
      isPrinting: isPrinting ?? this.isPrinting,
      message: message,
      messageIsError: messageIsError,
    );
  }

  @override
  List<Object?> get props => [
        method,
        amountPaid,
        customer,
        status,
        sale,
        isPrinting,
        message,
        messageIsError,
      ];
}

class CheckoutCubit extends Cubit<CheckoutState> {
  CheckoutCubit({
    required this.completeSale,
    required this.printerRepository,
  }) : super(const CheckoutState());

  final CompleteSaleUseCase completeSale;
  final PrinterRepository printerRepository;

  void selectMethod(PaymentMethod method) =>
      emit(state.copyWith(method: method));

  void setAmountPaid(int amount) => emit(state.copyWith(amountPaid: amount));

  void selectCustomer(CustomerBalance? customer) => emit(customer == null
      ? state.copyWith(clearCustomer: true)
      : state.copyWith(customer: customer));

  /// Saves the sale. On success the state holds the [Sale] and the caller
  /// should clear the cart.
  Future<void> submit(List<CartItem> items) async {
    if (state.status != CheckoutStatus.editing) return;
    emit(state.copyWith(status: CheckoutStatus.saving));

    final result = await completeSale(NewSale(
      lines: [
        for (final item in items)
          SaleLine(
            productId: item.product.id,
            productName: item.product.name,
            unitPrice: item.product.price,
            unitCost: item.product.costPrice,
            quantity: item.quantity,
          ),
      ],
      paymentMethod: state.method,
      amountPaid: state.amountPaid,
      customerId: state.method == PaymentMethod.kasbon
          ? state.customer?.customer.id
          : null,
    ));

    emit(result.fold(
      (f) => state.copyWith(
          status: CheckoutStatus.editing,
          message: f.message,
          messageIsError: true),
      (sale) => state.copyWith(status: CheckoutStatus.completed, sale: sale),
    ));
  }

  Future<void> printReceipt(Shop shop) async {
    final sale = state.sale;
    if (sale == null || state.isPrinting) return;
    emit(state.copyWith(isPrinting: true));
    final error = await printerRepository.printSale(shop, sale);
    emit(state.copyWith(
      isPrinting: false,
      message: error ?? 'Struk dicetak',
      messageIsError: error != null,
    ));
  }
}
