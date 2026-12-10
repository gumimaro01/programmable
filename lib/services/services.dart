import 'package:flutter/widgets.dart';

import 'ad_service.dart';
import 'purchase_service.dart';
import 'transfer_service.dart';

/// Outside services the screens use: ads, the store and data transfer.
/// Every one has a stub so the game runs without accounts or keys.
class AppServices {
  AppServices({
    AdService? ads,
    PurchaseService? purchases,
    TransferService? transfer,
  }) : ads = ads ?? StubAdService(),
       purchases = purchases ?? StubPurchaseService(),
       transfer = transfer ?? LocalTransferService();

  /// The services for a release build. Data transfer talks to Firebase
  /// only when `FIREBASE_PROJECT_ID` and `FIREBASE_API_KEY` are given with
  /// `--dart-define` (see [FirebaseConfig]); ads and the store are stubs
  /// until the owner's AdMob and store setup is done (see the TODOs in
  /// ad_service.dart and purchase_service.dart).
  factory AppServices.fromEnvironment() {
    final firebase = FirebaseConfig.fromEnvironment();
    return AppServices(
      transfer: firebase == null
          ? LocalTransferService()
          : FirestoreTransferService(firebase),
    );
  }

  final AdService ads;
  final PurchaseService purchases;
  final TransferService transfer;
}

/// Makes [AppServices] available to every screen below it.
class ServicesScope extends InheritedWidget {
  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ServicesScope>()!.services;

  @override
  bool updateShouldNotify(ServicesScope oldWidget) =>
      services != oldWidget.services;
}
