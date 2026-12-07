import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_providers.dart';
import '../api/ai_api.dart';

final aiApiProvider = Provider<AiApi>((ref) => HttpAiApi(ref.watch(apiClientProvider)));
