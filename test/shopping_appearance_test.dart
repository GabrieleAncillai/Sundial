import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/data/shopping_appearance.dart';

void main() {
  test('recognises common groceries in English and Spanish', () {
    expect(recommendShoppingAppearance('Bananas'), (icon: 'fruit', colorValue: 0xFFD39A2E));
    expect(recommendShoppingAppearance('plátanos maduros'), (icon: 'fruit', colorValue: 0xFFD39A2E));
    expect(recommendShoppingAppearance('Huevos'), (icon: 'egg', colorValue: 0xFFD39A2E));
    expect(recommendShoppingAppearance('Arroz'), (icon: 'rice', colorValue: 0xFFB07D5C));
    expect(recommendShoppingAppearance('café molido'), (icon: 'local_cafe', colorValue: 0xFF8A6248));
    expect(recommendShoppingAppearance('Leche deslactosada'), (icon: 'milk', colorValue: 0xFF5B79C9));
  });

  test('longest phrase wins between overlapping rules', () {
    expect(recommendShoppingAppearance('papas fritas'), (icon: 'snack', colorValue: 0xFFE07B39));
    expect(recommendShoppingAppearance('Papas'), (icon: 'potato', colorValue: 0xFFB07D5C));
    expect(recommendShoppingAppearance('agua con gas'), (icon: 'water', colorValue: 0xFF2BA8AD));
    expect(recommendShoppingAppearance('jabón de platos'), (icon: 'dish_soap', colorValue: 0xFF2FA98F));
    expect(recommendShoppingAppearance('jabón de manos'), (icon: 'soap', colorValue: 0xFFD2658F));
  });

  test('falls back to null when nothing matches', () {
    expect(recommendShoppingAppearance('xyzzy widget'), isNull);
    expect(recommendShoppingAppearance(''), isNull);
    expect(recommendShoppingAppearance('   '), isNull);
  });
}
