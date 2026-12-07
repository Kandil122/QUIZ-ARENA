import 'package:provider/single_child_widget.dart';

import 'provider_bindings.dart';

List<SingleChildWidget> dataProviders({
  required bool useFakes,
  required ProviderBindings bindings,
}) => bindings.select(useFakes: useFakes);
