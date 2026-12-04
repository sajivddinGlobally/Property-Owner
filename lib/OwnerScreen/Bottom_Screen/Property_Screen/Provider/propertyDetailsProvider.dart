import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:property_care/OwnerScreen/Bottom_Screen/Home_screen/Provider/selectedPropertyProvider.dart';
import 'package:property_care/core/AuthService/AuthServiceProvider.dart';
import 'package:property_care/core/Data/Model/ResponseModel/propertyDetailsModel.dart';

final propertyDetailsProvider = FutureProvider.autoDispose<PropertyDetailsModel>((
  ref,
) async {
  final selectedPropertyId = ref.watch(selectedPropertyIdProvider);
  final service = ref.read(authServiceProvider);

  try {
    return await service.propertyDetails(propertyId: selectedPropertyId);
  } catch (e) {
    // Saved property id purani / galat ho (property hata di gayi, account badla,
    // ya nayi pending property) to default property ke saath dobara try karo -
    // Dashboard provider jaisa hi. Isse Property tab par "Something went wrong" nahi aata.
    if (selectedPropertyId == null) rethrow;
    log(
      "propertyDetailsProvider failed with propertyId $selectedPropertyId, retrying with null: $e",
    );
    final details = await service.propertyDetails(propertyId: null);
    final returnedId = details.data?.id;
    if (returnedId != null && returnedId != selectedPropertyId) {
      Future.microtask(() {
        ref.read(selectedPropertyIdProvider.notifier).state = returnedId;
        persistSelectedPropertyId(returnedId);
      });
    }
    return details;
  }
});
