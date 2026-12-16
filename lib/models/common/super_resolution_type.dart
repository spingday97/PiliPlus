import 'package:PiliPlus/models/common/enum_with_label.dart';

enum SuperResolutionType with EnumWithLabel {
  disable('禁用'),
  efficiency('轻量锐化'),
  quality('动漫超分'),
  filmCas('电影微锐+去色带'),
  fsr('FSR超分+去色带'),
  ;

  @override
  final String label;
  const SuperResolutionType(this.label);
}
