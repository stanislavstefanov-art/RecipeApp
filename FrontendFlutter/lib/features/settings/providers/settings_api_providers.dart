import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_providers.dart';
import '../api/user_data_api.dart';

final userDataApiProvider = Provider<UserDataApi>((ref) => HttpUserDataApi(ref.watch(apiClientProvider)));
