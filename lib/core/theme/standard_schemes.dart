import 'package:flex_color_scheme/flex_color_scheme.dart';

/// Curated list of [FlexScheme] values surfaced in the theme picker.
/// Ordered from most popular / recognizable to more niche.
const List<FlexScheme> kStandardSchemes = [
  FlexScheme.deepBlue,
  FlexScheme.material,
  FlexScheme.materialHc,
  FlexScheme.blue,
  FlexScheme.indigo,
  FlexScheme.hippieBlue,
  FlexScheme.aquaBlue,
  FlexScheme.brandBlue,
  FlexScheme.deepPurple,
  FlexScheme.ebonyClay,
  FlexScheme.barossa,
  FlexScheme.shark,
  FlexScheme.bigStone,
  FlexScheme.damask,
  FlexScheme.bahamaBlue,
  FlexScheme.espresso,
  FlexScheme.outerSpace,
  FlexScheme.blueWhale,
  FlexScheme.sanJuanBlue,
  FlexScheme.rosewood,
  FlexScheme.wasabi,
  FlexScheme.gold,
  FlexScheme.mango,
  FlexScheme.amber,
  FlexScheme.vesuviusBurn,
  FlexScheme.deepOrangeM3,
  FlexScheme.red,
  FlexScheme.redWine,
  FlexScheme.purpleBrown,
  FlexScheme.green,
  FlexScheme.money,
  FlexScheme.jungle,
  FlexScheme.greyLaw,
  FlexScheme.indigo,
  FlexScheme.pinkM3,
  FlexScheme.sakura,
  FlexScheme.mandyRed,
  FlexScheme.indigoM3,
];

/// Human-readable display names for [FlexScheme] values used in the UI.
extension FlexSchemeLabel on FlexScheme {
  String get label {
    switch (this) {
      case FlexScheme.material:
        return 'Material Default';
      case FlexScheme.materialHc:
        return 'Material High Contrast';
      case FlexScheme.blue:
        return 'Blue';
      case FlexScheme.indigo:
        return 'Indigo';
      case FlexScheme.hippieBlue:
        return 'Hippie Blue';
      case FlexScheme.aquaBlue:
        return 'Aqua Blue';
      case FlexScheme.brandBlue:
        return 'Brand Blue';
      case FlexScheme.deepBlue:
        return 'Deep Blue';
      case FlexScheme.sakura:
        return 'Sakura';
      case FlexScheme.mandyRed:
        return 'Mandy Red';
      case FlexScheme.red:
        return 'Red';
      case FlexScheme.redWine:
        return 'Red Wine';
      case FlexScheme.purpleBrown:
        return 'Purple Brown';
      case FlexScheme.green:
        return 'Green';
      case FlexScheme.money:
        return 'Money';
      case FlexScheme.jungle:
        return 'Jungle';
      case FlexScheme.greyLaw:
        return 'Grey Law';
      case FlexScheme.gold:
        return 'Gold';
      case FlexScheme.mango:
        return 'Mango';
      case FlexScheme.amber:
        return 'Amber';
      case FlexScheme.vesuviusBurn:
        return 'Vesuvius Burn';
      case FlexScheme.deepOrangeM3:
        return 'Deep Orange M3';
      case FlexScheme.pinkM3:
        return 'Pink M3';
      case FlexScheme.indigoM3:
        return 'Indigo M3';
      case FlexScheme.deepPurple:
        return 'Deep Purple';
      case FlexScheme.ebonyClay:
        return 'Ebony Clay';
      case FlexScheme.barossa:
        return 'Barossa';
      case FlexScheme.shark:
        return 'Shark';
      case FlexScheme.bigStone:
        return 'Big Stone';
      case FlexScheme.damask:
        return 'Damask';
      case FlexScheme.bahamaBlue:
        return 'Bahama Blue';
      case FlexScheme.espresso:
        return 'Espresso';
      case FlexScheme.outerSpace:
        return 'Outer Space';
      case FlexScheme.blueWhale:
        return 'Blue Whale';
      case FlexScheme.sanJuanBlue:
        return 'San Juan Blue';
      case FlexScheme.rosewood:
        return 'Rosewood';
      case FlexScheme.wasabi:
        return 'Wasabi';
      default:
        return name
            .replaceAllMapped(
              RegExp(r'([A-Z])'),
              (m) => ' ${m.group(1)}',
            )
            .trim()
            .replaceFirst(
              name[0],
              name[0].toUpperCase(),
            );
    }
  }
}
