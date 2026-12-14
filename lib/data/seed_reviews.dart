// lib/data/seed_reviews.dart
//
// Sample buyer reviews written alongside the seeded catalog.

class SeedReview {
  final String productId;
  final String userName;
  final int rating;
  final String comment;
  final int daysAgo;

  const SeedReview(
    this.productId,
    this.userName,
    this.rating,
    this.comment,
    this.daysAgo,
  );
}

const List<SeedReview> seedReviews = [
  SeedReview(
    'mel-001',
    'Andrea M.',
    5,
    'The Celestial Black pack is stunning in person. The weave accents are so detailed and the fabric breathes well in Davao heat.',
    3,
  ),
  SeedReview(
    'mel-001',
    'Rico D.',
    5,
    'Wore one of the tops to a gala in Lanang. Got so many compliments. Worth every peso.',
    11,
  ),
  SeedReview(
    'mel-001',
    'Joanna P.',
    4,
    'Beautiful pieces. Sizing runs slightly small, so order one size up.',
    20,
  ),
  SeedReview(
    'mel-002',
    'Marco T.',
    5,
    'Perfect pairing with my barong. The sapphire tone is rich and the knot holds well.',
    5,
  ),
  SeedReview(
    'mel-002',
    'Liza R.',
    5,
    'Bought this as a gift for my dad. Packaging was elegant and it arrived in two days.',
    14,
  ),
  SeedReview(
    'mel-003',
    'Kristine A.',
    5,
    'Sturdy and stylish. The leather straps feel premium and the woven body is very neat.',
    7,
  ),
  SeedReview(
    'mel-003',
    'Paolo G.',
    4,
    'Love the brown variant. Wish it had one more inner pocket.',
    16,
  ),
  SeedReview(
    'mel-004',
    'Bea S.',
    5,
    'The silk drapes beautifully and the celestial motifs are subtle but elegant.',
    4,
  ),
  SeedReview(
    'mel-005',
    'Hannah V.',
    5,
    'The emerald color is even better in daylight. Soft and lightweight.',
    9,
  ),
  SeedReview(
    'mel-006',
    'Grace L.',
    5,
    'Such a delicate wrap. You can feel the handwoven quality.',
    12,
  ),
  SeedReview(
    'mel-007',
    'Nico F.',
    4,
    'Rich violet tone and fine embroidery. Delivery to Cebu took four days.',
    8,
  ),
  SeedReview(
    'mel-008',
    'Jerome C.',
    5,
    'A modern barong that still honors tradition. The teal is striking.',
    2,
  ),
  SeedReview(
    'mel-009',
    'Aileen B.',
    5,
    'My everyday tote now. Proud to support Bagobo-Tagabawa weavers.',
    6,
  ),
  SeedReview(
    'mel-010',
    'Carlo E.',
    5,
    'Great value for handcrafted ties. Ordered three patterns.',
    10,
  ),
];
