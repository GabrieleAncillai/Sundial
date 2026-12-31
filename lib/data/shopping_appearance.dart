import 'household_catalog.dart';

/// Default icon used while a shopping line has no visual identity yet.
const String defaultShoppingIcon = 'shopping_basket';

/// The icon and tint chosen for a shopping line.
typedef ShoppingAppearance = ({String icon, int colorValue});

class _AppearanceRule {
  const _AppearanceRule(this.icon, this.colorValue, this.keywords);

  final String icon;
  final int colorValue;
  final List<String> keywords;
}

/// Common items that are not in the household catalog (mostly fresh produce,
/// drinks and groceries people type straight onto the list). The catalog is
/// searched first, so specific catalog entries keep their own colour.
const List<_AppearanceRule> _extraRules = <_AppearanceRule>[
  // Fruit.
  _AppearanceRule('fruit', 0xFFD39A2E, ['banana', 'bananas', 'platano', 'platanos', 'banano', 'bananos']),
  _AppearanceRule('fruit', 0xFFD14B4B, ['apple', 'apples', 'manzana', 'manzanas']),
  _AppearanceRule('fruit', 0xFFE07B39, [
    'orange',
    'oranges',
    'naranja',
    'naranjas',
    'mandarina',
    'mandarinas',
    'limon',
    'limones',
    'lemon',
    'lemons',
    'lime',
    'limes',
    'toronja',
  ]),
  _AppearanceRule('fruit', 0xFFB04A7A, [
    'strawberry',
    'strawberries',
    'fresa',
    'fresas',
    'blueberry',
    'blueberries',
    'arandano',
    'arandanos',
    'grape',
    'grapes',
    'uva',
    'uvas',
    'berries',
    'frutos rojos',
  ]),
  _AppearanceRule('fruit', 0xFFE07B39, [
    'pear',
    'pears',
    'pera',
    'peras',
    'peach',
    'peaches',
    'durazno',
    'duraznos',
    'melocoton',
    'mango',
    'mangos',
    'pina',
    'pinas',
    'pineapple',
    'melon',
    'melones',
    'sandia',
    'watermelon',
    'kiwi',
    'aguacate',
    'avocado',
    'coco',
    'coconut',
    'cereza',
    'cerezas',
    'cherry',
    'cherries',
    'ciruela',
    'ciruelas',
    'plum',
    'guayaba',
    'papaya',
    'maracuya',
  ]),
  _AppearanceRule('fruit', 0xFFD39A2E, ['fruta', 'frutas', 'fruit', 'fruits']),

  // Vegetables.
  _AppearanceRule('tomato', 0xFFD14B4B, ['tomate', 'tomates', 'tomato', 'tomatoes']),
  _AppearanceRule('onion', 0xFFB5762E, ['cebolla', 'cebollas', 'onion', 'onions']),
  _AppearanceRule('potato', 0xFFB07D5C, ['papa', 'papas', 'potato', 'potatoes', 'patata', 'patatas']),
  _AppearanceRule('garlic', 0xFF8C857A, ['ajo', 'ajos', 'garlic']),
  _AppearanceRule('vegetable', 0xFFE07B39, ['zanahoria', 'zanahorias', 'carrot', 'carrots']),
  _AppearanceRule('vegetable', 0xFF6E9E3E, [
    'lechuga',
    'lettuce',
    'espinaca',
    'espinacas',
    'spinach',
    'brocoli',
    'broccoli',
    'col',
    'coliflor',
    'repollo',
    'cabbage',
    'calabacin',
    'calabacines',
    'zucchini',
    'pepino',
    'pepinos',
    'cucumber',
    'pimiento',
    'pimientos',
    'bell pepper',
    'pimiento morron',
    'berenjena',
    'berenjenas',
    'eggplant',
    'champinon',
    'champinones',
    'mushroom',
    'mushrooms',
    'verdura',
    'verduras',
    'vegetable',
    'vegetables',
    'vegetales',
    'greens',
  ]),
  _AppearanceRule('vegetable', 0xFFD39A2E, ['maiz', 'elote', 'corn']),

  // Meat, poultry and fish.
  _AppearanceRule('meat', 0xFFD39A2E, ['pollo', 'chicken', 'pavo', 'turkey']),
  _AppearanceRule('meat', 0xFFC25B3F, [
    'carne',
    'carnes',
    'meat',
    'beef',
    'res',
    'steak',
    'bistec',
    'cerdo',
    'pork',
    'chuleta',
    'jamón',
    'jamon',
    'ham',
    'tocino',
    'bacon',
    'salchicha',
    'salchichas',
    'sausage',
    'chorizo',
    'mortadela',
    'embutido',
    'embutidos',
    'carne molida',
    'ground beef',
  ]),
  _AppearanceRule('fish', 0xFF4A6FA5, [
    'pescado',
    'pescados',
    'fish',
    'salmon',
    'atun',
    'tuna',
    'camaron',
    'camarones',
    'shrimp',
    'gamba',
    'gambas',
    'marisco',
    'mariscos',
    'seafood',
    'tilapia',
    'trucha',
  ]),

  // Dairy and eggs (eggs and milk come from the catalog).
  _AppearanceRule('cheese', 0xFFD39A2E, ['queso', 'quesos', 'cheese']),
  _AppearanceRule('butter', 0xFFE0A030, [
    'mantequilla',
    'butter',
    'margarina',
    'margarine',
    'mantequilla de mani',
    'peanut butter',
  ]),
  _AppearanceRule('yogurt', 0xFF5B79C9, ['yogur', 'yogures', 'yogurt', 'yoghurt']),
  _AppearanceRule('milk', 0xFF5B79C9, [
    'crema de leche',
    'crema',
    'nata',
    'sour cream',
    'heavy cream',
    'cream',
  ]),

  // Bakery, snacks and sweets.
  _AppearanceRule('bread', 0xFFB5762E, [
    'pan dulce',
    'baguette',
    'baguettes',
    'croissant',
    'croissants',
    'arepa',
    'arepas',
    'tortilla',
    'tortillas',
    'pan rallado',
    'breadcrumbs',
  ]),
  _AppearanceRule('cake', 0xFFD2658F, [
    'pastel',
    'pasteles',
    'torta',
    'tortas',
    'cake',
    'cupcake',
    'cupcakes',
    'muffin',
    'muffins',
    'donut',
    'donuts',
    'dona',
    'donas',
  ]),
  _AppearanceRule('biscuit', 0xFFC08A3E, [
    'galleta',
    'galletas',
    'cookie',
    'cookies',
    'cracker',
    'crackers',
    'biscuit',
    'biscuits',
  ]),
  _AppearanceRule('snack', 0xFFE07B39, [
    'papas fritas',
    'papitas',
    'chips',
    'snack',
    'snacks',
    'aperitivo',
    'aperitivos',
    'boquitas',
  ]),
  _AppearanceRule('chocolate', 0xFF8A6248, ['chocolate', 'chocolates']),
  _AppearanceRule('snack', 0xFFB04A7A, [
    'dulce',
    'dulces',
    'caramelo',
    'caramelos',
    'candy',
    'candies',
    'sweets',
    'gominola',
    'gominolas',
  ]),
  _AppearanceRule('frozen', 0xFF2BA8AD, ['helado', 'helados', 'ice cream']),
  _AppearanceRule('snack', 0xFF2FA98F, ['chicle', 'chicles', 'goma de mascar', 'gum']),
  _AppearanceRule('jam', 0xFFB04A7A, ['mermelada', 'mermeladas', 'jam', 'jams']),
  _AppearanceRule('sauce', 0xFFD39A2E, ['mayonesa', 'mayonnaise', 'mayo']),
  _AppearanceRule('sauce', 0xFF5A6470, ['vinagre', 'vinegar', 'salsa de tomate', 'tomato sauce']),
  _AppearanceRule('spice', 0xFFC25B3F, [
    'especia',
    'especias',
    'spice',
    'spices',
    'condimento',
    'condimentos',
  ]),
  _AppearanceRule('snack', 0xFFB5762E, [
    'frutos secos',
    'nuts',
    'almendra',
    'almendras',
    'almond',
    'almonds',
    'cacahuete',
    'cacahuetes',
    'peanut',
    'peanuts',
    'nuez',
    'nueces',
    'walnut',
    'walnuts',
  ]),

  // Pantry extras.
  _AppearanceRule('beans', 0xFF8A6248, [
    'lenteja',
    'lentejas',
    'lentil',
    'lentils',
    'frijol',
    'frijoles',
    'beans',
    'poroto',
    'porotos',
    'black beans',
    'red beans',
  ]),
  _AppearanceRule('beans', 0xFFD39A2E, ['garbanzo', 'garbanzos', 'chickpea', 'chickpeas']),
  _AppearanceRule('flour', 0xFFC08A3E, ['maicena', 'cornstarch', 'levadura', 'yeast']),
  _AppearanceRule('cereal', 0xFFE07B39, ['avena', 'oatmeal', 'oats', 'granola']),
  _AppearanceRule('canned', 0xFF4F7F7A, ['enlatado', 'enlatados', 'canned food']),

  // Drinks.
  _AppearanceRule('tea', 0xFF6E9E3E, ['te', 'tea', 'infusion', 'infusiones', 'tisana']),
  _AppearanceRule('water_bottle', 0xFFE07B39, ['jugo', 'jugos', 'zumo', 'juice', 'juices']),
  _AppearanceRule('water_bottle', 0xFFD14B4B, [
    'gaseosa',
    'gaseosas',
    'refresco',
    'refrescos',
    'soda',
    'soft drink',
  ]),
  _AppearanceRule('water_bottle', 0xFF2F7ED8, ['bebida', 'bebidas', 'drink', 'drinks']),
  _AppearanceRule('sports_bar', 0xFFD39A2E, ['cerveza', 'cervezas', 'beer', 'beers']),
  _AppearanceRule('nightlife', 0xFFB04A7A, ['vino', 'vinos', 'wine', 'wines']),
  _AppearanceRule('nightlife', 0xFF8A63D2, [
    'licor',
    'liquor',
    'ron',
    'rum',
    'vodka',
    'tequila',
    'whisky',
    'whiskey',
  ]),

  // Cleaning and household.
  _AppearanceRule('dish_soap', 0xFF2FA98F, [
    'jabon de platos',
    'jabon para platos',
    'jabon lavaplatos',
    'lavavajillas liquido',
  ]),
  _AppearanceRule('bleach', 0xFF2BA8AD, ['desinfectante', 'desinfectantes', 'disinfectant']),
  _AppearanceRule('cleaning_services', 0xFF2FA98F, [
    'escoba',
    'escobas',
    'broom',
    'trapeador',
    'trapeadores',
    'mop',
    'fregona',
    'bayeta',
    'bayetas',
    'pano de cocina',
    'panos de cocina',
    'dishcloth',
  ]),
  _AppearanceRule('cleaning_services', 0xFF4F7F7A, ['recogedor', 'dustpan']),
  _AppearanceRule('paper_towel', 0xFFB07D5C, [
    'toalla de papel',
    'toallas de papel',
    'toalla de cocina',
    'toallas de cocina',
  ]),
  _AppearanceRule('shopping_bag', 0xFF6E9E3E, ['bolsa', 'bolsas', 'plastic bag', 'plastic bags']),
  _AppearanceRule('lightbulb', 0xFFD39A2E, [
    'foco',
    'focos',
    'bombillo',
    'bombillos',
    'bombilla',
    'bombillas',
    'light bulb',
    'light bulbs',
  ]),
  _AppearanceRule('battery', 0xFF4A6FA5, ['bateria', 'baterias', 'battery', 'batteries']),
  _AppearanceRule('handyman', 0xFF5A6470, ['herramienta', 'herramientas', 'tool', 'tools']),
  _AppearanceRule('brush', 0xFF5B79C9, ['pintura', 'paint', 'brocha', 'brochas']),
  _AppearanceRule('straighten', 0xFFD39A2E, ['cinta metrica', 'metro', 'measuring tape']),
  _AppearanceRule('frozen', 0xFF2BA8AD, ['hielo', 'ice', 'bolsas ziploc', 'ziploc']),
  _AppearanceRule('barbecue', 0xFF5A6470, ['carbon', 'charcoal']),
  _AppearanceRule('fireplace', 0xFFB5762E, ['lena', 'firewood']),

  // Personal care and medicine.
  _AppearanceRule('toothpaste', 0xFF2F7ED8, ['crema dental', 'crema de dientes']),
  _AppearanceRule('health_and_safety', 0xFFC2456B, [
    'toalla higienica',
    'toallas higienicas',
    'toalla sanitaria',
    'toallas sanitarias',
    'compresa',
    'compresas',
    'tampon',
    'tampones',
    'pads',
  ]),
  _AppearanceRule('child_care', 0xFF5B79C9, [
    'panal',
    'panales',
    'diaper',
    'diapers',
    'toallitas humedas',
    'wipes',
  ]),
  _AppearanceRule('sunscreen', 0xFFE07B39, ['protector solar', 'bloqueador solar', 'sunscreen']),
  _AppearanceRule('lotion', 0xFFD2658F, ['crema corporal', 'crema hidratante', 'lotion', 'body lotion']),
  _AppearanceRule('health_and_safety', 0xFF2FA98F, [
    'preservativo',
    'preservativos',
    'condon',
    'condones',
    'condom',
    'condoms',
  ]),
  _AppearanceRule('pain_reliever', 0xFFD14B4B, [
    'medicina',
    'medicinas',
    'medicamento',
    'medicamentos',
    'medicine',
    'pastilla',
    'pastillas',
    'pills',
    'tableta',
    'tabletas',
  ]),
  _AppearanceRule('pain_reliever', 0xFFD14B4B, ['aspirina', 'aspirin', 'acetaminofen', 'acetaminophen']),
  _AppearanceRule('bandage', 0xFFC08A3E, [
    'curita',
    'curitas',
    'band-aid',
    'bandaid',
    'bandage',
    'bandages',
    'gasa',
    'gauze',
    'venda',
    'vendaje',
  ]),

  // Pets and garden.
  _AppearanceRule('pets', 0xFFC08A3E, [
    'juguete para mascota',
    'juguetes para mascotas',
    'pet toy',
    'pet toys',
  ]),
  _AppearanceRule('pets', 0xFF8A6248, ['correa', 'correas', 'collar', 'leash', 'collar para mascota']),
  _AppearanceRule('local_florist', 0xFFD2658F, ['flor', 'flores', 'flower', 'flowers', 'ramo', 'bouquet']),
  _AppearanceRule('local_florist', 0xFF8A6248, ['maceta', 'macetas', 'pot', 'pots']),
  _AppearanceRule('eco', 0xFF6E9E3E, ['planta', 'plantas', 'plant', 'plants']),

  // Office and odds and ends.
  _AppearanceRule('note', 0xFF5B79C9, ['cuaderno', 'cuadernos', 'notebook', 'notebooks']),
  _AppearanceRule('note', 0xFF5A6470, [
    'boligrafo',
    'boligrafos',
    'lapicero',
    'lapiceros',
    'pen',
    'pens',
    'pencil',
    'pencils',
  ]),
  _AppearanceRule('book', 0xFFB04A7A, ['libro', 'libros', 'book', 'books']),
  _AppearanceRule('luggage', 0xFF5A6470, ['mochila', 'mochilas', 'backpack', 'backpacks']),
  _AppearanceRule('card_giftcard', 0xFFC2456B, ['regalo', 'regalos', 'gift', 'gifts', 'tarjeta', 'tarjetas']),
  _AppearanceRule('celebration', 0xFFC2456B, [
    'globo',
    'globos',
    'balloon',
    'balloons',
    'decoracion',
    'decorations',
  ]),
];

class _Phrase {
  _Phrase(String phrase, this.icon, this.colorValue)
    : phrase = _normalize(phrase),
      pattern = RegExp(r'(?:^| )' + RegExp.escape(_normalize(phrase)) + r'(?:s|es)?(?= |$)');

  final String phrase;
  final String icon;
  final int colorValue;
  final RegExp pattern;
}

final List<_Phrase> _phrases = _buildPhrases();

List<_Phrase> _buildPhrases() {
  final result = <_Phrase>[];
  for (final item in householdCatalog) {
    result.add(_Phrase(item.name, item.icon, item.colorValue));
    result.add(_Phrase(item.nameEs, item.icon, item.colorValue));
    for (final keyword in item.keywords) {
      result.add(_Phrase(keyword, item.icon, item.colorValue));
    }
  }
  for (final rule in _extraRules) {
    for (final keyword in rule.keywords) {
      result.add(_Phrase(keyword, rule.icon, rule.colorValue));
    }
  }
  return result.where((entry) => entry.phrase.isNotEmpty).toList(growable: false);
}

/// Suggests an icon and colour from the item name, or null when nothing
/// matches. Catalog entries (English, Spanish and their keywords) win over the
/// generic extra rules; among matches the longest phrase wins so "papas fritas"
/// beats "papas" and "agua con gas" beats "agua".
ShoppingAppearance? recommendShoppingAppearance(String name) {
  final haystack = _normalize(name);
  if (haystack.isEmpty) return null;
  _Phrase? best;
  for (final phrase in _phrases) {
    if (best != null && phrase.phrase.length <= best.phrase.length) continue;
    if (phrase.pattern.hasMatch(haystack)) best = phrase;
  }
  if (best == null) return null;
  return (icon: best.icon, colorValue: best.colorValue);
}

const Map<String, String> _foldedLetters = <String, String>{
  'á': 'a',
  'à': 'a',
  'ä': 'a',
  'â': 'a',
  'ã': 'a',
  'é': 'e',
  'è': 'e',
  'ë': 'e',
  'ê': 'e',
  'í': 'i',
  'ì': 'i',
  'ï': 'i',
  'î': 'i',
  'ó': 'o',
  'ò': 'o',
  'ö': 'o',
  'ô': 'o',
  'õ': 'o',
  'ú': 'u',
  'ù': 'u',
  'ü': 'u',
  'û': 'u',
  'ñ': 'n',
  'ç': 'c',
};

final RegExp _nonWord = RegExp('[^a-z0-9]');
final RegExp _spaces = RegExp(r'\s+');

String _normalize(String value) {
  final buffer = StringBuffer();
  for (final rune in value.toLowerCase().runes) {
    final letter = String.fromCharCode(rune);
    final folded = _foldedLetters[letter] ?? letter;
    if (_nonWord.hasMatch(folded)) {
      buffer.write(' ');
    } else {
      buffer.write(folded);
    }
  }
  return buffer.toString().replaceAll(_spaces, ' ').trim();
}
