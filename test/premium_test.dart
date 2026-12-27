import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:y2eknt/premium.dart';

/// in_app_purchase_android 0.5.0 の restorePurchases と同じ順序で動く偽物:
/// ストアへの問い合わせを await したあと、結果を非同期ブロードキャストの
/// purchaseStream に流してから return する。
class _FakeStore extends InAppPurchasePlatform {
  _FakeStore({required this.owned});

  bool owned;
  final _controller = StreamController<List<PurchaseDetails>>.broadcast();

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _controller.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    await Future<void>.delayed(Duration.zero); // ストアへの問い合わせ
    _controller.add([
      if (owned)
        PurchaseDetails(
          productID: PremiumManager.productId,
          verificationData: PurchaseVerificationData(
            localVerificationData: '',
            serverVerificationData: '',
            source: 'google_play',
          ),
          transactionDate: null,
          status: PurchaseStatus.restored,
        ),
    ]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final store = _FakeStore(owned: false);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    // Android 実装の登録（ネイティブへの接続）を避けてから偽物に差し替える
    debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
    InAppPurchase.instance;
    debugDefaultTargetPlatformOverride = null;
    InAppPurchasePlatform.instance = store;
    // Play版（--dart-define=PLAY_STORE=true）ではアプリと同じく
    // purchaseStream の購読と起動時の復元が行われる
    await PremiumManager.instance.init();
    await Future<void>.delayed(Duration.zero);
  });

  setUp(() {
    store.owned = true;
    PremiumManager.instance.isPremium.value = false;
  });

  test('購入済みなら restore() が返った時点でプレミアムになっている', () async {
    final error = await PremiumManager.instance.restore();
    expect(error, isNull);
    expect(PremiumManager.instance.isPremium.value, isTrue);
  });

  test('未購入なら restore() 後もプレミアムにならない', () async {
    store.owned = false;
    final error = await PremiumManager.instance.restore();
    expect(error, isNull);
    expect(PremiumManager.instance.isPremium.value, isFalse);
  });
}
