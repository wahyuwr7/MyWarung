part of 'billing_bloc.dart';

/// The cart at the cashier. Saving and printing happen in CheckoutCubit.
class BillingState extends Equatable {
  final List<CartItem> cartItems;
  final String? error;

  const BillingState({
    this.cartItems = const [],
    this.error,
  });

  int get totalAmount => cartItems.fold(0, (sum, item) => sum + item.total);

  int get itemCount => cartItems.fold(0, (sum, item) => sum + item.quantity);

  BillingState copyWith({
    List<CartItem>? cartItems,
    String? error,
    bool clearError = false,
  }) {
    return BillingState(
      cartItems: cartItems ?? this.cartItems,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [cartItems, error];
}
