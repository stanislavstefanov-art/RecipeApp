import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_providers.dart';
import '../data/reference_repository.dart';

final householdsWithPeopleProvider =
    StreamProvider<List<HouseholdWithPeople>>((ref) => ref.watch(referenceRepositoryProvider).watchHouseholds());
