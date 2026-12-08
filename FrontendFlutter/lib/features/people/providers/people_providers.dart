import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../api/people_api.dart';
import '../data/reference_repository.dart';

final peopleApiProvider = Provider<PeopleApi>((ref) => HttpPeopleApi(ref.watch(apiClientProvider)));

final peopleNamesProvider =
    StreamProvider<Map<String, String>>((ref) => ref.watch(referenceRepositoryProvider).watchPeopleNames());

final householdsWithPeopleProvider =
    StreamProvider<List<HouseholdWithPeople>>((ref) => ref.watch(referenceRepositoryProvider).watchHouseholds());
