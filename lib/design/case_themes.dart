import '../core/models/models.dart';
import 'case_photos.dart';

/// A photograph for any case that has none of its own, such as the weekly
/// cases written before the stock: the theme whose words come up most in the
/// case's title, subtitle and summary. A case that matches nothing gets the
/// courtroom (criminal) or the deliberation hall (civil).
CasePhoto themedPhoto(CaseFile file) {
  final text = '${file.title} ${file.subtitle} ${file.summary}'.toLowerCase();
  String? best;
  var bestHits = 0;
  for (final (key, pattern) in _themes) {
    final hits = pattern.allMatches(text).length;
    if (hits > bestHits) {
      best = key;
      bestHits = hits;
    }
  }
  final fallback = file.category.toLowerCase().contains('criminal')
      ? 'scene-courtroom'
      : 'scene-deliberation';
  return casePhotos[best ?? fallback] ?? casePhotos[fallback]!;
}

RegExp _words(String words) => RegExp('\\b(?:$words)\\b');

/// In priority order: on a tie the earlier, more specific theme wins.
final _themes = <(String, RegExp)>[
  (
    'theme-kitchen',
    _words(
      r'restaurants?|kitchens?|chefs?|caf[eé]s?|bakery|catering|caterer|meals?|recipes?|dinners?|hotels?|food',
    ),
  ),
  (
    'glass-hour',
    _words(
      r'galler(?:y|ies)|museums?|paintings?|sculptures?|artworks?|exhibitions?|auctions?|artists?|curators?',
    ),
  ),
  (
    'case-006',
    _words(
      r'concerts?|guitars?|bands?|music|musicians?|festivals?|theatres?|theaters?|singers?|gigs?|venues?',
    ),
  ),
  (
    'case-009',
    _words(
      r'cricket|football|matche?s?|stadiums?|athletes?|sports?|marathons?|gyms?|coach(?:es)?|tournaments?|referees?',
    ),
  ),
  (
    'theme-classroom',
    _words(
      r'schools?|exams?|examinations?|students?|teachers?|colleges?|universit(?:y|ies)|classrooms?|scholarships?|hostels?|professors?',
    ),
  ),
  (
    'theme-road',
    _words(
      r'cars?|drivers?|parking|accidents?|crash(?:ed)?|roads?|taxis?|cabs?|scooters?|vehicles?|traffic|garages?|motorbikes?',
    ),
  ),
  ('case-015', _words(r'drones?|greenhouses?|glasshouses?|nursery')),
  (
    'theme-warehouse',
    _words(
      r'warehouses?|deliver(?:y|ies|ed)|couriers?|parcels?|shipments?|logistics|cargo|trucks?|lorr(?:y|ies)|factor(?:y|ies)|suppliers?',
    ),
  ),
  (
    'theme-shop',
    _words(
      r'shops?|stores?|shoplift(?:ing|er)?|supermarkets?|customers?|refunds?|retail|cashiers?|malls?|boutiques?|receipts?',
    ),
  ),
  (
    'theme-laptop',
    _words(
      r'online|apps?|websites?|hack(?:ed|er|ing)?|passwords?|emails?|social media|videos?|phones?|data|crypto|software|ai|algorithms?|influencers?|stream(?:er|ing)?|laptops?|messages?|chats?',
    ),
  ),
  (
    'case-012',
    _words(
      r'neighbou?rs?|flats?|apartments?|societ(?:y|ies)|tenants?|landlords?|rent|lifts?|corridors?|doorsteps?',
    ),
  ),
  (
    'case-005',
    _words(
      r'leaks?|leaking|flood(?:ed|ing)?|damp|pipes?|ceilings?|plumbers?|water damage',
    ),
  ),
  (
    'theme-desk',
    _words(
      r'contracts?|invoices?|payments?|loans?|banks?|money|funds?|salar(?:y|ies)|offices?|compan(?:y|ies)|startups?|business(?:es)?|deals?|tax|insurance|inheritance|fraud|clients?|employers?',
    ),
  ),
  ('case-013', _words(r'dogs?|puppy|pets?|cats?|vets?|leash')),
  ('case-004', _words(r'parks?|gardens?|trails?|jog(?:ger|ging)?|runners?')),
];
