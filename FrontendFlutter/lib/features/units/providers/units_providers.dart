import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_providers.dart';
import '../api/units_api.dart';

final unitsApiProvider = Provider<UnitsApi>((ref) => HttpUnitsApi(ref.watch(apiClientProvider)));

/// Read again each time the screen opens, so it never shows a stale list.
final unitsProvider = FutureProvider.autoDispose<List<MeasurementUnit>>((ref) => ref.watch(unitsApiProvider).list());
