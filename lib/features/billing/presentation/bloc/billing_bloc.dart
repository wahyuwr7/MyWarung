import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/cart_item.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';
import 'package:my_warung/features/product/domain/usecases/product_usecases.dart';

part 'billing_event.dart';
part 'billing_state.dart';

class BillingBloc extends Bloc<BillingEvent, BillingState> {
  final GetProductByBarcodeUseCase getProductByBarcodeUseCase;

  BillingBloc({required this.getProductByBarcodeUseCase})
      : super(const BillingState()) {
    on<ScanBarcodeEvent>(_onScanBarcode);
    on<AddProductToCartEvent>(_onAddProductToCart);
    on<RemoveProductFromCartEvent>(_onRemoveProductFromCart);
    on<UpdateQuantityEvent>(_onUpdateQuantity);
    on<ClearCartEvent>(_onClearCart);
  }

  Future<void> _onScanBarcode(
      ScanBarcodeEvent event, Emitter<BillingState> emit) async {
    final result = await getProductByBarcodeUseCase(event.barcode);
    result.fold(
      (failure) =>
          _showError(emit, 'Produk tidak ditemukan: ${event.barcode}'),
      (product) {
        add(AddProductToCartEvent(product));
      },
    );
  }

  void _onAddProductToCart(
      AddProductToCartEvent event, Emitter<BillingState> emit) {
    final cleanState = state.copyWith(clearError: true);
    final product = event.product;

    final existingIndex = cleanState.cartItems
        .indexWhere((item) => item.product.id == product.id);
    final inCart =
        existingIndex >= 0 ? cleanState.cartItems[existingIndex].quantity : 0;
    if (inCart + 1 > product.stock) {
      _showError(emit, stockMessage(product, inCart));
      return;
    }

    if (existingIndex >= 0) {
      final items = List<CartItem>.from(cleanState.cartItems);
      // Keep the freshly scanned product so price and stock are current.
      items[existingIndex] =
          CartItem(product: product, quantity: inCart + 1);
      emit(cleanState.copyWith(cartItems: items));
    } else {
      emit(cleanState.copyWith(
          cartItems: [...cleanState.cartItems, CartItem(product: product)]));
    }
  }

  /// Why [product] can't go into the cart when [inCart] are already there.
  static String stockMessage(Product product, int inCart) {
    if (product.stock <= 0) return 'Stok ${product.name} habis';
    return 'Stok ${product.name} tinggal ${product.stock}'
        '${inCart > 0 ? ', semua sudah di keranjang' : ''}';
  }

  void _showError(Emitter<BillingState> emit, String message) {
    emit(state.copyWith(error: message));
    // Clear right away so the same error can be shown again.
    emit(state.copyWith(clearError: true));
  }

  void _onRemoveProductFromCart(
      RemoveProductFromCartEvent event, Emitter<BillingState> emit) {
    final updatedList = state.cartItems
        .where((item) => item.product.id != event.productId)
        .toList();
    emit(state.copyWith(cartItems: updatedList));
  }

  void _onUpdateQuantity(
      UpdateQuantityEvent event, Emitter<BillingState> emit) {
    if (event.quantity <= 0) {
      add(RemoveProductFromCartEvent(event.productId));
      return;
    }

    final index = state.cartItems
        .indexWhere((item) => item.product.id == event.productId);
    if (index >= 0) {
      final item = state.cartItems[index];
      if (event.quantity > item.product.stock) {
        _showError(emit, stockMessage(item.product, item.quantity));
        return;
      }
      final items = List<CartItem>.from(state.cartItems);
      items[index] = items[index].copyWith(quantity: event.quantity);
      emit(state.copyWith(cartItems: items));
    }
  }

  void _onClearCart(ClearCartEvent event, Emitter<BillingState> emit) {
    emit(const BillingState());
  }
}
