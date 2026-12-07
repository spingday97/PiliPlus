import 'package:PiliPlus/models/common/enum_with_label.dart';

enum SuperResolutionType with EnumWithLabel {
  disable('禁用'),
  efficiency('轻量锐化'),
  quality('动漫超分'),
  ;

  @override
  final String label;
  const SuperResolutionType(this.label);
}
