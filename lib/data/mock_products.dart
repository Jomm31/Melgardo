// lib/data/mock_products.dart

import '../models/product.dart';

final List<Product> mockProducts = [
  Product(
    id: 'mel-001',
    name: 'Celestial Black Cultural Pack',
    category: 'Tops',
    price: 2450.00,
    rating: 4.9,
    reviewCount: 312,
    description:
        'The signature Melgardo Celestial Black ensemble features modern Davao '
        'tailoring intertwined with Mindanao indigenous geometric weave accents. '
        'Includes an editorial collection pack of high-fashion contemporary tops, '
        'crafted from breathable premium fibers with tonal obsidian detailing. '
        'Swipe through the complete lookbook series for styling variations.',
    imageUrl: 'lib/melgardo-img/celestialBlack/celestialBlack1.jpg',
    images: [
      'lib/melgardo-img/celestialBlack/celestialBlack1.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack2.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack3.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack4.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack5.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack6.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack7.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack8.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack9.jpg',
      'lib/melgardo-img/celestialBlack/celestialBlack10.jpg',
    ],
    stock: 14,
  ),
  Product(
    id: 'mel-002',
    name: 'Mindanao Royal Blue Necktie Set',
    category: 'Necktie',
    categories: ['Necktie', 'Accessories'],
    price: 1150.00,
    rating: 4.9,
    reviewCount: 184,
    description:
        'An executive necktie handcrafted by master Davao weavers using '
        'traditional loom techniques. The vibrant sapphire hue with tonal '
        'Mindanao cultural patterns brings distinction to formal and barong '
        'attire. Swipe to inspect the detailed weave textures and close-up '
        'craftsmanship of each angle.',
    imageUrl: 'lib/melgardo-img/blueNecktie/blueNecktiecover.jpg',
    images: [
      'lib/melgardo-img/blueNecktie/blueNecktiecover.jpg',
      'lib/melgardo-img/blueNecktie/blueNecktie.jpg',
      'lib/melgardo-img/blueNecktie/blueNecktie1.jpg',
      'lib/melgardo-img/blueNecktie/blueNecktie2.jpg',
      'lib/melgardo-img/blueNecktie/blueNecktie3.jpg',
      'lib/melgardo-img/blueNecktie/blueNecktie4.jpg',
      'lib/melgardo-img/blueNecktie/blueNecktie5.jpg',
    ],
    stock: 22,
  ),
  Product(
    id: 'mel-003',
    name: 'PDay Artisan Woven Bags Collection',
    category: 'Bags',
    categories: ['Bags'],
    price: 1850.00,
    rating: 4.8,
    reviewCount: 226,
    description:
        'A versatile collection of artisan bags inspired by Davao heritage. '
        'Woven from resilient natural fibers and accented with durable leather '
        'straps. Available in natural earth, deep blue, and charcoal black tones. '
        'Swipe through to view all multi-angle bag silhouettes in this pack.',
    imageUrl: 'lib/melgardo-img/pday-bags/bags.jpg',
    images: [
      'lib/melgardo-img/pday-bags/bags.jpg',
      'lib/melgardo-img/pday-bags/bag2-black.jpg',
      'lib/melgardo-img/pday-bags/bag2-blue.jpg',
      'lib/melgardo-img/pday-bags/bag2-brown.jpg',
      'lib/melgardo-img/pday-bags/bag3-blue.jpg',
      'lib/melgardo-img/pday-bags/bag3-brown.jpg',
    ],
    stock: 19,
  ),
  Product(
    id: 'mel-004',
    name: 'Celestial Sapphire Mindanao Silk',
    category: 'Tops',
    price: 2200.00,
    rating: 4.8,
    reviewCount: 97,
    description:
        'A fluid contemporary silk top infused with Mindanao celestial motifs. '
        'Lightweight, breathable, and designed for sophisticated modern '
        'elegance. Handcrafted by local Davao artisans with attention to every '
        'seam and drape.',
    imageUrl: 'lib/melgardo-img/celestialBlue/celestialBlue.jpg',
    images: [
      'lib/melgardo-img/celestialBlue/celestialBlue.jpg',
      'lib/melgardo-img/celestialBlue/celestialBlue1.jpg',
      'lib/melgardo-img/celestialBlue/celestialBlue2.jpg',
      'lib/melgardo-img/celestialBlue/celestialBlue4.jpg',
      'lib/melgardo-img/celestialBlue/celestialBlue5.jpg',
      'lib/melgardo-img/celestialBlue/celestialBlue6.jpg',
    ],
    stock: 11,
  ),
  Product(
    id: 'mel-005',
    name: 'Celestial Emerald Handwoven Scarf',
    category: 'Accessories',
    categories: ['Accessories'],
    price: 1650.00,
    rating: 4.9,
    reviewCount: 142,
    description:
        'A magnificent emerald scarf combining ancient T\'nalak geometric '
        'geometry with modern lightweight cotton silk. Hand-dyed using organic '
        'pigments. Beautifully styled draped over shoulders or tied as an '
        'editorial statement piece.',
    imageUrl: 'lib/melgardo-img/celestialGreen/celestialGreen.jpg',
    images: [
      'lib/melgardo-img/celestialGreen/celestialGreen.jpg',
      'lib/melgardo-img/celestialGreen/celestialGreen1.jpg',
      'lib/melgardo-img/celestialGreen/celestialGreen2.jpg',
      'lib/melgardo-img/celestialGreen/celestialGreen3.jpg',
      'lib/melgardo-img/celestialGreen/celestialGreen4.jpg',
      'lib/melgardo-img/celestialGreen/celestialGreen5.jpg',
    ],
    stock: 16,
  ),
  Product(
    id: 'mel-006',
    name: 'Celestial Rose Heritage Wrap',
    category: 'Accessories',
    categories: ['Accessories'],
    price: 1550.00,
    rating: 4.7,
    reviewCount: 88,
    description:
        'Delicate blush tones meet bold Mindanao tribal lines in this signature '
        'wrap. Woven on indigenous backstrap looms by women artisans in Southern '
        'Mindanao. Soft touch, warm drape, and completely timeless.',
    imageUrl: 'lib/melgardo-img/celestialPink/celestialPink.jpg',
    images: [
      'lib/melgardo-img/celestialPink/celestialPink.jpg',
      'lib/melgardo-img/celestialPink/celestialPink1.jpg',
      'lib/melgardo-img/celestialPink/celestialPink2.jpg',
      'lib/melgardo-img/celestialPink/celestialPink3.jpg',
      'lib/melgardo-img/celestialPink/celestialPink4.jpg',
    ],
    stock: 18,
  ),
  Product(
    id: 'mel-007',
    name: 'Celestial Violet Royal Drape',
    category: 'Tops',
    price: 2100.00,
    rating: 4.8,
    reviewCount: 75,
    description:
        'Fit for royal occasions, the Celestial Violet top boasts deep '
        'purple tones with hand-stitched tonal embroidery. Crafted in Davao '
        'City with sustainable indigenous fibers.',
    imageUrl: 'lib/melgardo-img/celestialPurple/celestialPurple.jpg',
    images: [
      'lib/melgardo-img/celestialPurple/celestialPurple.jpg',
      'lib/melgardo-img/celestialPurple/celestialPurple1.jpg',
      'lib/melgardo-img/celestialPurple/celestialPurple2.jpg',
      'lib/melgardo-img/celestialPurple/celestialPurple3.jpg',
      'lib/melgardo-img/celestialPurple/celestialPurple4.jpg',
    ],
    stock: 12,
  ),
  Product(
    id: 'mel-008',
    name: 'Celestial Teal Contemporary Barong',
    category: 'Tops',
    price: 2350.00,
    rating: 4.9,
    reviewCount: 163,
    description:
        'A fresh modern Barong silhouette in vibrant teal. Features intricate '
        'openwork embroidery along the placket and cuffs, honoring Mindanao '
        'cultural artistry while elevating contemporary menswear.',
    imageUrl: 'lib/melgardo-img/celestialTeal/celestialTeal.jpg',
    images: [
      'lib/melgardo-img/celestialTeal/celestialTeal.jpg',
      'lib/melgardo-img/celestialTeal/celestialTeal1.jpg',
      'lib/melgardo-img/celestialTeal/celestialTeal2.jpg',
      'lib/melgardo-img/celestialTeal/celestialTeal3.jpg',
      'lib/melgardo-img/celestialTeal/celestialTeal4.jpg',
    ],
    stock: 15,
  ),
  Product(
    id: 'mel-009',
    name: 'Bagobo Heritage Woven Bag',
    category: 'Bags',
    categories: ['Bags'],
    price: 850.00,
    rating: 4.8,
    reviewCount: 119,
    description:
        'An authentic handwoven daily tote bag crafted from durable indigenous '
        'fibers by Bagobo-Tagabawa weavers from Davao del Sur. Features sturdy '
        'braided handles and an understated cultural pattern.',
    imageUrl: 'lib/melgardo-img/bag1.jpg',
    images: ['lib/melgardo-img/bag1.jpg'],
    stock: 25,
  ),
  Product(
    id: 'mel-010',
    name: 'Mindanao Artisan Formal Ties Series',
    category: 'Necktie',
    categories: ['Necktie', 'Accessories'],
    price: 650.00,
    rating: 4.8,
    reviewCount: 204,
    description:
        'Individual handcrafted neckties woven with ancestral Mindanao loom '
        'patterns. An indispensable accessory to elevate suits and formal '
        'ensembles with authentic Filipino heritage.',
    imageUrl: 'lib/melgardo-img/Necktie1.jpg',
    images: [
      'lib/melgardo-img/Necktie1.jpg',
      'lib/melgardo-img/Necktie2.jpg',
      'lib/melgardo-img/Necktie3.jpg',
      'lib/melgardo-img/Necktie4.jpg',
      'lib/melgardo-img/Necktie5.jpg',
      'lib/melgardo-img/Necktie6.jpg',
      'lib/melgardo-img/Necktie7.jpg',
      'lib/melgardo-img/Necktie8.jpg',
      'lib/melgardo-img/Necktie9.jpg',
      'lib/melgardo-img/Necktie10.jpg',
      'lib/melgardo-img/Necktie11.jpg',
      'lib/melgardo-img/Necktie12.jpg',
    ],
    stock: 40,
  ),
];
