// Generated from the photo picks. Photographs of objects and places only,
// each under a free licence; see docs/PHOTO_CREDITS.md for sources.
import '../core/models/models.dart';
import 'case_themes.dart';

/// A photograph bundled for a case, with its alt text and credit.
class CasePhoto {
  const CasePhoto(this.asset, this.alt, this.credit);
  final String asset, alt, credit;
}

/// Keyed by case id for the original cases, and by the payload's `photo`
/// key (`case-<number>`) for cases released from the stock.
const casePhotos = <String, CasePhoto>{
  'glass-hour': CasePhoto(
    'assets/cases/glass-hour.jpg',
    'An empty gallery hall under a long glass skylight',
    'Andy Beecroft · CC BY-SA 2.0',
  ),
  'last-light': CasePhoto(
    'assets/cases/last-light.jpg',
    'City lights reflected across a rooftop pool at night',
    'PattayaPatrol · CC BY-SA 4.0',
  ),
  'scene-courtroom': CasePhoto(
    'assets/cases/scene-courtroom.jpg',
    'An empty wood-panelled courtroom with its benches and dock',
    'Storye book · CC BY-SA 4.0',
  ),
  'scene-deliberation': CasePhoto(
    'assets/cases/scene-deliberation.jpg',
    'An empty deliberation hall, chairs drawn up around a long red table',
    'Florian Pépellin · CC BY-SA 3.0',
  ),
  'silent-platform': CasePhoto(
    'assets/cases/silent-platform.jpg',
    'An empty station platform at night, benches under a lit canopy',
    'Lukas Beck · CC BY-SA 4.0',
  ),
  'theme-classroom': CasePhoto(
    'assets/cases/theme-classroom.jpg',
    'Rows of empty exam desks and chairs in a hall',
    'rawpixel · CC0',
  ),
  'theme-desk': CasePhoto(
    'assets/cases/theme-desk.jpg',
    'A laptop, notebook and calculator on a desk in hard window light',
    'Oliver Klein · CC0',
  ),
  'theme-kitchen': CasePhoto(
    'assets/cases/theme-kitchen.jpg',
    'A long wooden table in an old country-house kitchen',
    'Andy Li · CC0',
  ),
  'theme-laptop': CasePhoto(
    'assets/cases/theme-laptop.jpg',
    'An open laptop on a dark desk beside a stack of books',
    'Émile Perron · CC0',
  ),
  'theme-road': CasePhoto(
    'assets/cases/theme-road.jpg',
    'An empty multi-storey car park at night',
    'rawpixel · CC0',
  ),
  'theme-shop': CasePhoto(
    'assets/cases/theme-shop.jpg',
    'An empty shop floor with bare shelves under strip lights',
    'Mutney · CC BY-SA 4.0',
  ),
  'theme-warehouse': CasePhoto(
    'assets/cases/theme-warehouse.jpg',
    'An open loading dock at the back of a building',
    'Syced · CC0',
  ),
  'case-004': CasePhoto(
    'assets/cases/case-004.jpg',
    'A gravel path across frosted parkland on a misty morning',
    'Christine Matthews · CC BY-SA 2.0',
  ),
  'case-005': CasePhoto(
    'assets/cases/case-005.jpg',
    'A bare room with damp, stained corners above a tall window',
    'Random photos 1989 · CC BY-SA 4.0',
  ),
  'case-006': CasePhoto(
    'assets/cases/case-006.jpg',
    'An empty performers’ lounge with low sofas and pendant lamps',
    'Kleon3 · CC BY-SA 4.0',
  ),
  'case-007': CasePhoto(
    'assets/cases/case-007.jpg',
    'Red roses wilting on the stem after a heat wave',
    'W.carter · CC0',
  ),
  'case-008': CasePhoto(
    'assets/cases/case-008.jpg',
    'A padlock through a rusty iron hasp on weathered red boards',
    'Estormiz · CC0',
  ),
  'case-009': CasePhoto(
    'assets/cases/case-009.jpg',
    'A cricket pavilion with a white gable beside a mown outfield',
    'Jim Osley · CC BY-SA 2.0',
  ),
  'case-010': CasePhoto(
    'assets/cases/case-010.jpg',
    'A covered motorbike parked under orange street light at night',
    'Jess Hawsor · CC BY-SA 4.0',
  ),
  'case-011': CasePhoto(
    'assets/cases/case-011.jpg',
    'The worn brass movement of an old timepiece, gears exposed',
    'Taryn Ellis, Museums Victoria · CC BY 4.0',
  ),
  'case-012': CasePhoto(
    'assets/cases/case-012.jpg',
    'A long apartment corridor lined with dark flat doors',
    'Piotrus · CC BY-SA 3.0',
  ),
  'case-013': CasePhoto(
    'assets/cases/case-013.jpg',
    'A leather dog collar, buckled shut, on a wooden table',
    'Benoit Brummer · CC BY 4.0',
  ),
  'case-014': CasePhoto(
    'assets/cases/case-014.jpg',
    'An antique typewriter on a desk beside a window',
    'Eneida Nieves · CC0',
  ),
  'case-015': CasePhoto(
    'assets/cases/case-015.jpg',
    'A folded drone and its controller resting on a granite rock',
    'Andreas Kreuzer, U.S. Army · Public domain',
  ),
};

/// The case's own photograph, else one matched to its theme.
CasePhoto photoFor(CaseFile file) =>
    casePhotos[file.photo ?? file.id] ?? themedPhoto(file);
